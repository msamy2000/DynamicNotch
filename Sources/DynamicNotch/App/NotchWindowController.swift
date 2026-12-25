import AppKit
import SwiftUI

private final class NotchPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class NotchHostingView<Content: View>: NSHostingView<Content> {
    var activeHitRectProvider: () -> CGRect = { .zero }
    var contextMenuProvider: () -> NSMenu = { NSMenu() }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard activeHitRectProvider().contains(point) else {
            return nil
        }
        return super.hitTest(point)
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = contextMenuProvider()
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}

@MainActor
public final class NotchWindowController {
    private var panel: NotchPanel?
    private var hostingView: NotchHostingView<NotchRootView>?
    private var settingsWindow: NSWindow?
    private var mouseMonitor: Any?
    private var scrollMonitor: Any?
    private var keyMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var hoverTimer: Timer?
    private let globalHotkey = GlobalHotkey()

    private let panelWidth: CGFloat = 520
    private let panelHeight: CGFloat = 200

    public let settings = SettingsStore()
    public let timerService = TimerService()
    public let nowPlayingService = NowPlayingService()
    public let agyService = AntigravityService()
    public let fullscreenMonitor = FullscreenMonitor()
    public let priorityEngine = ActivityPriorityEngine()
    public let hoverIntent = HoverIntentEngine()
    public let viewModel = NotchViewModel()

    public init() {}

