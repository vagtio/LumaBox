#if os(macOS)
import Foundation
import Observation
import CryptoKit

/// Optional script runtimes for the Mac: JavaScript (Node) and Python spiders.
/// They are not bundled in the slim app; on first use the app offers to install one from a local
/// system runtime (Node 22+ / Python 3.12) or download the official standalone build.
public enum ScriptRuntimeKind: String, Sendable, CaseIterable, Identifiable {
    case javascript, python

    public var id: String { rawValue }
    public var folderName: String { self == .javascript ? "ScriptHost" : "PythonHost" }
    public var approximateSize: String { self == .javascript ? "50 MB" : "25 MB" }
    public var title: String {
        switch self {
        case .javascript: L10n.text("JavaScript Spider Runtime")
        case .python: L10n.text("Python Spider Runtime")
        }
    }
}

public enum OptionalRuntimes {
    public static let storage: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("com.lumabox.macos", isDirectory: true)
            .appendingPathComponent("OptionalRuntimes", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    public static func hostDirectory(_ kind: ScriptRuntimeKind) -> URL {
        storage.appendingPathComponent(kind.folderName, isDirectory: true)
    }

    public static func isInstalled(_ kind: ScriptRuntimeKind) -> Bool {
        availableHost(kind) != nil
    }

    /// The usable host folder: the installed optional runtime first, then a host bundled by another build.
    public static func availableHost(_ kind: ScriptRuntimeKind) -> URL? {
        let installed = hostDirectory(kind)
        if validHost(installed, kind) { return installed }
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent(kind.folderName, isDirectory: true), validHost(bundled, kind) { return bundled }
        return nil
    }

    static func validHost(_ dir: URL, _ kind: ScriptRuntimeKind) -> Bool {
        let fm = FileManager.default
        switch kind {
        case .javascript:
            return fm.isExecutableFile(atPath: dir.appendingPathComponent("node").path)
                && fm.fileExists(atPath: dir.appendingPathComponent("host.mjs").path)
        case .python:
            return fm.isExecutableFile(atPath: dir.appendingPathComponent("python/bin/python3").path)
                && fm.fileExists(atPath: dir.appendingPathComponent("host.py").path)
        }
    }

    /// Installs one optional runtime into Application Support. The host payload (host scripts, assets,
    /// Python libraries) ships compressed in the app bundle; the interpreter comes from this Mac when
    /// a compatible one is installed, otherwise the official standalone build is downloaded.
    public static func install(_ kind: ScriptRuntimeKind, progress: @escaping @Sendable (String) -> Void) async throws {
        let fm = FileManager.default
        let root = storage.appendingPathComponent(".install-\(kind.rawValue)-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        guard let archive = Bundle.main.resourceURL?.appendingPathComponent("RuntimePayloads.tar.xz"),
              fm.fileExists(atPath: archive.path) else {
            throw TVError.unsupported(L10n.text("The runtime payload is missing from the app bundle."))
        }
        progress(L10n.text("Extracting host files…"))
        try run("/usr/bin/tar", ["-xJf", archive.path, "-C", root.path, kind.folderName])
        let staged = root.appendingPathComponent(kind.folderName, isDirectory: true)
        guard fm.fileExists(atPath: staged.path) else {
            throw TVError.unsupported(L10n.text("The runtime payload could not be extracted."))
        }
        switch kind {
        case .javascript:
            if let node = findSystemNode() {
                progress(L10n.text("Using this Mac's Node.js…"))
                let dst = staged.appendingPathComponent("node")
                try? fm.removeItem(at: dst)
                try fm.copyItem(at: node.url, to: dst)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dst.path)
                if let license = node.license { try? fm.copyItem(at: license, to: staged.appendingPathComponent("LICENSE.node")) }
            } else {
                progress(L10n.text("Downloading Node.js…"))
                let extracted = root.appendingPathComponent("node-download", isDirectory: true)
                try fm.createDirectory(at: extracted, withIntermediateDirectories: true)
                let tar = root.appendingPathComponent("node.tar.gz")
                try await download(nodeURL, to: tar, expectedSHA256: nodeSHA)
                try run("/usr/bin/tar", ["-xzf", tar.path, "-C", extracted.path])
                let entries = try fm.contentsOfDirectory(at: extracted, includingPropertiesForKeys: nil)
                guard let dir = entries.first(where: { $0.lastPathComponent.hasPrefix("node") && fm.fileExists(atPath: $0.appendingPathComponent("bin/node").path) }),
                      fm.isExecutableFile(atPath: dir.appendingPathComponent("bin/node").path) else {
                    throw TVError.unsupported(L10n.text("Node.js could not be extracted."))
                }
                let dst = staged.appendingPathComponent("node")
                try fm.copyItem(at: dir.appendingPathComponent("bin/node"), to: dst)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dst.path)
            }
        case .python:
            if let prefix = findSystemPython312() {
                progress(L10n.text("Using this Mac's Python 3.12…"))
                try run("/bin/cp", ["-R", prefix.path, staged.appendingPathComponent("python").path])
            } else {
                progress(L10n.text("Downloading Python 3.12…"))
                let extracted = root.appendingPathComponent("python-download", isDirectory: true)
                try fm.createDirectory(at: extracted, withIntermediateDirectories: true)
                let tar = root.appendingPathComponent("python.tar.gz")
                try await download(pythonURL, to: tar, expectedSHA256: pythonSHA)
                try run("/usr/bin/tar", ["-xzf", tar.path, "-C", extracted.path])
                let py = extracted.appendingPathComponent("python", isDirectory: true)
                guard fm.isExecutableFile(atPath: py.appendingPathComponent("bin/python3").path) else {
                    throw TVError.unsupported(L10n.text("Python could not be extracted."))
                }
                try fm.moveItem(at: py, to: staged.appendingPathComponent("python"))
            }
            guard fm.isExecutableFile(atPath: staged.appendingPathComponent("python/bin/python3").path) else {
                throw TVError.unsupported(L10n.text("Python 3.12 could not be prepared."))
            }
        }
        let dest = hostDirectory(kind)
        try fm.createDirectory(at: storage, withIntermediateDirectories: true)
        if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
        try fm.moveItem(at: staged, to: dest)
    }

