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

    static let version = "1.3.1"

    static let notes: [Note] = [
        Note(icon: "square.stack.3d.up", title: "Rigging hardware",
             text: "Add ground stack bases, bumpers or braces to a wall. They're counted in the parts list, added to the weight, and tagged on the Structure layer and drawings."),
        Note(icon: "rectangle.split.2x1", title: "Split a wall inside one canvas",
             text: "Split Wall ▸ Inside One Canvas keeps the pieces on the same processor, each at its own spot on the canvas."),
        Note(icon: "ruler", title: "Feet and pounds everywhere",
             text: "With Feet / pounds picked in Project Settings, weights and 3D positions use them too, including the fields you type in."),
        Note(icon: "cpu", title: "NovaStar H5",
             text: "Each H5 sending card is its own processor: H_20xRJ45, H_16xRJ45+2xfiber and H_4xfiber."),
        Note(icon: "doc", title: "Open from Finder",
             text: "Double-click a .ledwall file, or drop it on the Dock icon, to open it."),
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
