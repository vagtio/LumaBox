#if os(macOS)
import Foundation

/// Python sources on the Mac share one long-lived Python host process (`host.py --host`), the way the embedded
/// interpreter serves every Python source on iPhone, iPad and Apple TV. One process per source made a search across
/// dozens of Python sources spawn dozens of interpreters (each importing requests/lxml/cryptography again and using
/// tens of MB), and the old three-session cache restarted most of them on the next search. The shared host keeps one
/// interpreter, per-source sessions (the same `handle()` slots iOS uses) and answers different sources side by side.
actor SharedPythonHost {
    static let shared = SharedPythonHost()
    static var available: Bool { LocalJarHost.pythonAvailable }

    static let jarRoot: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("com.lumabox.data/JarHost", isDirectory: true)
    /// Plugin profiles keep the same location the per-source Python process used, so saved sign-ins survive.
    static let profilesRoot: URL = jarRoot.appendingPathComponent("Profiles", isDirectory: true)

    private var connection: PythonHostConnection?
    private var starting: Task<PythonHostConnection, Error>?
    /// The profile each source key last asked with, so a sign-in allowance can restart just that source.
    private var profiles: [String: String] = [:]

    func request(site: Site, jarURL: URL, params: [String: String], http: HTTPClient, origin: URL, progress: PluginPreparation? = nil) async throws -> [String: JSONValue] {
        guard Self.available, let host = OptionalRuntimes.availableHost(.python) else {
            await MainActor.run { OptionalRuntimeManager.shared.requestInstallPrompt(.python) }
            throw TVError.unsupported(L10n.text("The Python spider runtime is not installed. Install it in Settings › Optional Runtimes, or retry the source."))
        }
        if !Self.hostSupportsShared(host) {
            try? await Self.ensureHostScripts(host)
            // An app still carrying an older payload keeps working through the per-source Python host.
            if !Self.hostSupportsShared(host) {
                return try await LocalJarHost.shared.request(site: site, jarURL: jarURL, params: params, http: http, scriptOrigin: origin, progress: progress)
            }
        }
        let started = ContinuousClock.now
        let kind = EmbeddedJarHost.kind(params)
        Diagnostics.shared.record(.info, "jar.request", "source=\(site.key) python \(kind) begin")
        let package = try await PluginDownloads.shared.package(at: jarURL, http: http) { stage, received, expected in
            progress?.report(stage, received: received, expected: expected)
        }
        try Task.checkCancellation()
        try PluginDownloads.refuseWebPageScript(package.data)
        progress?.report(.verifying)
        let data = package.data, digest = package.sha256
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let configuration = try encoder.encode(site.raw)
        let identity = Data((jarURL.absoluteString + "\n" + site.key + "\n" + site.api + "\n" + origin.absoluteString).utf8) + configuration
        let profileKey = PluginChecksum.sha256(identity)
        let sessionKey = profileKey + "-" + digest
        profiles[site.key] = profileKey
        let connection = try await self.connection(host: host)
        try Task.checkCancellation()
        // A private script runs from a file its host deletes as it reads it (PrivateScript); the shared host's
        // `handle` reads `scriptEphemeral` and opens it into memory (never keeping the source on disk).
        let sealed = PrivateScript.header(of: data) != nil
        let contents = sealed ? Data(try PrivateScript.open(String(decoding: data, as: UTF8.self)).utf8) : data
        let scripts = connection.root.appendingPathComponent("Sources", isDirectory: true)
        try FileManager.default.createDirectory(at: scripts, withIntermediateDirectories: true)
        let scriptFile = scripts.appendingPathComponent((sealed ? UUID().uuidString : digest) + ".py")
        if sealed || !FileManager.default.fileExists(atPath: scriptFile.path) {
            try contents.write(to: scriptFile, options: .atomic)
        }
        let cache = connection.root.appendingPathComponent("Caches/" + sessionKey, isDirectory: true)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        let profile = Self.profilesRoot.appendingPathComponent(profileKey, isDirectory: true)
        try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
        var ext = ""
        if let value = try site.pluginExtension(origin: origin) { ext = try value.string ?? String(decoding: encoder.encode(value), as: UTF8.self) }
        // A legacy `py_` source's ext is the script itself; the host then reads `?extend=` from it.
        if site.api.hasPrefix("py_") { ext = "" }
        let limit: Double = kind == "search" ? 22 : kind == "play" ? 25 : kind == "proxy" ? 35 : 60
        var input: [String: JSONValue] = [
            "session": .string(sessionKey), "script": .string(scriptFile.path), "cache": .string(cache.path),
            "profile": .string(profile.path), "api": .string(jarURL.absoluteString), "key": .string(site.sourceKey),
            "ext": .string(ext), "params": .object(params.mapValues(JSONValue.string)),
            "drives": DriveAccess.call?.payload ?? .object([:]), "timeoutSeconds": .number(limit),
        ]
        if sealed { input["scriptEphemeral"] = .bool(true) }
        if case .object(let relay) = await CloudflareRelay.shared.settings(),
           let port = relay["port"]?.int, let token = relay["token"]?.string {
            input["cloudflare"] = .object(["port": .number(Double(port)), "token": .string(token)])
        }
        let id = UUID().uuidString
        var payload = try encoder.encode(JSONValue.object(["id": .string(id), "request": .object(input)]))
        payload.append(0x0A)
        progress?.report(.loading)
        try connection.send(payload)
        let response = try await connection.wait(id: id, timeout: limit + 15)
        let envelope = try JSONDecoder().decode([String: JSONValue].self, from: response)
        DriveAccess.call?.absorb(envelope)
        if let message = PluginFailure.message(envelope) {
            Diagnostics.shared.record(.error, "jar.request", "source=\(site.key) python \(kind) failed duration=\(started.duration(to: .now)) error=\(message)")
            throw TVError.unsupported(message)
        }
        guard let text = envelope["result"]?.string, !text.isEmpty else {
            throw TVError.unsupported(L10n.text("The plugin returned no content. Try another source."))
        }
        Diagnostics.shared.record(.info, "jar.request", "source=\(site.key) python \(kind) complete duration=\(started.duration(to: .now)) bytes=\(text.utf8.count)")
        return try JSONDecoder().decode([String: JSONValue].self, from: Data(text.utf8))
    }

    /// Let `sourceKey`'s next request open its spider afresh, after its subscription was just allowed a drive sign-in
    /// its spider looked for in init() (`DriveAccess`).
    func close(sourceKey: String) async {
        guard let connection, let profile = profiles[sourceKey] else { return }
        await sendControl(connection: connection, profile: profile)
    }

    /// Restart every source's spider, e.g. after cloud-drive accounts changed or the plugin cache was cleared.
    func restartAll() async {
        guard let connection else { return }
        profiles.removeAll()
        await sendControl(connection: connection, control: "restart_all")
    }

    private func sendControl(connection: PythonHostConnection, control: String = "restart", profile: String = "") async {
        let id = UUID().uuidString
        let command: [String: JSONValue] = ["id": .string(id), "control": .string(control), "profile": .string(profile)]
        guard let payload = try? JSONEncoder().encode(JSONValue.object(command)), connection.isRunning else { return }
        var line = payload; line.append(0x0A)
        do {
            try connection.send(line)
            _ = try await connection.wait(id: id, timeout: 5)
        } catch {
            // A closed host answers no control commands; its next request starts a fresh one.
            if connection === self.connection { self.connection = nil }
        }
    }

    private func connection(host: URL) async throws -> PythonHostConnection {
        if let connection, connection.isRunning { return connection }
        if let starting { return try await starting.value }
        let task = Task { try await Self.start(host: host) }
        starting = task
        do {
            let connection = try await task.value
            self.connection = connection
            starting = nil
            return connection
        } catch {
            starting = nil
            throw error
        }
    }

    private static func hostSupportsShared(_ host: URL) -> Bool {
        (try? String(contentsOf: host.appendingPathComponent("host.py"), encoding: .utf8))?.contains("def host_mode(") == true
    }
    /// An installed Python runtime from an earlier build has the old single-source `host.py` (no `--host` mode).
    /// Refresh its host scripts from the app's runtime payload once, keeping the interpreter and site-packages installed.
    private static func ensureHostScripts(_ host: URL) async throws {
        if Self.hostSupportsShared(host) { return }
        guard let archive = Bundle.main.resourceURL?.appendingPathComponent("RuntimePayloads.tar.xz"),
              FileManager.default.fileExists(atPath: archive.path) else { return }
        let parent = host.deletingLastPathComponent()
        let failed: String? = await Task.detached(priority: .utility) {
            do {
                try OptionalRuntimes.run("/usr/bin/tar", ["-xJf", archive.path, "-C", parent.path,
                                                           "PythonHost/host.py", "PythonHost/cancellation.py",
                                                           "PythonHost/base", "PythonHost/spider.sb"])
                return nil
            } catch { return error.localizedDescription }
        }.value
        if let failed {
            Diagnostics.shared.record(.warning, "jar.python", "could not refresh installed Python host: \(failed)")
        }
    }
    private static func start(host: URL) async throws -> PythonHostConnection {
        let base = jarRoot
        let root = base.appendingPathComponent("Sessions/" + UUID().uuidString, isDirectory: true)
        // Marked before it exists, so clearing the plugin cache never removes a live shared host's workspace.
        JarHostSessions.started(root)
        try await Self.ensureHostScripts(host)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("responses", isDirectory: true), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: profilesRoot, withIntermediateDirectories: true)
        let process = Process()
        let input = Pipe.toPluginHost()
        let output = Pipe()
        process.executableURL = host.appendingPathComponent("python/bin/python3")
        // -I ignores user site-packages and PYTHON* variables; -B keeps the signed bundle unmodified.
        process.arguments = ["-I", "-B", "-u", host.appendingPathComponent("host.py").path, "--host", root.path]
        var environment = ProcessInfo.processInfo.environment
        environment["TMPDIR"] = root.path
        process.environment = environment
        let confined = SpiderSandbox.wrap(executable: process.executableURL!, arguments: process.arguments ?? [],
                                          host: host, cacheRoot: base, job: root, profile: profilesRoot, accounts: false)
        process.executableURL = confined.executable
        process.arguments = confined.arguments
        process.currentDirectoryURL = root
        process.standardInput = input; process.standardOutput = output; process.standardError = output
        let diagnostic = DiagnosticOutput(context: "python host")
        let watcher = JobWatcher(directories: [root, root.appendingPathComponent("responses")])
        let connection = PythonHostConnection(process: process, input: input, output: output, root: root, watcher: watcher, diagnostic: diagnostic)
        output.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            diagnostic.accept(data, end: data.isEmpty)
            if data.isEmpty { handle.readabilityHandler = nil }
        }
        process.terminationHandler = { [weak connection] process in
            PluginChildren.shared.ended(process.processIdentifier)
            connection?.terminated()
            Diagnostics.shared.record(process.terminationStatus == 0 ? .info : .warning, "jar.process",
                                      "python host exited status=\(process.terminationStatus) reason=\(process.terminationReason.rawValue)")
        }
        do { try process.run() } catch {
            output.fileHandleForReading.readabilityHandler = nil
            watcher.cancel()
            JarHostSessions.ended(root)
            try? FileManager.default.removeItem(at: root)
            throw error
        }
        PluginChildren.shared.started(process)
        Diagnostics.shared.record(.info, "jar.process", "python host started pid=\(process.processIdentifier)")
        // Wait for host.py's ready.json without polling: the directory watcher wakes on its creation.
        let ready = root.appendingPathComponent("ready.json")
        let deadline = Date().addingTimeInterval(30)
        var readyOK = false
        while Date() < deadline {
            let seen = watcher.currentGeneration
            if FileManager.default.fileExists(atPath: ready.path) { readyOK = process.isRunning; break }
            guard process.isRunning else { break }
            _ = await watcher.waitAsync(forGeneration: seen, until: min(deadline, Date().addingTimeInterval(0.25)))
        }
        guard readyOK else {
            connection.stop()
            throw TVError.unsupported(L10n.text("The plugin took too long to initialize. Retry or choose another source."))
        }
        return connection
    }
}