    public static func remove(_ kind: ScriptRuntimeKind) {
        try? FileManager.default.removeItem(at: hostDirectory(kind))
    }

    // MARK: - Local interpreter discovery

    static func findSystemNode() -> (url: URL, license: URL?)? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var candidates: [URL] = [
            URL(fileURLWithPath: "/opt/homebrew/bin/node"),
            URL(fileURLWithPath: "/usr/local/bin/node"),
            URL(fileURLWithPath: "/usr/bin/node"),
            home.appendingPathComponent(".local/share/mise/installs/node/latest/bin/node"),
            home.appendingPathComponent(".volta/bin/node"),
        ]
        func appendDirectories(_ base: URL, prefix: String? = nil, suffix: String) {
            guard let entries = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) else { return }
            for entry in entries where prefix == nil || entry.lastPathComponent.hasPrefix(prefix!) {
                candidates.append(entry.appendingPathComponent(suffix))
            }
        }
        appendDirectories(home.appendingPathComponent(".local/share/mise/installs/node"), suffix: "bin/node")
        appendDirectories(home.appendingPathComponent(".nvm/versions/node"), suffix: "bin/node")
        appendDirectories(home.appendingPathComponent(".asdf/installs/nodejs"), suffix: "bin/node")
        appendDirectories(URL(fileURLWithPath: "/opt/homebrew/opt"), prefix: "node", suffix: "bin/node")
        var best: (url: URL, license: URL?, version: [Int])?
        for candidate in candidates {
            guard fm.isExecutableFile(atPath: candidate.path) else { continue }
            guard let version = commandVersion(candidate, flag: "--version"), version.first ?? 0 >= 22 else { continue }
            let resolved = candidate.resolvingSymlinksInPath()
            let dir = resolved.deletingLastPathComponent().deletingLastPathComponent()
            let license = [resolved.deletingLastPathComponent().appendingPathComponent("LICENSE"),
                           dir.appendingPathComponent("LICENSE")].first { fm.fileExists(atPath: $0.path) }
            if best == nil || version.lexicographicallyPrecedes(best!.version) { best = (candidate, license, version) }
        }
        return best.map { ($0.url, $0.license) }
    }

    static func findSystemPython312() -> URL? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var candidates: [URL] = [
            home.appendingPathComponent(".local/share/mise/installs/python/latest/bin/python3"),
            URL(fileURLWithPath: "/opt/homebrew/bin/python3.12"),
            URL(fileURLWithPath: "/usr/local/bin/python3.12"),
            URL(fileURLWithPath: "/usr/bin/python3.12"),
        ]
        func appendDirectories(_ base: URL, prefix: String? = nil) {
            guard let entries = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) else { return }
            for entry in entries where prefix == nil || entry.lastPathComponent.hasPrefix(prefix!) {
                candidates.append(entry.appendingPathComponent("bin/python3"))
                candidates.append(entry.appendingPathComponent("bin/python3.12"))
            }
        }
        appendDirectories(home.appendingPathComponent(".local/share/mise/installs/python"), prefix: "3.12")
        appendDirectories(home.appendingPathComponent(".pyenv/versions"), prefix: "3.12")
        appendDirectories(home.appendingPathComponent(".asdf/installs/python"), prefix: "3.12")
        for candidate in candidates {
            guard fm.isExecutableFile(atPath: candidate.path) else { continue }
            guard let raw = commandText(candidate, ["--version"]), raw.hasPrefix("Python 3.12.") else { continue }
            let resolved = candidate.resolvingSymlinksInPath()
            let prefix = resolved.deletingLastPathComponent().deletingLastPathComponent()
            guard fm.fileExists(atPath: prefix.appendingPathComponent("lib/python3.12").path) else { continue }
            return prefix
        }
        return nil
    }

    static func commandText(_ executable: URL, _ arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func commandVersion(_ executable: URL, flag: String) -> [Int]? {
        guard let text = commandText(executable, [flag]) else { return nil }
        // "v26.12.1" or "Python 3.12.13"
        guard let token = text.split(separator: " ").last else { return nil }
        let numbers = token.trimmingCharacters(in: CharacterSet(charactersIn: "v")).split(separator: ".").prefix(3).compactMap { Int($0) }
        return numbers.isEmpty ? nil : Array(numbers)
    }

    // MARK: - Downloading official runtimes

    static let nodeVersion = "v26.13.0"
    static let nodeSHA = "d38bd5e5a2ddce6bbb5ce45e46e208337da4d51fffe611e567fd32073d6439f6"
    static var nodeURL: URL {
        #if arch(arm64)
        URL(string: "https://nodejs.org/dist/\(nodeVersion)/node-\(nodeVersion)-darwin-arm64.tar.gz")!
        #else
        URL(string: "https://nodejs.org/dist/\(nodeVersion)/node-\(nodeVersion)-darwin-x64.tar.gz")!
        #endif
    }
    static let pythonURL = URL(string: "https://github.com/astral-sh/python-build-standalone/releases/download/20261215/cpython-3.12.16%2B20261215-aarch64-apple-darwin-install_only_stripped.tar.gz")!
    static let pythonSHA = "608715a9847420a9928bdf8d2fb8138b85fdd688880a5f957c25513160597255"

    static func download(_ url: URL, to file: URL, expectedSHA256: String) async throws {
        do {
            let (temporary, response) = try await URLSession.shared.download(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw TVError.unsupported(L10n.text("The runtime download failed."))
            }
            try? FileManager.default.removeItem(at: file)
            try FileManager.default.moveItem(at: temporary, to: file)
        }
        guard sha256Hex(of: file) == expectedSHA256 else {
            try? FileManager.default.removeItem(at: file)
            throw TVError.unsupported(L10n.text("The downloaded runtime failed its checksum."))
        }
    }

    static func sha256Hex(of file: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let data = (try? handle.read(upToCount: 1024 * 1024)) ?? nil
            guard let data, !data.isEmpty else { break }
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func run(_ executable: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        let errorPipe = Pipe()
        process.standardError = errorPipe
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let message = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            throw TVError.unsupported(message?.isEmpty == false ? message! : L10n.text("The runtime installer failed."))
        }
    }
}