    public func start() {
        let screen = NotchGeometry.builtInScreen()
        let metrics = NotchGeometry.metrics(for: screen)
        viewModel.metrics = metrics

        let panelFrame = CGRect(
            x: metrics.notchRect.midX - (panelWidth / 2),
            y: metrics.screenFrame.maxY - panelHeight,
            width: panelWidth,
            height: panelHeight
        )

        let panel = NotchPanel(
            contentRect: panelFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.ignoresMouseEvents = false

        let rootView = NotchRootView(
            viewModel: viewModel,
            settings: settings,
            timerService: timerService,
            nowPlayingService: nowPlayingService,
            agyService: agyService,
            onOpenSettings: { [weak self] in self?.openSettings() },
            onQuit: { NSApplication.shared.terminate(nil) }
        )

        let hosting = NotchHostingView(rootView: rootView)
        hosting.frame = NSRect(origin: .zero, size: panelFrame.size)
        hosting.activeHitRectProvider = { [weak self] in
            self?.localActiveHitRect() ?? .zero
        }
        hosting.contextMenuProvider = { [weak self] in
            self?.buildContextMenu() ?? NSMenu()
        }
        panel.contentView = hosting
        panel.setFrame(panelFrame, display: true)
        panel.orderFrontRegardless()
        self.panel = panel
        self.hostingView = hosting

        wireServices()
        installEventMonitors()
        installScreenObservers()
        globalHotkey.registerSettingsHotkey { [weak self] in
            self?.openSettings()
        }
    }

    private func wireServices() {
        timerService.onTick = { [weak self] svc in
            guard let self else { return }
            self.priorityEngine.quietModeEnabled = self.settings.quietModeDuringFocus && svc.isFocusActive
            if svc.isRunning {
                let item = ActivityItem(
                    kind: .timer,
                    title: svc.mode.rawValue,
                    subtitle: svc.formattedRemaining,
                    progress: svc.progress,
                    updatedAt: Date().timeIntervalSince1970
                )
                self.viewModel.primaryActivity = self.priorityEngine.upsert(item)
            } else {
                self.viewModel.primaryActivity = self.priorityEngine.remove(.timer, now: Date().timeIntervalSince1970)
            }
        }

        nowPlayingService.onChange = { [weak self] info in
            guard let self else { return }
            if info.isPlaying && !info.title.isEmpty {
                let item = ActivityItem(
                    kind: .nowPlaying,
                    title: info.title,
                    subtitle: info.artist,
                    updatedAt: Date().timeIntervalSince1970
                )
                self.viewModel.primaryActivity = self.priorityEngine.upsert(item)
            } else {
                self.viewModel.primaryActivity = self.priorityEngine.remove(.nowPlaying, now: Date().timeIntervalSince1970)
            }
        }
        nowPlayingService.startObserving()

        agyService.onStateChange = { [weak self] state in
            guard let self else { return }
            let now = Date().timeIntervalSince1970
            switch state.status {
            case .idle, .completed:
                self.viewModel.primaryActivity = self.priorityEngine.remove(.agyActive, now: now)
                self.viewModel.primaryActivity = self.priorityEngine.remove(.agyUrgent, now: now)
            case .running:
                self.priorityEngine.remove(.agyUrgent, now: now)
                let item = ActivityItem(
                    kind: .agyActive,
                    title: state.tool ?? "AGY",
                    subtitle: state.message ?? "Running",
                    progress: state.progress,
                    updatedAt: now
                )
                self.viewModel.primaryActivity = self.priorityEngine.upsert(item, now: now)
            case .waitingInput, .error:
                let item = ActivityItem(
                    kind: .agyUrgent,
                    title: state.status == .error ? "AGY Error" : "AGY Question",
                    subtitle: state.message ?? "Needs attention",
                    progress: state.progress,
                    updatedAt: now
                )
                self.viewModel.primaryActivity = self.priorityEngine.upsert(item, now: now)
            }
        }
        agyService.startWatching()

        fullscreenMonitor.onChange = { [weak self] isFull in
            guard let self else { return }
            self.viewModel.isHiddenForFullscreen = self.settings.fullScreenAutoHide && isFull
        }
        fullscreenMonitor.startMonitoring()
    }

    private func installEventMonitors() {
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleMouseMoved()
            }
        }

        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            guard let self else { return event }
            if abs(event.scrollingDeltaY) > 6 {
                let dir: SwipeDirection = event.scrollingDeltaY < 0 ? .down : .up
                self.viewModel.expansionState = self.hoverIntent.handleSwipe(dir)
            }
            return event
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == [.command, .shift], event.charactersIgnoringModifiers == "," {
                self?.openSettings()
                return nil
            }
            return event
        }
    }

    private func localActiveHitRect() -> CGRect {
        guard !viewModel.isHiddenForFullscreen else { return .zero }
        let size: CGSize
        switch viewModel.expansionState {
        case .collapsed, .hovering:
            size = viewModel.primaryActivity.kind == .idle
                ? viewModel.metrics.collapsedSize
                : viewModel.metrics.wingSize(wingWidth: 96)
        case .expanded:
            size = viewModel.metrics.expandedSize(width: 440, height: 164)
        }
        return CGRect(
            x: (panelWidth - size.width) / 2,
            y: panelHeight - size.height,
            width: size.width,
            height: size.height
        )
    }

    private func buildContextMenu() -> NSMenu {
        let menu = NSMenu()
        let focusItem = NSMenuItem(title: "Start 25m Focus", action: #selector(ContextMenuActions.startFocus), keyEquivalent: "")
        focusItem.target = contextActions
        menu.addItem(focusItem)

        let breakItem = NSMenuItem(title: "Start 5m Break", action: #selector(ContextMenuActions.startBreak), keyEquivalent: "")
        breakItem.target = contextActions
        menu.addItem(breakItem)

        if timerService.isRunning {
            let pauseItem = NSMenuItem(title: "Pause Timer", action: #selector(ContextMenuActions.pauseTimer), keyEquivalent: "")
            pauseItem.target = contextActions
            menu.addItem(pauseItem)
        }

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings… (⌘⇧,)", action: #selector(ContextMenuActions.openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = [.command, .shift]
        settingsItem.target = contextActions
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit DynamicNotch", action: #selector(ContextMenuActions.quitApp), keyEquivalent: "q")
        quitItem.target = contextActions
        menu.addItem(quitItem)
        return menu
    }

    private lazy var contextActions = ContextMenuActions(controller: self)

    private func installScreenObservers() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.repositionPanel()
            }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.repositionPanel()
            }
        }
    }

    private func repositionPanel() {
        let screen = NotchGeometry.builtInScreen()
        let metrics = NotchGeometry.metrics(for: screen)
        viewModel.metrics = metrics
        let panelFrame = CGRect(
            x: metrics.notchRect.midX - (panelWidth / 2),
            y: metrics.screenFrame.maxY - panelHeight,
            width: panelWidth,
            height: panelHeight
        )
        panel?.setFrame(panelFrame, display: true)
    }

    private func handleMouseMoved() {
        hoverIntent.config.dwellDuration = settings.hoverDwellMs / 1000.0
        hoverIntent.config.velocityThreshold = settings.velocityThreshold

        let point = NSEvent.mouseLocation
        let base = viewModel.metrics.notchRect
        let hitRect: CGRect
        if viewModel.expansionState == .expanded {
            let expanded = viewModel.metrics.expandedSize(width: 440, height: 164)
            hitRect = CGRect(
                x: base.midX - (expanded.width / 2) - 18,
                y: viewModel.metrics.screenFrame.maxY - expanded.height - 18,
                width: expanded.width + 36,
                height: expanded.height + 18
            )
        } else {
            let width = viewModel.primaryActivity.kind == .idle
                ? base.width
                : viewModel.metrics.wingSize(wingWidth: 96).width
            hitRect = CGRect(
                x: base.midX - (width / 2) - 14,
                y: viewModel.metrics.screenFrame.maxY - base.height - 8,
                width: width + 28,
                height: base.height + 8
            )
        }

        let isInside = hitRect.contains(point)
        let newState = hoverIntent.processPointer(
            point: point,
            isInsideTarget: isInside,
            timestamp: Date().timeIntervalSince1970
        )
        if newState != viewModel.expansionState {
            viewModel.expansionState = newState
        }

        panel?.ignoresMouseEvents = viewModel.isHiddenForFullscreen || (!isInside && newState != .expanded)

        hoverTimer?.invalidate()
        hoverTimer = nil
        if newState == .hovering {
            let delay = hoverIntent.config.dwellDuration + 0.02
            hoverTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleMouseMoved()
                }
            }
        } else if newState == .expanded && !isInside {
            let delay = hoverIntent.config.collapseDelay + 0.02
            hoverTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleMouseMoved()
                }
            }
        }
    }

    public func openSettings() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 340),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "DynamicNotch Settings"
        window.center()
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsView(settings: settings))
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
        self.settingsWindow = window
    }
}

@MainActor
private final class ContextMenuActions: NSObject {
    weak var controller: NotchWindowController?

    init(controller: NotchWindowController) {
        self.controller = controller
    }

    @objc func startFocus() {
        guard let controller else { return }
        controller.timerService.start(
            mode: .focus,
            duration: 25 * 60,
            focusShortcutName: controller.settings.focusShortcutName
        )
    }

    @objc func startBreak() {
        controller?.timerService.start(mode: .shortBreak, duration: 5 * 60)
    }

    @objc func pauseTimer() {
        controller?.timerService.pause()
    }

    @objc func openSettings() {
        controller?.openSettings()
    }

    @objc func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