/// One stdin/stdout connection to the shared Python host. Writes are serialized; answers arrive as files and wake
/// waiters through `JobWatcher` instead of being polled.
final class PythonHostConnection: @unchecked Sendable {
    let process: Process
    let root: URL
    private let input: FileHandle
    private let output: Pipe
    private let responses: URL
    private let watcher: JobWatcher
    private let diagnostic: DiagnosticOutput
    private let lock = NSLock()
    private var stopped = false
    private var cleaned = false

    init(process: Process, input: Pipe, output: Pipe, root: URL, watcher: JobWatcher, diagnostic: DiagnosticOutput) {
        self.process = process; self.root = root; self.input = input.fileHandleForWriting; self.output = output
        self.responses = root.appendingPathComponent("responses", isDirectory: true); self.watcher = watcher; self.diagnostic = diagnostic
    }

    var isRunning: Bool {
        lock.lock(); defer { lock.unlock() }
        return !stopped && process.isRunning
    }

    func send(_ data: Data) throws {
        lock.lock(); defer { lock.unlock() }
        guard !stopped, process.isRunning else {
            throw TVError.unsupported(L10n.text("The plugin stopped unexpectedly. Retry this source."))
        }
        do { try input.write(contentsOf: data) }
        catch { throw TVError.unsupported(L10n.text("The plugin stopped unexpectedly. Retry this source.")) }
    }

