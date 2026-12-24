import Foundation
import Observation

@MainActor
@Observable
public final class SettingsStore {
    public var hoverDwellMs: Double {
        didSet { UserDefaults.standard.set(hoverDwellMs, forKey: "dn.hoverDwellMs") }
    }
    public var velocityThreshold: Double {
        didSet { UserDefaults.standard.set(velocityThreshold, forKey: "dn.velocityThreshold") }
    }
    public var fullScreenAutoHide: Bool {
        didSet { UserDefaults.standard.set(fullScreenAutoHide, forKey: "dn.fullScreenAutoHide") }
    }
    public var quietModeDuringFocus: Bool {
        didSet { UserDefaults.standard.set(quietModeDuringFocus, forKey: "dn.quietModeDuringFocus") }
    }
    public var focusShortcutName: String {
        didSet { UserDefaults.standard.set(focusShortcutName, forKey: "dn.focusShortcutName") }
    }
    public var showPeripheralHairline: Bool {
        didSet { UserDefaults.standard.set(showPeripheralHairline, forKey: "dn.showPeripheralHairline") }
    }
    public var installStatus: String = ""

    public init() {
        let defaults = UserDefaults.standard
        self.hoverDwellMs = defaults.object(forKey: "dn.hoverDwellMs") as? Double ?? 160
        self.velocityThreshold = defaults.object(forKey: "dn.velocityThreshold") as? Double ?? 950
        self.fullScreenAutoHide = defaults.object(forKey: "dn.fullScreenAutoHide") as? Bool ?? true
        self.quietModeDuringFocus = defaults.object(forKey: "dn.quietModeDuringFocus") as? Bool ?? true
        self.focusShortcutName = defaults.string(forKey: "dn.focusShortcutName") ?? ""
        self.showPeripheralHairline = defaults.object(forKey: "dn.showPeripheralHairline") as? Bool ?? true
    }
}
