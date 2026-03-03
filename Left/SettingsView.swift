import SwiftUI

struct SettingsView: View {
    @Bindable var model: UsageModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Menu Bar") {
                Picker("Display Mode", selection: $model.menuBarDisplayMode) {
                    ForEach(MenuBarDisplayMode.allCases, id: \.self) { mode in
                        VStack(alignment: .leading) {
                            Text(mode.label)
                            Text(mode.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)
            }

            Section("Menu Panel") {
                Picker("Style", selection: $model.menuPanelStyle) {
                    ForEach(MenuPanelStyle.allCases, id: \.self) { style in
                        VStack(alignment: .leading) {
                            Text(style.label)
                            Text(style.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .tag(style)
                    }
                }
                .pickerStyle(.radioGroup)

                Toggle("Show 7-Day Window section", isOn: $model.showWeeklyInMenu)
                Toggle("Show relative timestamps", isOn: $model.useRelativeTimestamp)
            }

            Section("Account") {
                Button("Log Out") {
                    model.logout()
                    dismiss()
                }
            }

            Section {
                Button("Quit Left") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            NSApp.setActivationPolicy(.regular)
            NSApp.applicationIconImage = NSImage(named: "DockIcon")
            NSApp.activate(ignoringOtherApps: true)
        }
        .onDisappear {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
