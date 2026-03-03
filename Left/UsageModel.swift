import Foundation
import SwiftUI

// MARK: - API Response Types

struct UsageResponse: Decodable {
    let fiveHour: WindowUsage?
    let sevenDay: WindowUsage?
    let extraUsage: ExtraCredits?
}

struct WindowUsage: Decodable {
    let utilization: Double
    let resetsAt: String?
}

struct ExtraCredits: Decodable {
    let isEnabled: Bool
    let usedCredits: Double?
    let monthlyLimit: Double?
    let utilization: Double?
}

// MARK: - Display Data

struct UsageData {
    var fiveHour: WindowData?
    var sevenDay: WindowData?
    var extraCredits: ExtraCreditsData?
}

struct WindowData {
    let utilization: Double
    let resetsAt: String?

    // "resets in 4h 32m" — used in list view
    var resetsSuffix: String {
        guard let resetsAt else { return "Starts when a message is sent" }
        let remaining = Self.formatTimeRemaining(resetsAt)
        return remaining == "unknown" ? "Starts when a message is sent" : "resets in \(remaining)"
    }

    // "resets Mon Mar 10 12:00 PM" — used in list view
    var resetsDateSuffix: String {
        guard let resetsAt else { return "" }
        return "resets \(Self.formatDateShort(resetsAt))"
    }

    // "4h 32m" — compact ring interior for 5-hour window
    var shortResetTime: String {
        guard let resetsAt else { return "inactive" }
        let remaining = Self.formatTimeRemaining(resetsAt)
        return remaining == "unknown" ? "inactive" : remaining
    }

    // "Tue" — compact ring interior for 7-day window
    var shortResetDay: String {
        guard let resetsAt, let date = Self.parseISO(resetsAt) else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }

