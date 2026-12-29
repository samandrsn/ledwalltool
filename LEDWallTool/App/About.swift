import SwiftUI
import AppKit

enum AppInfo {
    static let repo = "samandrsn/ledwalltool"
    static let repoURL = URL(string: "https://github.com/\(repo)")!
    static let releasesURL = URL(string: "https://github.com/\(repo)/releases")!
    static let coffeeURL = URL(string: "https://buymeacoffee.com/samandrsn")!

    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1" }

    /// Shown in About, on first launch and in DISCLAIMER.md. Bump `disclaimerVersion` when the wording changes
    /// so everyone sees it again.
    static let disclaimerVersion = 1
    static let disclaimerSummary = "LED Wall Tool is a planning aid. Its power, data, weight, rigging, pixel and cable figures come from manufacturer specs and the values you enter, and may be incomplete or wrong."
    static let disclaimer = """
    LED Wall Tool is a planning aid, not a substitute for professional judgment. Its power, data, weight, rigging, pixel and cable figures are calculated from manufacturer specifications and the values you enter, and may be incomplete, out of date or wrong. You are responsible for checking every result against current manufacturer documentation, and for having qualified people verify power distribution, rigging and data before any show or installation.

    LED Wall Tool is provided "as is", without warranty of any kind. To the fullest extent permitted by law, Sam Anderson and the contributors are not liable for any loss or damage arising from the use of LED Wall Tool or its output, including lost wages, lost time, lost revenue, rental, labor or travel costs, equipment damage, show delays or cancellations, or injury, even if told such loss was possible.

    By using LED Wall Tool you accept these terms.
    """
}

/// App icon, version, credit, update check and the disclaimer.
struct AboutView: View {
    @ObservedObject private var updates = UpdateChecker.shared

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 128, height: 128)
            Text("LED Wall Tool").font(.title.bold())
            Text("Version \(AppInfo.version) (\(AppInfo.build))").foregroundStyle(.secondary)
            Text("Made with love in Indy by Sam Anderson")
                .padding(.top, 4)
            HStack(spacing: 12) {
                Button(updates.checking ? "Checking…" : "Check for Updates…") { updates.check(userInitiated: true) }
                    .disabled(updates.checking)
                Link("GitHub", destination: AppInfo.repoURL)
                Link("Buy Me a Coffee", destination: AppInfo.coffeeURL)
            }
            .padding(.top, 6)
            Divider().padding(.vertical, 6)
            ScrollView {
                Text(AppInfo.disclaimer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(height: 150)
            Text("Open source under the MIT License.").font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(24)
        .frame(width: 440)
    }
}

/// Shown once (per disclaimer version) before the app is used.
struct DisclaimerSheet: View {
    let accept: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Before you start").font(.title2.bold())
                    Text("LED Wall Tool \(AppInfo.version)").foregroundStyle(.secondary)
                }
            }
            ScrollView {
                Text(AppInfo.disclaimer)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(height: 230)
            HStack {
                Text("You can read this again in About LED Wall Tool.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("I Understand", action: accept).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520)
        .interactiveDismissDisabled()
    }
}

/// Checks GitHub for a newer release: quietly once a day at launch, or on request.
@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    @Published private(set) var checking = false

    private let lastCheckKey = "lastUpdateCheck"

    /// Launch-time check, at most once a day. Only speaks up when there's a newer version.
    func checkIfDue() {
        guard !UserDefaults.standard.bool(forKey: "demo") else { return }
        let last = UserDefaults.standard.object(forKey: lastCheckKey) as? Date ?? .distantPast
        guard Date().timeIntervalSince(last) > 24 * 3600 else { return }
        check(userInitiated: false)
    }

    func check(userInitiated: Bool) {
        guard !checking else { return }
        checking = true
        Task {
            defer { checking = false }
            do {
                let release = try await Self.latestRelease()
                UserDefaults.standard.set(Date(), forKey: lastCheckKey)
                let latest = release.tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
                if Self.isNewer(latest, than: AppInfo.version) {
                    let a = NSAlert()
                    a.messageText = "LED Wall Tool \(latest) is available"
                    a.informativeText = "You have \(AppInfo.version). Download the new version from GitHub, then replace the app in your Applications folder."
                    a.addButton(withTitle: "Download")
                    a.addButton(withTitle: "Later")
                    if a.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(release.url) }
                } else if userInitiated {
                    let a = NSAlert()
                    a.messageText = "You're up to date"
                    a.informativeText = "LED Wall Tool \(AppInfo.version) is the latest version."
                    a.runModal()
                }
            } catch {
                guard userInitiated else { return }
                let a = NSAlert()
                a.messageText = "Couldn't check for updates"
                a.informativeText = "\(error.localizedDescription)\n\nYou can always find the latest version on GitHub."
                a.addButton(withTitle: "Open GitHub")
                a.addButton(withTitle: "OK")
                if a.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(AppInfo.releasesURL) }
            }
        }
    }

    private struct Release { let tag: String; let url: URL }

    /// Anonymous, unauthenticated request: no cookies, no cache, no stored credentials. GitHub only sees an
    /// ordinary request for the public release list, with the app version in the User-Agent.
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieAcceptPolicy = .never
        c.httpShouldSetCookies = false
        c.httpCookieStorage = nil
        c.urlCredentialStorage = nil
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c)
    }()

    private static func latestRelease() async throws -> Release {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(AppInfo.repo)/releases/latest")!)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("LEDWallTool/\(AppInfo.version)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 15
        let (data, resp) = try await session.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String else { throw URLError(.badServerResponse) }
        let url = (json["html_url"] as? String).flatMap(URL.init(string:)) ?? AppInfo.releasesURL
        return Release(tag: tag, url: url)
    }

    /// Compares dotted version numbers: "1.10.0" > "1.9.2".
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}

/// About and Check for Updates in the app menu.
struct AppInfoCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About LED Wall Tool") { openWindow(id: "about") }
            Button("What's New in \(WhatsNew.version)") { openWindow(id: "whatsnew") }
            Button("Check for Updates…") { UpdateChecker.shared.check(userInitiated: true) }
        }
    }
}