    func wait(id: String, timeout: TimeInterval) async throws -> Data {
        let file = responses.appendingPathComponent(id + ".json")
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            try Task.checkCancellation()
            let seen = watcher.currentGeneration
            if let data = try? Data(contentsOf: file) {
                try? FileManager.default.removeItem(at: file)
                return data
            }
            guard isRunning else { throw TVError.unsupported(L10n.text("The plugin stopped unexpectedly. Retry this source.")) }
            let slice = min(deadline, Date().addingTimeInterval(0.25))
            _ = await watcher.waitAsync(forGeneration: seen, until: slice)
        }
        throw TVError.unsupported(L10n.text("The source took too long to respond, so LumaBox stopped waiting. Try another line, or try again later."))
    }

    func terminated() {
        lock.lock(); stopped = true; lock.unlock()
        watcher.notify()
        cleanup()
    }

    func stop() {
        lock.lock()
        let already = stopped
        stopped = true
        lock.unlock()
        watcher.notify()
        if !already { try? input.close() }
        if process.isRunning {
            process.terminate()
            for _ in 0..<20 where process.isRunning { usleep(50_000) }
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
        cleanup()
    }

    private func cleanup() {
        lock.lock()
        guard !cleaned else { lock.unlock(); return }
        cleaned = true
        lock.unlock()
        watcher.cancel()
        output.fileHandleForReading.readabilityHandler = nil
        diagnostic.accept(Data(), end: true)
        try? output.fileHandleForReading.close()
        try? output.fileHandleForWriting.close()
        try? FileManager.default.removeItem(at: root)
        JarHostSessions.ended(root)
    }
}
#endif