    // Full datetime for tooltips — "Monday, Mar 10 at 3:45 PM"
    var fullResetAt: String {
        guard let resetsAt, let date = Self.parseISO(resetsAt) else { return "inactive" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d 'at' h:mm a"
        return formatter.string(from: date)
    }

    private static func formatTimeRemaining(_ iso: String) -> String {
        guard let date = parseISO(iso) else { return "unknown" }
        let seconds = max(0, Int(date.timeIntervalSinceNow))
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        return "\(h)h \(String(format: "%02d", m))m"
    }

    private static func formatDateShort(_ iso: String) -> String {
        guard let date = parseISO(iso) else { return "unknown" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE MMM dd HH:mm a"
        return formatter.string(from: date)
    }

    static func parseISO(_ iso: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    }
}

struct ExtraCreditsData {
    let isEnabled: Bool
    let usedCredits: Double
    let monthlyLimit: Double
    let utilization: Double
}

// MARK: - Menu Panel Style

enum MenuPanelStyle: Int, CaseIterable {
    case compact = 0
    case list = 1

    var label: String {
        switch self {
        case .compact: "Compact"
        case .list: "List"
        }
    }

    var description: String {
        switch self {
        case .compact: "Circular progress rings with a minimal layout."
        case .list: "Traditional list with progress bars."
        }
    }
}

// MARK: - Menu Bar Display Mode

enum MenuBarDisplayMode: Int, CaseIterable {
    case fiveHourOnly = 0
    case both = 1
    case auto = 2

    var label: String {
        switch self {
        case .fiveHourOnly: "5-Hour Only"
        case .both: "5-Hour + 7-Day"
        case .auto: "Auto"
        }
    }

    var description: String {
        switch self {
        case .fiveHourOnly: "Always show only the 5-hour window percentage."
        case .both: "Always show both 5-hour and 7-day percentages."
        case .auto: "Show 7-day percentage only when it reaches 80%."
        }
    }
}

// MARK: - Auth & Refresh State

enum AuthState {
    case unknown
    case authenticated
    case needsLogin
}

enum RefreshState {
    case idle
    case refreshing
    case error(String)
}

// MARK: - Usage Model

@Observable
final class UsageModel {
    var authState: AuthState = .unknown
    var refreshState: RefreshState = .idle
    var usage: UsageData?
    var lastUpdated: Date?
    var menuPanelStyle: MenuPanelStyle {
        didSet { UserDefaults.standard.set(menuPanelStyle.rawValue, forKey: "menuPanelStyle") }
    }
    var menuBarDisplayMode: MenuBarDisplayMode {
        didSet { UserDefaults.standard.set(menuBarDisplayMode.rawValue, forKey: "menuBarDisplayMode") }
    }
    var showWeeklyInMenu: Bool {
        didSet { UserDefaults.standard.set(showWeeklyInMenu, forKey: "showWeeklyInMenu") }
    }
    var useRelativeTimestamp: Bool {
        didSet { UserDefaults.standard.set(useRelativeTimestamp, forKey: "useRelativeTimestamp") }
    }

    var menuBarStatus: MenuBarStatus {
        if case .unknown = authState { return .loading }
        if case .refreshing = refreshState, usage == nil { return .loading }
        if case .error = refreshState { return .error }
        return .normal
    }

    var menuBarText: String? {
        guard let usage else { return nil }
        let fh = usage.fiveHour.map { "\(Int($0.utilization))%" }
        switch menuBarDisplayMode {
        case .fiveHourOnly:
            return fh
        case .both:
            let sd = usage.sevenDay.map { "\(Int($0.utilization))%" }
            if let fh, let sd { return "\(fh) · \(sd)" }
            return fh
        case .auto:
            let sd = usage.sevenDay
            if let sd, sd.utilization >= 80 {
                let sdText = "\(Int(sd.utilization))%"
                if let fh { return "\(fh) · \(sdText)" }
                return sdText
            }
            return fh
        }
    }

    let apiClient = APIClient()
    private var orgID: String?
    private var refreshTimer: Timer?

    init() {
        let defaults = UserDefaults.standard

        // Initialize all stored properties first
        showWeeklyInMenu = defaults.object(forKey: "showWeeklyInMenu") as? Bool ?? true
        useRelativeTimestamp = defaults.object(forKey: "useRelativeTimestamp") as? Bool ?? true

        if let raw = defaults.object(forKey: "menuPanelStyle") as? Int,
           let style = MenuPanelStyle(rawValue: raw) {
            menuPanelStyle = style
        } else {
            menuPanelStyle = .compact
        }

        // Migrate old boolean key to new display mode
        if let oldValue = defaults.object(forKey: "showPercentageInMenuBar") as? Bool {
            menuBarDisplayMode = oldValue ? .both : .fiveHourOnly
            defaults.set(menuBarDisplayMode.rawValue, forKey: "menuBarDisplayMode")
            defaults.removeObject(forKey: "showPercentageInMenuBar")
        } else if let raw = defaults.object(forKey: "menuBarDisplayMode") as? Int,
                  let mode = MenuBarDisplayMode(rawValue: raw) {
            menuBarDisplayMode = mode
        } else {
            menuBarDisplayMode = .both
        }

        Task { await restoreSession() }
    }

    // MARK: - Session Restoration

    func restoreSession() async {
        if let cookie = KeychainHelper.loadCookie() {
            await apiClient.injectCookie(cookie)
            await apiClient.loadClaudeAI()
            do {
                try await fetchData()
                authState = .authenticated
                startTimer()
            } catch {
                authState = .needsLogin
            }
        } else {
            authState = .needsLogin
        }
    }

    // MARK: - Login Completion

    func handleLoginCompletion() async {
        if let cookie = await apiClient.extractSessionCookie() {
            try? KeychainHelper.saveCookie(cookie)
        }
        do {
            try await fetchData()
            authState = .authenticated
            startTimer()
        } catch {
            refreshState = .error(error.localizedDescription)
        }
    }

    // MARK: - Refresh

    func refresh() async {
        guard case .authenticated = authState else { return }
        refreshState = .refreshing
        do {
            try await fetchData()
        } catch {
            let message = error.localizedDescription
            if message.contains("401") {
                authState = .needsLogin
                orgID = nil
            } else {
                refreshState = .error(message)
            }
        }
    }

    func logout() {
        stopTimer()
        KeychainHelper.deleteCookie()
        Task { await apiClient.clearSession() }
        orgID = nil
        usage = nil
        lastUpdated = nil
        authState = .needsLogin
    }

    // MARK: - Private

    private func fetchData() async throws {
        refreshState = .refreshing
        if orgID == nil {
            orgID = try await apiClient.fetchOrganizations()
        }
        let response = try await apiClient.fetchUsage(orgID: orgID!)

        usage = UsageData(
            fiveHour: response.fiveHour.map {
                WindowData(utilization: $0.utilization, resetsAt: $0.resetsAt)
            },
            sevenDay: response.sevenDay.map {
                WindowData(utilization: $0.utilization, resetsAt: $0.resetsAt)
            },
            extraCredits: response.extraUsage.flatMap { extra in
                guard extra.isEnabled else { return nil }
                return ExtraCreditsData(
                    isEnabled: extra.isEnabled,
                    usedCredits: (extra.usedCredits ?? 0) / 100,
                    monthlyLimit: (extra.monthlyLimit ?? 0) / 100,
                    utilization: extra.utilization ?? 0
                )
            }
        )
        lastUpdated = Date()
        refreshState = .idle
    }

    private func startTimer() {
        stopTimer()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { await self.refresh() }
        }
    }

    private func stopTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }
}
