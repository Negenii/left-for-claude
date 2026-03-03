import SwiftUI
import WebKit

struct LoginView: View {
    @Bindable var model: UsageModel
    @Environment(\.dismiss) private var dismiss
    @State private var isWebViewLoading = true

    var body: some View {
        ZStack {
            LoginWebView(
                webView: model.apiClient.webView,
                onLoginDetected: {
                    Task {
                        model.apiClient.restoreAsDelegate()
                        await model.handleLoginCompletion()
                        dismiss()
                    }
                },
                onLoadingChanged: { loading in
                    isWebViewLoading = loading
                }
            )

            if isWebViewLoading {
                Color(.windowBackgroundColor)
                VStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.large)
                    Text("Loading Claude.ai…")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 480, height: 640)
        .onAppear {
            NSApp.setActivationPolicy(.regular)
            NSApp.applicationIconImage = NSImage(named: "DockIcon")
            NSApp.activate(ignoringOtherApps: true)
            model.apiClient.navigateToLogin()
        }
        .onDisappear {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

/// Wraps the shared WKWebView for the login flow.
/// Uses KVO on `webView.url` to detect when the user navigates away from /login
/// (Claude.ai is a React SPA — route changes are pushState, not full navigations,
/// so WKNavigationDelegate.didFinish won't fire for the login→dashboard transition).
struct LoginWebView: NSViewRepresentable {
    let webView: WKWebView
    let onLoginDetected: () -> Void
    let onLoadingChanged: (Bool) -> Void

    func makeNSView(context: Context) -> WKWebView {
        context.coordinator.onLoginDetected = onLoginDetected
        context.coordinator.onLoadingChanged = onLoadingChanged
        context.coordinator.startObserving(webView)
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.onLoginDetected = onLoginDetected
        context.coordinator.onLoadingChanged = onLoadingChanged
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        coordinator.stopObserving()
    }

    final class Coordinator: NSObject {
        var onLoginDetected: (() -> Void)?
        var onLoadingChanged: ((Bool) -> Void)?
        private var hasDetectedLogin = false
        private var urlObservation: NSKeyValueObservation?
        private var loadingObservation: NSKeyValueObservation?

        func startObserving(_ webView: WKWebView) {
            urlObservation = webView.observe(\.url, options: [.new]) { [weak self] webView, _ in
                guard let self, !self.hasDetectedLogin else { return }
                guard let url = webView.url?.absoluteString else { return }
                // User has navigated away from /login back to claude.ai → authenticated
                if url.contains("claude.ai") && !url.contains("/login") {
                    self.hasDetectedLogin = true
                    self.onLoginDetected?()
                }
            }

            loadingObservation = webView.observe(\.isLoading, options: [.new]) { [weak self] webView, _ in
                self?.onLoadingChanged?(webView.isLoading)
            }
        }

        func stopObserving() {
            urlObservation?.invalidate()
            urlObservation = nil
            loadingObservation?.invalidate()
            loadingObservation = nil
        }
    }
}
