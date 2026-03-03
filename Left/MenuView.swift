import SwiftUI

struct MenuView: View {
    @Bindable var model: UsageModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch model.authState {
            case .unknown:
                ProgressView("Loading…")
                    .padding()
            case .needsLogin:
                needsLoginView
            case .authenticated:
                authenticatedView
            }
        }
        .frame(width: model.menuPanelStyle == .list ? 320 : nil)
    }

    // MARK: - Authenticated View

    @ViewBuilder
    private var authenticatedView: some View {
        switch model.menuPanelStyle {
        case .compact:
            CompactUsageView(model: model)
        case .list:
            listView
        }
    }

    @ViewBuilder
    private var listView: some View {
        if let usage = model.usage {
            usageContent(usage)
        } else if case .refreshing = model.refreshState {
            ProgressView("Fetching usage…")
                .padding()
        } else if case .error(let msg) = model.refreshState {
            errorView(msg)
        }

        Divider().padding(.vertical, 4)
        controlsSection
    }

    @ViewBuilder
    private func usageContent(_ usage: UsageData) -> some View {
        if let fh = usage.fiveHour {
            SectionHeader(title: "5-Hour Window")
            UsageRow(utilization: fh.utilization, suffix: fh.resetsSuffix)
        }

        if model.showWeeklyInMenu, let sd = usage.sevenDay {
            Divider().padding(.vertical, 4)
            SectionHeader(title: "7-Day Window")
            UsageRow(utilization: sd.utilization, suffix: sd.resetsDateSuffix)
        }

        if let credits = usage.extraCredits {
            Divider().padding(.vertical, 4)
            SectionHeader(title: "Extra Credits")
            Text("$\(credits.usedCredits, specifier: "%.2f") used of $\(credits.monthlyLimit, specifier: "%.0f")  (\(credits.utilization, specifier: "%.2f")%)")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
        }

        if case .error(let msg) = model.refreshState {
            errorView(msg)
        }
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 2) {
            MenuRow {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label("Refresh Now", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.plain)
                .disabled({ if case .refreshing = model.refreshState { return true }; return false }())
            }

            if let lastUpdated = model.lastUpdated {
                Text("Updated \(model.useRelativeTimestamp ? Self.relativeTime(lastUpdated) : Self.absoluteTime(lastUpdated))")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
            }

            Divider().padding(.vertical, 4)

            MenuRow {
                Button {
                    NSApp.keyWindow?.orderOut(nil)
                    openWindow(id: "settings")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Text("Settings…")
                }
                .buttonStyle(.plain)
            }

            Divider().padding(.vertical, 4)

            MenuRow {
                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Text("Quit Left")
                }
                .buttonStyle(.plain)
            }

            Spacer().frame(height: 4)
        }
    }

    // MARK: - Needs Login

    private var needsLoginView: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.questionmark")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text("Sign in to Claude.ai")
                .font(.headline)
            Text("Log in to see your usage data.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Sign In") {
                openWindow(id: "login")
            }
            .buttonStyle(.borderedProminent)

            Divider().padding(.vertical, 4)
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("Quit Left")
            }
            .buttonStyle(.plain)
        }
        .padding()
    }

    private static func relativeTime(_ date: Date) -> String {
        let minutes = Int(-date.timeIntervalSinceNow / 60)
        if minutes < 1 { return "<1 minute ago" }
        if minutes == 1 { return "1 minute ago" }
        return "\(minutes) minutes ago"
    }

    private static func absoluteTime(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().second())
    }

    private func errorView(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 11))
            .foregroundStyle(.red)
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
    }
}

// MARK: - Menu Row (hover highlight)

private struct MenuRow<Content: View>: View {
    @State private var isHovered = false
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(isHovered ? Color.primary.opacity(0.08) : Color.clear)
                    .padding(.horizontal, 6)
            )
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

// MARK: - Section Header

private struct SectionHeader: View {
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "diamond.fill")
                .font(.system(size: 8))
                .foregroundStyle(.teal)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }
}

// MARK: - Usage Row

private struct UsageRow: View {
    let utilization: Double
    let suffix: String

    private var barColor: Color {
        if utilization >= 80 { return .red }
        if utilization >= 60 { return .orange }
        return .green
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("\(Int(utilization))%")
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(barColor)
                    .frame(width: 40, alignment: .trailing)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.primary.opacity(0.1))
                            .frame(height: 10)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(barColor)
                            .frame(width: max(0, geo.size.width * utilization / 100), height: 10)
                    }
                }
                .frame(height: 10)
            }
            Text(suffix)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.leading, 48)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 2)
    }
}
