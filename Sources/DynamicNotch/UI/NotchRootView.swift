import SwiftUI

@MainActor
@Observable
public final class NotchViewModel {
    public var expansionState: NotchExpansionState = .collapsed
    public var primaryActivity: ActivityItem = ActivityItem(kind: .idle, title: "")
    public var isHiddenForFullscreen: Bool = false
    public var metrics: NotchMetrics

    public init(metrics: NotchMetrics = NotchGeometry.metrics(for: nil)) {
        self.metrics = metrics
    }
}

public struct NotchRootView: View {
    public let viewModel: NotchViewModel
    public let settings: SettingsStore
    public let timerService: TimerService
    public let nowPlayingService: NowPlayingService
    public let agyService: AntigravityService
    public let onOpenSettings: () -> Void
    public let onQuit: () -> Void

    public init(
        viewModel: NotchViewModel,
        settings: SettingsStore,
        timerService: TimerService,
        nowPlayingService: NowPlayingService,
        agyService: AntigravityService,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.settings = settings
        self.timerService = timerService
        self.nowPlayingService = nowPlayingService
        self.agyService = agyService
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
    }

    private var currentSize: CGSize {
        switch viewModel.expansionState {
        case .collapsed, .hovering:
            if viewModel.primaryActivity.kind == .idle {
                return viewModel.metrics.collapsedSize
            }
            return viewModel.metrics.wingSize(wingWidth: 96)
        case .expanded:
            return viewModel.metrics.expandedSize(width: 440, height: 164)
        }
    }

    private var hairlineProgress: Double? {
        guard settings.showPeripheralHairline else { return nil }
        if timerService.isRunning || timerService.remaining < timerService.totalDuration {
            return timerService.progress
        }
        if let p = viewModel.primaryActivity.progress {
            return p
        }
        return nil
    }

    public var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.black

            VStack(spacing: 0) {
                if viewModel.expansionState == .expanded {
                    expandedContent
                        .padding(.top, viewModel.metrics.notchRect.height + 6)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                } else if viewModel.primaryActivity.kind != .idle {
                    wingContent
                        .frame(height: viewModel.metrics.notchRect.height)
                        .padding(.horizontal, 10)
                }
            }
            .frame(width: currentSize.width, height: currentSize.height, alignment: .top)

