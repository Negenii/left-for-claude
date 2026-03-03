import Foundation
import WebKit

@Observable
final class APIClient: NSObject {
    private(set) var isPageLoaded = false

    let webView: WKWebView
    private var hostWindow: NSWindow?
    private var pageLoadContinuation: CheckedContinuation<Void, Never>?
    private let cookieNames = ["sessionKey", "__Secure-next-auth.session-token"]

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        setupOffScreenWindow()
    }

    // MARK: - Off-screen hosting (WebKit needs a window for networking)

    private func setupOffScreenWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 1, height: 1),
            styleMask: [],
            backing: .buffered,
            defer: true
        )
        window.contentView = webView
        window.orderOut(nil)
        hostWindow = window
    }

    // MARK: - Page lifecycle

    func loadClaudeAI() async {
        guard !isPageLoaded else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            pageLoadContinuation = continuation
            webView.load(URLRequest(url: URL(string: "https://claude.ai")!))
        }
    }

    func injectCookie(_ cookie: HTTPCookie) async {
        await webView.configuration.websiteDataStore.httpCookieStore.setCookie(cookie)
    }

    func extractSessionCookie() async -> HTTPCookie? {
        let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
        return cookies.first { cookie in
            (cookie.domain == "claude.ai" || cookie.domain == ".claude.ai")
                && cookieNames.contains(cookie.name)
        }
    }

    // MARK: - API calls via JavaScript

    private static let uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/

    func fetchOrganizations() async throws -> String {
        let js = """
        const resp = await fetch('/api/organizations');
        if (!resp.ok) throw new Error('HTTP ' + resp.status);
        const data = await resp.json();
        return JSON.stringify(data);
        """
        let result = try await callJS(js)
        guard let jsonString = result as? String,
              let data = jsonString.data(using: .utf8),
              let orgs = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let first = orgs.first,
              let orgID = first["uuid"] as? String ?? first["id"] as? String,
              orgID.lowercased().wholeMatch(of: Self.uuidPattern) != nil
        else {
            throw APIError.invalidResponse("Failed to parse organizations")
        }
        return orgID
    }

    func fetchUsage(orgID: String) async throws -> UsageResponse {
        let js = """
        const resp = await fetch('/api/organizations/' + orgId + '/usage');
        if (!resp.ok) throw new Error('HTTP ' + resp.status);
        const data = await resp.json();
        return JSON.stringify(data);
        """
        let result = try await callJS(js, arguments: ["orgId": orgID])
        guard let jsonString = result as? String,
              let data = jsonString.data(using: .utf8)
        else {
            throw APIError.invalidResponse("Failed to get usage data")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(UsageResponse.self, from: data)
    }

    // MARK: - JavaScript execution

    private func callJS(_ script: String, arguments: [String: Any] = [:]) async throws -> Any? {
        try await webView.callAsyncJavaScript(
            script,
            arguments: arguments,
            in: nil,
            contentWorld: .page
        )
    }

    // MARK: - Login

    func clearSession() async {
        let store = webView.configuration.websiteDataStore
        await store.removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
            modifiedSince: .distantPast
        )
        isPageLoaded = false
    }

    func navigateToLogin() {
        webView.load(URLRequest(url: URL(string: "https://claude.ai/login")!))
    }

    /// Re-claim navigation delegate and mark page as loaded after login flow completes.
    func restoreAsDelegate() {
        webView.navigationDelegate = self
        isPageLoaded = true
    }
}

// MARK: - WKNavigationDelegate

extension APIClient: WKNavigationDelegate {
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated {
            let url = webView.url?.absoluteString ?? ""
            if !isPageLoaded && !url.contains("/login") {
                isPageLoaded = true
                pageLoadContinuation?.resume()
                pageLoadContinuation = nil
            }
        }
    }

    nonisolated func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        MainActor.assumeIsolated {
            pageLoadContinuation?.resume()
            pageLoadContinuation = nil
        }
    }
}

// MARK: - Errors

enum APIError: LocalizedError {
    case invalidResponse(String)
    case httpError(Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse(let msg): msg
        case .httpError(let code): "HTTP error \(code)"
        }
    }
}
