import Foundation
import WallKit

/// The user's own panel library: panels saved here show up in the panel menus of every project on this Mac.
/// Stored as plain JSON (the same format as Export Panel Library) in Application Support.
final class MyPanels: ObservableObject {
    static let shared = MyPanels()

    @Published private(set) var panels: [PanelSpec] = []

    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LED Wall Tool", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("My Panels.json")
    }()

    private init() {
        if let d = try? Data(contentsOf: url), let p = try? JSONDecoder().decode([PanelSpec].self, from: d) { panels = p }
    }

    private static func key(_ s: PanelSpec) -> String { "\(s.mfr)|\(s.name)".lowercased() }

    func contains(_ s: PanelSpec) -> Bool { panels.contains { Self.key($0) == Self.key(s) } }
    /// True when a panel with this make and model is saved but its numbers differ.
    func differs(_ s: PanelSpec) -> Bool { panels.first { Self.key($0) == Self.key(s) }.map { $0 != s } ?? false }

    /// Adds the panel, or replaces the saved one with the same make and model.
    func save(_ s: PanelSpec) { save([s]) }

    func save(_ specs: [PanelSpec]) {
        for s in specs {
            if let i = panels.firstIndex(where: { Self.key($0) == Self.key(s) }) { panels[i] = s } else { panels.append(s) }
        }
        panels.sort { ($0.mfr, $0.name) < ($1.mfr, $1.name) }
        write()
    }

    func remove(_ s: PanelSpec) {
        panels.removeAll { Self.key($0) == Self.key(s) }
        write()
    }

    private func write() {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? e.encode(panels) { try? d.write(to: url, options: .atomic) }
    }
}