/// UI state for the optional runtimes (Settings + the on-demand install prompt).
@MainActor @Observable public final class OptionalRuntimeManager {
    public static let shared = OptionalRuntimeManager()
    public var installed: Set<ScriptRuntimeKind> = []
    public var installing: Set<ScriptRuntimeKind> = []
    public var messages: [ScriptRuntimeKind: String] = [:]
    public var pendingPrompt: ScriptRuntimeKind?

    private init() { refresh() }

    public func refresh() {
        installed = Set(ScriptRuntimeKind.allCases.filter { OptionalRuntimes.isInstalled($0) })
    }

    public func install(_ kind: ScriptRuntimeKind) {
        guard !installing.contains(kind) else { return }
        installing.insert(kind)
        messages[kind] = L10n.text("Preparing…")
        Task.detached(priority: .userInitiated) {
            do {
                try await OptionalRuntimes.install(kind) { message in
                    Task { @MainActor in OptionalRuntimeManager.shared.messages[kind] = message }
                }
                await MainActor.run {
                    OptionalRuntimeManager.shared.installing.remove(kind)
                    OptionalRuntimeManager.shared.messages[kind] = nil
                    OptionalRuntimeManager.shared.refresh()
                }
            } catch {
                let text = error.localizedDescription
                await MainActor.run {
                    OptionalRuntimeManager.shared.installing.remove(kind)
                    OptionalRuntimeManager.shared.messages[kind] = text
                }
            }
        }
    }

    public func remove(_ kind: ScriptRuntimeKind) {
        OptionalRuntimes.remove(kind)
        refresh()
    }

    public func requestInstallPrompt(_ kind: ScriptRuntimeKind) {
        pendingPrompt = kind
    }
}
#endif
