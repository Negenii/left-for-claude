import SwiftUI

@main
struct LeftApp: App {
    @State private var model = UsageModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: model)
        } label: {
            MenuBarLabel(menuBarText: model.menuBarText, status: model.menuBarStatus)
        }
        .menuBarExtraStyle(.window)

        Window("Sign in to Claude.ai", id: "login") {
            LoginView(model: model)
        }
        .windowResizability(.contentSize)

        Window("Left Settings", id: "settings") {
            SettingsView(model: model)
        }
        .windowResizability(.contentSize)
    }
}