            if let progress = hairlineProgress {
                let rect = viewModel.metrics.hairlineRect(forWidth: currentSize.width, progress: progress)
                Rectangle()
                    .fill(hairlineColor)
                    .frame(width: rect.width, height: rect.height)
                    .animation(.linear(duration: 0.25), value: progress)
            }
        }
        .frame(width: currentSize.width, height: currentSize.height)
        .clipShape(
            NotchShape(
                topCornerRadius: viewModel.expansionState == .expanded ? 14 : 10,
                bottomCornerRadius: viewModel.expansionState == .expanded ? 22 : 14
            )
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(viewModel.isHiddenForFullscreen ? 0 : 1)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: viewModel.expansionState)
        .animation(.spring(response: 0.28, dampingFraction: 0.85), value: viewModel.primaryActivity.kind)
        .contextMenu {
            Button("Start 25m Focus") {
                timerService.start(
                    mode: .focus,
                    duration: 25 * 60,
                    focusShortcutName: settings.focusShortcutName
                )
            }
            Button("Start 5m Break") {
                timerService.start(mode: .shortBreak, duration: 5 * 60)
            }
            if timerService.isRunning {
                Button("Pause Timer") { timerService.pause() }
            }
            Divider()
            Button("Settings… (⌘⇧,)") {
                onOpenSettings()
            }
            Divider()
            Button("Quit DynamicNotch") {
                onQuit()
            }
        }
    }

    private var hairlineColor: Color {
        switch viewModel.primaryActivity.kind {
        case .agyUrgent: return .orange
        case .agyActive: return .cyan
        case .timer: return timerService.mode == .focus ? .indigo : .green
        default: return .white.opacity(0.85)
        }
    }

    @ViewBuilder
    private var wingContent: some View {
        HStack(spacing: 0) {
            HStack(spacing: 5) {
                Image(systemName: iconName(for: viewModel.primaryActivity.kind))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(hairlineColor)
                Text(shortWingTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .frame(width: 82, alignment: .leading)

            Spacer()
                .frame(width: viewModel.metrics.notchRect.width)

            Text(shortWingSubtitle)
                .font(.system(size: 11, weight: .regular, design: .monospaced))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)
                .frame(width: 82, alignment: .trailing)
        }
    }

    private var shortWingTitle: String {
        switch viewModel.primaryActivity.kind {
        case .agyActive: return "AGY"
        case .agyUrgent: return "AGY!"
        default: return viewModel.primaryActivity.title
        }
    }

    private var shortWingSubtitle: String {
        switch viewModel.primaryActivity.kind {
        case .agyActive: return "Working"
        case .agyUrgent: return "Input"
        default: return viewModel.primaryActivity.subtitle
        }
    }

    @ViewBuilder
    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: iconName(for: viewModel.primaryActivity.kind))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(hairlineColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.primaryActivity.title.isEmpty ? "DynamicNotch" : viewModel.primaryActivity.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if !viewModel.primaryActivity.subtitle.isEmpty {
                        Text(viewModel.primaryActivity.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                }

                Spacer()

                if viewModel.primaryActivity.kind == .agyActive || viewModel.primaryActivity.kind == .agyUrgent {
                    Button("Focus AGY") {
                        agyService.focusAntigravity()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    .controlSize(.small)
                }
            }

            Divider().overlay(Color.white.opacity(0.15))

            HStack(spacing: 12) {
                // Timer controls
                HStack(spacing: 6) {
                    Button(timerService.isRunning ? "Pause" : "Focus 25m") {
                        if timerService.isRunning {
                            timerService.pause()
                        } else {
                            timerService.start(
                                mode: .focus,
                                duration: 25 * 60,
                                focusShortcutName: settings.focusShortcutName
                            )
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Text(timerService.formattedRemaining)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                }

                Spacer()

                // Media controls
                HStack(spacing: 8) {
                    Button { nowPlayingService.previousTrack() } label: {
                        Image(systemName: "backward.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.8))

                    Button { nowPlayingService.togglePlayPause() } label: {
                        Image(systemName: nowPlayingService.info.isPlaying ? "pause.fill" : "play.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)

                    Button { nowPlayingService.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.8))
                }
            }
        }
    }

    private func iconName(for kind: ActivityKind) -> String {
        switch kind {
        case .idle: return "sparkles"
        case .agyActive: return "bolt.fill"
        case .agyUrgent: return "exclamationmark.bubble.fill"
        case .nowPlaying: return "music.note"
        case .timer: return "timer"
        case .hud: return "speaker.wave.2.fill"
        }
    }
}

public struct NotchShape: Shape {
    public var topCornerRadius: CGFloat
    public var bottomCornerRadius: CGFloat

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    public init(topCornerRadius: CGFloat = 10, bottomCornerRadius: CGFloat = 16) {
        self.topCornerRadius = topCornerRadius
        self.bottomCornerRadius = bottomCornerRadius
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let topR = min(topCornerRadius, rect.width / 4, rect.height / 2)
        let botR = min(bottomCornerRadius, rect.width / 4, rect.height / 2)

        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR, y: rect.minY + topR),
            control: CGPoint(x: rect.minX + topR, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX + topR, y: rect.maxY - botR))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR + botR, y: rect.maxY),
            control: CGPoint(x: rect.minX + topR, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topR - botR, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topR, y: rect.maxY - botR),
            control: CGPoint(x: rect.maxX - topR, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topR, y: rect.minY + topR))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - topR, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}
