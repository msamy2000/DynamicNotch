import Foundation
import Observation

public struct NowPlayingInfo: Equatable, Sendable {
    public let title: String
    public let artist: String
    public let isPlaying: Bool
    public let appName: String

    public init(title: String, artist: String, isPlaying: Bool, appName: String = "Music") {
        self.title = title
        self.artist = artist
        self.isPlaying = isPlaying
        self.appName = appName
    }

    public static let empty = NowPlayingInfo(title: "", artist: "", isPlaying: false)
}

@MainActor
@Observable
public final class NowPlayingService {
    public private(set) var info: NowPlayingInfo = .empty
    public var onChange: ((NowPlayingInfo) -> Void)?

    private var observers: [NSObjectProtocol] = []

    public init() {}

    public func startObserving() {
        stopObserving()
        let dnc = DistributedNotificationCenter.default()

        let musicObs = dnc.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] note in
            let userInfo = note.userInfo
            let name = userInfo?["Name"] as? String ?? ""
            let artist = userInfo?["Artist"] as? String ?? ""
            let state = userInfo?["Player State"] as? String ?? ""
            let playing = (state == "Playing")
            Task { @MainActor [weak self] in
                self?.update(NowPlayingInfo(title: name, artist: artist, isPlaying: playing, appName: "Music"))
            }
        }

        let spotifyObs = dnc.addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] note in
            let userInfo = note.userInfo
            let name = userInfo?["Name"] as? String ?? ""
            let artist = userInfo?["Artist"] as? String ?? ""
            let state = userInfo?["Player State"] as? String ?? ""
            let playing = (state == "Playing")
            Task { @MainActor [weak self] in
                self?.update(NowPlayingInfo(title: name, artist: artist, isPlaying: playing, appName: "Spotify"))
            }
        }

        observers = [musicObs, spotifyObs]
    }

    public func stopObserving() {
        let dnc = DistributedNotificationCenter.default()
        for obs in observers {
            dnc.removeObserver(obs)
        }
        observers.removeAll()
    }

    public func update(_ newInfo: NowPlayingInfo) {
        guard newInfo != info else { return }
        info = newInfo
        onChange?(newInfo)
    }

    public func togglePlayPause() {
        runAppleScript("tell application \"\(info.appName.isEmpty ? "Music" : info.appName)\" to playpause")
    }

    public func nextTrack() {
        runAppleScript("tell application \"\(info.appName.isEmpty ? "Music" : info.appName)\" to next track")
    }

    public func previousTrack() {
        runAppleScript("tell application \"\(info.appName.isEmpty ? "Music" : info.appName)\" to previous track")
    }

    private func runAppleScript(_ script: String) {
        DispatchQueue.global(qos: .utility).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", script]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try? process.run()
        }
    }
}
