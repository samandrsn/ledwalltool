import SwiftUI
import AppKit

/// The "What's New" notes for this version. Shown once after an update (and on first launch, after the
/// disclaimer), and any time from LED Wall Tool ▸ What's New.
/// Update `notes` for each release; versions without notes skip the popup.
enum WhatsNew {
    struct Note: Identifiable {
        let icon: String
        let title: String
        let text: String
        var id: String { title }
    }

    static let version = "1.3.2"

    static let notes: [Note] = [
        Note(icon: "scope", title: "See where positions are measured from",
             text: "The 3D view marks 0, 0, 0 on the floor, with arrows for X, Y and Z. Select a wall to see the corner its position refers to."),
        Note(icon: "square.grid.3x3", title: "Clearer position fields",
             text: "Across (X), Height (Y) and Downstage (Z) for walls and gear, and the floor grid is in feet when the project is."),
    ]

    private static let seenKey = "whatsNewSeen"

    /// True when this version has notes the user hasn't seen yet. Skipped in the `-demo` screenshot mode.
    static var isDue: Bool {
        !UserDefaults.standard.bool(forKey: "demo") && AppInfo.version == version && !notes.isEmpty
            && UserDefaults.standard.string(forKey: seenKey) != version
    }

    static func markSeen() { UserDefaults.standard.set(version, forKey: seenKey) }
}

struct WhatsNewView: View {
    /// Set when shown as a sheet at launch; the menu's window closes itself.
    var onDone: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("What's new").font(.title2.bold())
                    Text("LED Wall Tool \(WhatsNew.version)").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 14) {
                ForEach(WhatsNew.notes) { n in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: n.icon)
                            .font(.title3)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(n.title).font(.headline)
                            Text(n.text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            HStack {
                Link("Full release notes", destination: URL(string: "\(AppInfo.repoURL.absoluteString)#whats-new-in-\(WhatsNew.version.replacingOccurrences(of: ".", with: ""))")!)
                    .font(.callout)
                Spacer()
                Button("Continue") {
                    WhatsNew.markSeen()
                    if let onDone { onDone() } else { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}
