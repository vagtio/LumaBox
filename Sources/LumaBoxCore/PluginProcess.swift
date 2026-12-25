#if os(macOS)
import Foundation

/// The Mac's plugin runtime: one long-lived desktop JVM (`tvbox.runtime.ProcessHost`) serving
/// the same requests the embedded JVM serves on iOS and tvOS. Requests run concurrently in it;
/// `SerializedPluginWorker` decides how many. Commands go in on stdin as JSON lines and each
/// answer comes back as an atomically written file, so a large reply never blocks a pipe.
/// The host signals READY and DONE on stdout, so waiting callers sleep until their answer is
/// written instead of reading the response directory every 20 ms (which kept dozens of threads
/// waking 50 times a second during a search).
/// The process starts on first use and again after it exits or `restart()`.
final class PluginProcess: @unchecked Sendable {
    static let shared = PluginProcess()
    static let available: Bool = {
        guard let resources = Bundle.main.resourceURL else { return false }
        let host = resources.appendingPathComponent("JavaHost")
        return FileManager.default.isExecutableFile(atPath: host.appendingPathComponent("jre/bin/java").path)
            && FileManager.default.fileExists(atPath: host.appendingPathComponent("host.jar").path)
    }()

    private final class Instance: @unchecked Sendable {
        let process = Process()
        let input = Pipe.toPluginHost()
        let output = Pipe()
        let errorOutput = Pipe()
        let root: URL
        let condition = NSCondition()
        /// Calls whose answer file the host will write.
        private var waiting = Set<String>()
        /// Calls the host reported done; their answer file can be read.
        var finished = Set<String>()
        private var buffer = Data()
        var ready = false
        var stopped = false
        init(root: URL) { self.root = root }
        var responses: URL { root.appendingPathComponent("responses", isDirectory: true) }

        func register(_ id: String) {
            condition.lock(); waiting.insert(id); condition.unlock()
        }
        func discard(_ id: String) {
            condition.lock(); waiting.remove(id); finished.remove(id); condition.unlock()
        }
        func markDone(_ id: String) {
            condition.lock()
            if waiting.remove(id) != nil { finished.insert(id); condition.broadcast() }
            condition.unlock()
        }
        func terminated() {
            condition.lock(); stopped = true; condition.broadcast(); condition.unlock()
        }
        /// Reads stdout line by line: READY/DONE are protocol signals, anything else is plugin output for diagnostics.
        func consumeOutput(_ data: Data, captured: DiagnosticOutput) {
            if data.isEmpty {
                condition.lock()
                let rest = buffer; buffer.removeAll()
                condition.unlock()
                if !rest.isEmpty { captured.accept(rest) }
                captured.accept(Data(), end: true)
                return
            }
            var lines: [String] = []
            condition.lock()
            buffer.append(data)
            while let newline = buffer.firstIndex(of: 10) {
                let raw = buffer[buffer.startIndex..<newline]
                buffer.removeSubrange(buffer.startIndex...newline)
                let text = String(decoding: raw, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty { continue }
                if text == "READY" {
                    ready = true
                    condition.broadcast()
                } else if text.hasPrefix("DONE ") {
                    let id = String(text.dropFirst(5))
                    if waiting.remove(id) != nil { finished.insert(id); condition.broadcast() }
                } else {
                    lines.append(text)
                }
            }
            // A plugin line without a newline must not grow this buffer without bound.
            var overflow: Data?
            if buffer.count > 256_000 {
                overflow = buffer; buffer.removeAll()
            }
            condition.unlock()
            if !lines.isEmpty { captured.accept(Data((lines.joined(separator: "\n") + "\n").utf8)) }
            if let overflow { captured.accept(overflow) }
        }
    }
    /// Guards `instance` and writes to its stdin.
    private let lock = NSLock()
    private var instance: Instance?

    /// Blocks the calling worker thread until Java answers or the process exits.
    func call(resources: String, json: String) -> Result<String, Error> {
        let current: Instance
        do { current = try running(resources: resources) } catch { return .failure(error) }
        let id = UUID().uuidString
        let response = current.responses.appendingPathComponent(id + ".json")
        current.register(id)
        do {
            try lock.withLock {
                try current.input.fileHandleForWriting.write(contentsOf: Data("{\"id\":\"\(id)\",\"input\":\(json)}\n".utf8))
            }
        } catch {
            current.discard(id)
            return .failure(TVError.unsupported(L10n.text("The plugin stopped unexpectedly. Retry this source.")))
        }
        // The worker's own watchdog decides when a call is too slow; this only notices a dead or silent host.
        let deadline = Date().addingTimeInterval(180)
        while Date() < deadline {
            if let data = try? Data(contentsOf: response) {
                try? FileManager.default.removeItem(at: response)
                current.discard(id)
                return .success(String(decoding: data, as: UTF8.self))
            }
            current.condition.lock()
            let stopped = current.stopped
            let done = current.finished.contains(id)
            if !stopped, !done {
                _ = current.condition.wait(until: min(deadline, Date().addingTimeInterval(0.25)))
            }
            current.condition.unlock()
            if stopped {
                if let data = try? Data(contentsOf: response) {
                    try? FileManager.default.removeItem(at: response)
                    current.discard(id)
                    return .success(String(decoding: data, as: UTF8.self))
                }
                current.discard(id)
                return .failure(TVError.unsupported(L10n.text("The plugin stopped unexpectedly. Retry this source.")))
            }
            if !current.process.isRunning, (try? Data(contentsOf: response)) == nil {
                current.discard(id)
                return .failure(TVError.unsupported(L10n.text("The plugin stopped unexpectedly. Retry this source.")))
            }
            if done { usleep(500) }
        }
        current.discard(id)
        try? FileManager.default.removeItem(at: response)
        return .failure(TVError.unsupported(L10n.text("The source took too long to respond, so LumaBox stopped waiting. Try another line, or try again later.")))
    }
    /// Starts the JVM without sending a plugin request (app launch): its start-up is off the first search's path.
    func warm() {
        guard let resources = Bundle.main.resourcePath else { return }
        _ = try? running(resources: resources)
    }
    /// Stops the host; the next call starts a fresh one. In-flight calls fail.
    func restart() {
        let retired = lock.withLock { () -> Instance? in defer { instance = nil }; return instance }
        if let retired { stop(retired) }
    }

