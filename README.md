# Left for Claude

A native macOS menu bar app that shows your real-time [Claude.ai](https://claude.ai) usage — session limits, weekly limits, and extra credits — at a glance.

<table><tr>
  <td><img src="round_view.png" alt="Compact view with circular progress rings" width="320"></td>
  <td><img src="list_view.png" alt="List view with progress bars" width="280"></td>
</tr></table>

Left for Claude is a Swift/SwiftUI rewrite of [claude-bar](https://github.com/BOUSHABAMohammed/claude-bar), a Python menu bar tool by BOUSHABAMohammed. The original app used `rumps` for the menu bar UI, `rookiepy` for browser cookie extraction, and `curl-cffi` for TLS fingerprint spoofing. Left for Claude replaces all of that with a single hidden WKWebView that handles both authentication and API calls natively.

## What it shows

- **5-Hour Window** — current session utilization with time until reset
- **7-Day Window** — rolling weekly utilization and next reset date
- **Extra Credits** — dollar amount used out of monthly limit (shown only when enabled on your account)
- **Menu bar summary** — percentage text in the menu bar, configurable to show 5-hour only, both windows, or auto (7-day appears at 80%)

Data refreshes automatically every 5 minutes, or on demand.

## Views

### Compact (default)

Circular progress rings with color-coded utilization (green → orange → red). Reset countdowns shown inside each ring. Extra credits ring appears in blue when actively used. Hover any ring for a detailed tooltip.

### List

Traditional layout with horizontal progress bars, section headers, and detailed reset timestamps. Menu-style rows with hover highlighting.

Both views are switchable from Settings.

## Features

- **Native menu bar app** — no Dock icon, lives entirely in the menu bar
- **Built-in login** — sign in to Claude.ai directly in the app via WKWebView; no need to copy cookies from a browser
- **Session persistence** — session cookie stored in macOS Keychain; survives app restarts
- **Auto-refresh** — usage data updates every 5 minutes
- **Configurable menu bar text** — show 5-hour only, both percentages, or auto-show 7-day at 80%
- **Relative or absolute timestamps** — "3 minutes ago" or "14:32:05"
- **Animated layout** — panel smoothly resizes when extra credits ring appears or disappears

## How it works

All communication with Claude.ai goes through a hidden WKWebView loaded on `claude.ai`. API calls are made via JavaScript `fetch()` executed with `evaluateJavaScript` — same-origin requests that use WebKit's cookie jar automatically. This avoids TLS fingerprint issues entirely and requires no direct `URLSession` calls to Claude.ai.

**API endpoints used:**

1. `GET /api/organizations` — get the organization UUID
2. `GET /api/organizations/{id}/usage` — returns 5-hour, 7-day, and extra credit utilization data

## Settings

| Setting | Options |
|---|---|
| Menu bar display | 5-Hour Only · 5-Hour + 7-Day · Auto |
| Panel style | Compact (rings) · List (bars) |
| Show 7-Day section | On / Off |
| Timestamps | Relative / Absolute |

## Requirements

- macOS 14.0+
- Xcode 16+ (to build from source)

## Build

Open `Left.xcodeproj` in Xcode and press **Cmd+R**, or from the command line:

```bash
xcodebuild -project Left.xcodeproj -scheme Left -configuration Debug build
```

There is no `Package.swift` — this is a native Xcode project.

## Project structure

```
Left/
├── LeftApp.swift            # @main, MenuBarExtra + Window scenes
├── APIClient.swift          # Hidden WKWebView, JavaScript fetch() calls
├── KeychainHelper.swift     # Keychain save/load/delete for session cookie
├── UsageModel.swift         # @Observable data model, refresh timer, preferences
├── MenuBarLabel.swift       # Menu bar icon + percentage text
├── MenuView.swift           # Menu panel (dispatches compact/list)
├── CompactUsageView.swift   # Circular progress rings view
├── LoginView.swift          # WKWebView login flow with URL-based completion detection
└── SettingsView.swift       # Preferences window
```

## Acknowledgments

Based on [claude-bar](https://github.com/BOUSHABAMohammed/claude-bar) by [BOUSHABAMohammed](https://github.com/BOUSHABAMohammed), licensed under MIT.

## License

MIT
