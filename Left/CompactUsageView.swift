import SwiftUI

struct CompactUsageView: View {
    @Bindable var model: UsageModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            // Gear pinned to top-right corner
            HStack {
                Spacer()
                Button {
                    NSApp.keyWindow?.orderOut(nil)
                    openWindow(id: "settings")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 2)

            // Rings
            if let usage = model.usage {
                ringsSection(usage)
            } else if case .refreshing = model.refreshState {
                ProgressView("Fetching usage…")
                    .padding(.vertical, 16)
            } else if case .error(let msg) = model.refreshState {
                Text(msg)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .padding(.vertical, 16)
            }

            // Footer — no divider
            footer
        }
        .padding(.bottom, 6)
    }

    // MARK: - Rings

    @ViewBuilder
    private func ringsSection(_ usage: UsageData) -> some View {
        let showWeekly = model.showWeeklyInMenu && usage.sevenDay != nil
        let showExtra = usage.extraCredits != nil

        HStack(spacing: showExtra ? 12 : 20) {
            if let fh = usage.fiveHour {
                ringColumn(
                    utilization: fh.utilization,
                    title: "5-Hour",
                    innerSubtitle: fh.shortResetTime,
                    tooltip: "\(Int(fh.utilization))% of session limit used, limit resets at \(fh.fullResetAt)"
                )
            }

            if showWeekly, let sd = usage.sevenDay {
                ringColumn(
                    utilization: sd.utilization,
                    title: "7-Day",
                    innerSubtitle: sd.shortResetDay,
                    tooltip: "\(Int(sd.utilization))% of weekly limit used, limit resets at \(sd.fullResetAt)"
                )
            }

            if let credits = usage.extraCredits {
                ringColumn(
                    utilization: credits.utilization,
                    title: "Extra",
                    innerSubtitle: "$\(Self.formatCredits(credits.usedCredits))/$\(Self.formatCredits(credits.monthlyLimit))",
                    tooltip: "$\(String(format: "%.2f", credits.usedCredits)) of $\(String(format: "%.0f", credits.monthlyLimit)) extra credits used (\(String(format: "%.1f", credits.utilization))%)",
                    colorOverride: credits.usedCredits > 0 ? .blue : nil
                )
                .transition(.opacity.combined(with: .scale))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showExtra)
        .padding(.vertical, 6)
    }

    private func ringColumn(utilization: Double, title: String, innerSubtitle: String, tooltip: String, colorOverride: Color? = nil) -> some View {
        let color = colorOverride ?? ringColor(utilization)
        return VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.1), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: min(utilization / 100, 1.0))
                    .stroke(color, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text("\(Int(utilization))%")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(color)
                    Text(innerSubtitle)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(width: 68, height: 68)

            Text(title)
                .font(.system(size: 11, weight: .medium))
        }
        .help(tooltip)
    }

    private func ringColor(_ utilization: Double) -> Color {
        if utilization >= 80 { return .red }
        if utilization >= 60 { return .orange }
        return .green
    }

    /// Format credit amounts compactly: "0.50", "100", "1.2k"
    private static func formatCredits(_ value: Double) -> String {
        if value >= 1000 {
            return String(format: "%.0fk", value / 1000)
        }
        if value == value.rounded(.down) {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 4) {
            Button {
                Task { await model.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .disabled({ if case .refreshing = model.refreshState { return true }; return false }())

            if let lastUpdated = model.lastUpdated {
                Text(model.useRelativeTimestamp
                     ? Self.relativeTime(lastUpdated)
                     : Self.absoluteTime(lastUpdated))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.top, 4)
    }

    // MARK: - Time Formatting

    private static func relativeTime(_ date: Date) -> String {
        let minutes = Int(-date.timeIntervalSinceNow / 60)
        if minutes < 1 { return "<1 minute ago" }
        if minutes == 1 { return "1 minute ago" }
        return "\(minutes) minutes ago"
    }

    private static func absoluteTime(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().second())
    }
}