    private func running(resources: String) throws -> Instance {
        try lock.withLock {
            if let instance, instance.process.isRunning { return instance }
            if let instance { stop(instance) }
            let started = try start(host: URL(fileURLWithPath: resources).appendingPathComponent("JavaHost"))
            instance = started
            return started
        }
    }

    private func start(host: URL) throws -> Instance {
        let root = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("com.lumabox.data/PluginHost/" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let started = Instance(root: root)
        let process = started.process
        process.executableURL = host.appendingPathComponent("jre/bin/java")
        // Lazy DEX conversion: a source only converts the classes it actually loads, as on iOS and tvOS.
        // The source cache keeps 64 opened spiders per archive (the old 24 restarted most of a large
        // subscription on every search) and opens up to 12 new ones side by side.
        let cores = max(1, ProcessInfo.processInfo.activeProcessorCount)
        let openers = max(8, min(24, cores * 2))
        process.arguments = ["-Xms64m", "-Xmx2g", "-XX:+DisableExplicitGC", "--add-opens", "java.base/java.lang=ALL-UNNAMED", "--add-opens", "java.base/sun.net.www.protocol.jar=ALL-UNNAMED",
                             "-Dtvbox.lazyDex=true", "-Dorg.slf4j.simpleLogger.defaultLogLevel=error",
                             "-Dlumabox.openConcurrency=\(openers)", "-Dlumabox.sourceLimit=64",
                             "-cp", host.appendingPathComponent("host.jar").path + ":" + host.appendingPathComponent("lib/*").path,
                             "-Djava.io.tmpdir=\(root.path)",
                             "tvbox.runtime.ProcessHost", root.path]
        // Keep temp files inside the host root (the writable area under the sandbox).
        var environment = ProcessInfo.processInfo.environment
        environment["TMPDIR"] = root.path
        process.environment = environment
        // Confine the JVM to the kernel Seatbelt sandbox (no-op on fallback). macOS only.
        // Requests keep their sessions, profiles and converted classes in EmbeddedPlugins under
        // Application Support, outside this root, so that folder is the profile directory.
        if let executable = process.executableURL {
            let confined = SpiderSandbox.wrap(executable: executable, arguments: process.arguments ?? [], host: host, cacheRoot: root, job: root, profile: EmbeddedJarHost.storageRoot)
            process.executableURL = confined.executable
            process.arguments = confined.arguments
        }
        process.currentDirectoryURL = root
        process.standardInput = started.input
        process.standardOutput = started.output
        process.standardError = started.errorOutput
        let context = "host=\(root.lastPathComponent.prefix(8))"
        let captured = DiagnosticOutput(context: context)
        started.output.fileHandleForReading.readabilityHandler = { [weak started] handle in
            let data = handle.availableData
            started?.consumeOutput(data, captured: captured)
            if data.isEmpty { handle.readabilityHandler = nil }
        }
        started.errorOutput.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            captured.accept(data, end: data.isEmpty)
            if data.isEmpty { handle.readabilityHandler = nil }
        }
        process.terminationHandler = { [weak started] process in
            started?.terminated()
            PluginChildren.shared.ended(process.processIdentifier)
            Diagnostics.shared.record(process.terminationStatus == 0 ? .info : .warning, "jar.process",
                                      "\(context) exited status=\(process.terminationStatus) reason=\(process.terminationReason.rawValue)")
        }
        try process.run()
        PluginChildren.shared.started(process)
        Diagnostics.shared.record(.info, "jar.process", "\(context) started pid=\(process.processIdentifier)")
        // The JVM itself starts in about a second; plugin start-up happens per request. READY wakes us at once;
        // checking ready.json keeps compatibility with a host build that only writes the file.
        let ready = root.appendingPathComponent("ready.json")
        let deadline = Date().addingTimeInterval(60)
        started.condition.lock()
        while !started.ready && !started.stopped && Date() < deadline {
            _ = started.condition.wait(until: min(deadline, Date().addingTimeInterval(0.1)))
            if !started.ready, FileManager.default.fileExists(atPath: ready.path) { started.ready = true }
        }
        let ok = started.ready && process.isRunning
        started.condition.unlock()
        guard ok else {
            stop(started)
            throw TVError.unsupported(L10n.text("The plugin took too long to initialize. Retry or choose another source."))
        }
        PluginPreparation.runtimeReady = true
        return started
    }

    private func stop(_ instance: Instance) {
        instance.terminated()
        try? instance.input.fileHandleForWriting.close()
        if instance.process.isRunning {
            instance.process.terminate()
            for _ in 0..<20 where instance.process.isRunning { usleep(50_000) }
            if instance.process.isRunning { kill(instance.process.processIdentifier, SIGKILL) }
        }
        instance.output.fileHandleForReading.readabilityHandler = nil
        instance.errorOutput.fileHandleForReading.readabilityHandler = nil
        try? FileManager.default.removeItem(at: instance.root)
    }
}
#endif
