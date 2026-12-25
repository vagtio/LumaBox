#if os(macOS)
import Darwin
import Foundation

/// Wakes callers waiting on a plugin host's answer files when one is written or renamed, instead of polling every
/// 20-50 ms. A search across dozens of sources otherwise kept a thread per request waking twenty times a second just
/// to look at the same directory; the old wait also added up to 50 ms to every script or CatPawOpen answer.
final class JobWatcher: @unchecked Sendable {
    private let condition = NSCondition()
    private var generation = 0
    private var sources: [DispatchSourceFileSystemObject] = []
    private var waiters: [UUID: (continuation: CheckedContinuation<Bool, Never>, timer: DispatchWorkItem)] = [:]
    private let queue = DispatchQueue(label: "tvbox.job-watcher", qos: .utility)

    init(directories: [URL]) {
        for directory in directories {
            let descriptor = open(directory.path, O_EVTONLY)
            guard descriptor >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: descriptor, eventMask: [.write, .rename, .extend, .delete, .attrib], queue: queue)
            source.setEventHandler { [weak self] in self?.changed() }
            source.setCancelHandler { close(descriptor) }
            source.resume()
            sources.append(source)
        }
    }

    func cancel() {
        for source in sources { source.cancel() }
        sources.removeAll()
        condition.lock()
        let pending = Array(waiters.values)
        waiters.removeAll()
        condition.unlock()
        for waiter in pending {
            waiter.timer.cancel()
            waiter.continuation.resume(returning: false)
        }
    }

    deinit { cancel() }

    /// Wakes every waiter now (for example because the host process ended).
    func notify() { changed() }

    private func changed() {
        condition.lock()
        generation &+= 1
        condition.broadcast()
        let pending = Array(waiters.values)
        waiters.removeAll()
        condition.unlock()
        for waiter in pending {
            waiter.timer.cancel()
            waiter.continuation.resume(returning: true)
        }
    }

    var currentGeneration: Int {
        condition.lock(); defer { condition.unlock() }
        return generation
    }

    /// Blocks the calling thread until the watched directories change after `seen`, or `deadline` (capped at 250 ms
    /// so callers can recheck cancellation and a dead process) passes.
    @discardableResult
    func wait(forGeneration seen: Int, until deadline: Date) -> Bool {
        condition.lock(); defer { condition.unlock() }
        let slice = min(deadline, Date().addingTimeInterval(0.25))
        while generation == seen && Date() < slice {
            if !condition.wait(until: slice) { break }
        }
        return generation != seen
    }

    /// Await a change (or a 250 ms timer, so callers recheck cancellation). Racing a change with the timer resumes
    /// the continuation exactly once.
    func waitAsync(forGeneration seen: Int, until deadline: Date) async -> Bool {
        if currentGeneration != seen { return true }
        let id = UUID()
        return await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            condition.lock()
            if generation != seen || Date() >= deadline {
                let changed = generation != seen
                condition.unlock()
                continuation.resume(returning: changed)
                return
            }
            let timer = DispatchWorkItem { [weak self] in self?.finish(id) }
            waiters[id] = (continuation, timer)
            condition.unlock()
            let delay = max(0, min(0.25, deadline.timeIntervalSinceNow))
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + delay, execute: timer)
        }
    }

    private func finish(_ id: UUID) {
        condition.lock()
        let waiter = waiters.removeValue(forKey: id)
        condition.unlock()
        waiter?.timer.cancel()
        waiter?.continuation.resume(returning: false)
    }
}
#endif
