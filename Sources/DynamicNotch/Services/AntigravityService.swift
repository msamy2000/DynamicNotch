import Foundation
import Observation
#if canImport(AppKit)
import AppKit
#endif

public enum AGYStatus: String, Codable, Sendable {
    case idle
    case running
    case waitingInput = "waiting_input"
    case completed
    case error
}

public struct AGYState: Codable, Equatable, Sendable {
    public let status: AGYStatus
    public let tool: String?
    public let message: String?
    public let progress: Double?
    public let updatedAt: TimeInterval?

    public init(
        status: AGYStatus,
        tool: String? = nil,
        message: String? = nil,
        progress: Double? = nil,
        updatedAt: TimeInterval? = nil
    ) {
        self.status = status
        self.tool = tool
        self.message = message
        self.progress = progress
        self.updatedAt = updatedAt
    }

    public static let idle = AGYState(status: .idle)
}

@MainActor
@Observable
public final class AntigravityService {
    public private(set) var state: AGYState = .idle
    public var onStateChange: ((AGYState) -> Void)?

    public let stateFileURL: URL
    private var fileDescriptor: Int32 = -1
    private var dispatchSource: DispatchSourceFileSystemObject?

    public static var defaultStateFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return appSupport
            .appendingPathComponent("DynamicNotch", isDirectory: true)
            .appendingPathComponent("agy-state.json")
    }

    public init(stateFileURL: URL = AntigravityService.defaultStateFileURL) {
        self.stateFileURL = stateFileURL
    }

    public func startWatching() {
        stopWatching()

        let dirURL = stateFileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        reloadFromDisk()

        // Watch the directory so atomic rename/replace of agy-state.json is always caught
        let fd = open(dirURL.path, O_EVTONLY)
        guard fd >= 0 else { return }
        fileDescriptor = fd

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete, .extend],
            queue: DispatchQueue.global(qos: .utility)
        )
        source.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.reloadFromDisk()
            }
        }
        source.setCancelHandler { [fd] in
            close(fd)
        }
        dispatchSource = source
        source.resume()
    }

    public func stopWatching() {
        dispatchSource?.cancel()
        dispatchSource = nil
        fileDescriptor = -1
    }

    @discardableResult
    public func reloadFromDisk() -> AGYState {
        guard let data = try? Data(contentsOf: stateFileURL),
              let decoded = try? JSONDecoder().decode(AGYState.self, from: data)
        else {
            return state
        }
        if decoded != state {
            state = decoded
            onStateChange?(decoded)
        }
        return state
    }

    public func applyState(_ newState: AGYState) {
        state = newState
        onStateChange?(newState)
    }

    public func focusAntigravity() {
        #if canImport(AppKit)
        let bundleIDs = ["com.google.antigravity", "com.antigravity.app"]
        for bid in bundleIDs {
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bid).first {
                app.activate(options: [.activateAllWindows])
                return
            }
        }
        if let app = NSWorkspace.shared.runningApplications.first(where: {
            ($0.localizedName ?? "").localizedCaseInsensitiveContains("Antigravity")
        }) {
            app.activate(options: [.activateAllWindows])
        }
        #endif
    }

    public static func installPlugin(
        from sourceDir: URL? = nil,
        to destinationDir: URL? = nil
    ) throws -> URL {
        let fm = FileManager.default
        let dest = destinationDir ?? fm.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/config/plugins/dynamic-notch", isDirectory: true)

        let src: URL
        if let sourceDir {
            src = sourceDir
        } else if let bundled = Bundle.main.resourceURL?.appendingPathComponent("agy-plugin/dynamic-notch", isDirectory: true),
                  fm.fileExists(atPath: bundled.path)
        {
            src = bundled
        } else {
            src = URL(fileURLWithPath: fm.currentDirectoryPath)
                .appendingPathComponent("agy-plugin/dynamic-notch", isDirectory: true)
        }

        try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.copyItem(at: src, to: dest)
        return dest
    }
}
