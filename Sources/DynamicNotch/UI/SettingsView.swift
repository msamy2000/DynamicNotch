import SwiftUI

public struct SettingsView: View {
    @Bindable public var settings: SettingsStore

    public init(settings: SettingsStore) {
        self.settings = settings
    }

    public var body: some View {
        Form {
            Section("Hover-Intent & Velocity Gating") {
                HStack {
                    Text("Dwell Delay")
                    Slider(value: $settings.hoverDwellMs, in: 50...400, step: 10)
                    Text("\(Int(settings.hoverDwellMs)) ms")
                        .monospacedDigit()
                        .frame(width: 60, alignment: .trailing)
                }

                HStack {
                    Text("Velocity Threshold")
                    Slider(value: $settings.velocityThreshold, in: 300...2000, step: 50)
                    Text("\(Int(settings.velocityThreshold)) pt/s")
                        .monospacedDigit()
                        .frame(width: 75, alignment: .trailing)
                }
            }

            Section("Display & Focus") {
                Toggle("Auto-Hide in Full-Screen", isOn: $settings.fullScreenAutoHide)
                Toggle("Quiet Mode during Focus Timer", isOn: $settings.quietModeDuringFocus)
                Toggle("1.5pt Peripheral Progress Hairline", isOn: $settings.showPeripheralHairline)
                TextField("macOS Shortcut for Focus Toggle (optional)", text: $settings.focusShortcutName)
            }

            Section("Antigravity (AGY) Plugin") {
                HStack {
                    Button("Install AGY Plugin to ~/.gemini/config/plugins/dynamic-notch/") {
                        do {
                            let dest = try AntigravityService.installPlugin()
                            settings.installStatus = "Installed to \(dest.path)"
                        } catch {
                            settings.installStatus = "Install failed: \(error.localizedDescription)"
                        }
                    }
                    if !settings.installStatus.isEmpty {
                        Text(settings.installStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 340)
    }
}
