import Foundation

// Cable labels: free-form templates (millimeters, origin top-left) whose text and colors are filled from the
// cable schedule, laid out on label sheets (Avery and friends) or single labels for a label printer.

/// Where an element's color comes from.
public enum LabelColor: Codable, Hashable, Sendable {
    case none
    case fixed(String)
    /// The wall's color; for trunks and fiber, the distro's.
    case screen
    /// The wall's second color (falls back to its first).
    case screen2
    /// The data run or power circuit's color, as drawn on the maps.
    case port
    /// The distro, converter or power distro the cable leaves from.
    case source
    /// The power circuit's phase (L1 black, L2 red, L3 blue).
    case phase
    /// TIA-598 color of the cable's nth fiber core (0 = first core listed).
    case fiberCore(Int)
    /// Black or white, whichever reads better on what's behind it (text only).
    case contrast

    public static let black = LabelColor.fixed("000000")
    public static let white = LabelColor.fixed("FFFFFF")

    public var title: String {
        switch self {
        case .none: "None"
        case .fixed: "Fixed"
        case .screen: "Screen color"
        case .screen2: "Screen color 2"
        case .port: "Port / circuit color"
        case .source: "Distro color"
        case .phase: "Phase color"
        case .fiberCore(let n): "Fiber core \(n + 1) color"
        case .contrast: "Auto (contrast)"
        }
    }
}

public enum LabelShape: String, Codable, CaseIterable, Identifiable, Sendable {
    /// `logo` draws the project's company logo, or the company name when there's no logo.
    case rect, ellipse, text, image, line, logo
    public var id: String { rawValue }
    public var title: String {
        switch self { case .rect: "Rectangle"; case .ellipse: "Circle"; case .text: "Text"; case .image: "Image"; case .line: "Line"; case .logo: "Company logo" }
    }
}

public enum LabelAlign: String, Codable, CaseIterable, Identifiable, Sendable {
    case left, center, right
    public var id: String { rawValue }
}

public struct LabelElement: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var shape: LabelShape
    /// Frame in millimeters from the label's top-left, before rotation (rotation is about the frame's center).
    public var x: Double, y: Double, w: Double, h: Double
    /// Degrees, clockwise.
    public var rotation = 0.0
    public var fill = LabelColor.none
    public var stroke = LabelColor.none
    /// Stroke width, points.
    public var strokeWidth = 0.5
    /// Corner radius, millimeters (rectangles).
    public var radius = 0.0
    /// Text with fields, e.g. "{port}" or "{wall} · {length}".
    public var text = ""
    /// Points; shrinks to fit the frame when `shrink` is on.
    public var fontSize = 10.0
    public var bold = false
    public var mono = false
    public var align = LabelAlign.center
    public var textColor = LabelColor.contrast
    public var shrink = true
    /// PNG data for image elements (a logo).
    public var image: Data?

    public init(_ shape: LabelShape, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        self.shape = shape; self.x = x; self.y = y; self.w = w; self.h = h
    }
}

public struct LabelTemplate: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var name: String
    /// Label size, millimeters.
    public var width: Double
    public var height: Double
    public var background = LabelColor.white
    /// Back to front.
    public var elements: [LabelElement] = []
    /// Labels printed per cable (one for each end = 2).
    public var copies = 2
    /// Cables this template prints by default; empty = all.
    public var media: [CableMedium] = []
    /// The sheet it was designed for.
    public var sheetID: String?
    public init(name: String, width: Double, height: Double) { self.name = name; self.width = width; self.height = height }

    private enum CodingKeys: String, CodingKey { case id, name, width, height, background, elements, copies, media, sheetID }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Label"
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 66.675
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? 25.4
        background = try c.decodeIfPresent(LabelColor.self, forKey: .background) ?? .white
        elements = try c.decodeIfPresent([LabelElement].self, forKey: .elements) ?? []
        copies = try c.decodeIfPresent(Int.self, forKey: .copies) ?? 2
        let media = (try? c.decodeIfPresent([String].self, forKey: .media)) ?? nil
        self.media = media?.compactMap(CableMedium.init(rawValue:)) ?? []
        sheetID = try c.decodeIfPresent(String.self, forKey: .sheetID)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
        try c.encode(width, forKey: .width); try c.encode(height, forKey: .height)
        try c.encode(background, forKey: .background); try c.encode(elements, forKey: .elements)
        try c.encode(copies, forKey: .copies); try c.encode(media.map(\.rawValue), forKey: .media)
        try c.encodeIfPresent(sheetID, forKey: .sheetID)
    }
}

/// A sheet of labels. Millimeters; pitch = distance from one label's left/top edge to the next.
public struct LabelSheet: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var pageW: Double, pageH: Double
    public var cols: Int, rows: Int
    public var labelW: Double, labelH: Double
    public var left: Double, top: Double
    public var hPitch: Double, vPitch: Double

    public var perSheet: Int { cols * rows }
    /// Frame of label `i` (row-major) on its page, millimeters from the top-left.
    public func frame(_ i: Int) -> (x: Double, y: Double, w: Double, h: Double) {
        let k = i % max(1, perSheet)
        return (left + Double(k % cols) * hPitch, top + Double(k / cols) * vPitch, labelW, labelH)
    }

    static func inch(_ id: String, _ name: String, letter: Bool = true, cols: Int, rows: Int, w: Double, h: Double,
                     left: Double, top: Double, hp: Double, vp: Double) -> LabelSheet {
        let i = 25.4
        return LabelSheet(id: id, name: name, pageW: 8.5 * i, pageH: 11 * i, cols: cols, rows: rows, labelW: w * i, labelH: h * i,
                          left: left * i, top: top * i, hPitch: hp * i, vPitch: vp * i)
    }
    static func a4(_ id: String, _ name: String, cols: Int, rows: Int, w: Double, h: Double, left: Double, top: Double, hp: Double, vp: Double) -> LabelSheet {
        LabelSheet(id: id, name: name, pageW: 210, pageH: 297, cols: cols, rows: rows, labelW: w, labelH: h, left: left, top: top, hPitch: hp, vPitch: vp)
    }

    /// One label per page, for label printers (Brady, Dymo, Zebra) — the page is the label.
    public static func single(w: Double, h: Double) -> LabelSheet {
        LabelSheet(id: "single", name: "Label printer (one per page)", pageW: w, pageH: h, cols: 1, rows: 1, labelW: w, labelH: h,
                   left: 0, top: 0, hPitch: w, vPitch: h)
    }

    public static let presets: [LabelSheet] = [
        inch("avery-5160", "Avery 5160 / 8160 — 1 × 2⅝″, 30", cols: 3, rows: 10, w: 2.625, h: 1, left: 0.1875, top: 0.5, hp: 2.75, vp: 1),
        inch("avery-5161", "Avery 5161 / 8161 — 1 × 4″, 20", cols: 2, rows: 10, w: 4, h: 1, left: 0.15625, top: 0.5, hp: 4.1875, vp: 1),
        inch("avery-5162", "Avery 5162 / 8162 — 1⅓ × 4″, 14", cols: 2, rows: 7, w: 4, h: 4.0 / 3, left: 0.15625, top: 0.8333, hp: 4.1875, vp: 4.0 / 3),
        inch("avery-5163", "Avery 5163 / 8163 — 2 × 4″, 10", cols: 2, rows: 5, w: 4, h: 2, left: 0.15625, top: 0.5, hp: 4.1875, vp: 2),
        inch("avery-5164", "Avery 5164 / 8164 — 3⅓ × 4″, 6", cols: 2, rows: 3, w: 4, h: 10.0 / 3, left: 0.15625, top: 0.5, hp: 4.1875, vp: 10.0 / 3),
        inch("avery-5167", "Avery 5167 / 8167 — ½ × 1¾″, 80", cols: 4, rows: 20, w: 1.75, h: 0.5, left: 0.28125, top: 0.5, hp: 2.0625, vp: 0.5),
        inch("avery-5195", "Avery 5195 / 6430 — ⅔ × 1¾″, 60", cols: 4, rows: 15, w: 1.75, h: 2.0 / 3, left: 0.28125, top: 0.5, hp: 2.0625, vp: 2.0 / 3),
        a4("avery-l7160", "Avery L7160 (A4) — 63.5 × 38.1 mm, 21", cols: 3, rows: 7, w: 63.5, h: 38.1, left: 7.2, top: 15.1, hp: 66.0, vp: 38.1),
        a4("avery-l7163", "Avery L7163 (A4) — 99.1 × 38.1 mm, 14", cols: 2, rows: 7, w: 99.1, h: 38.1, left: 4.65, top: 15.15, hp: 101.6, vp: 38.1),
        a4("avery-l7651", "Avery L7651 (A4) — 38.1 × 21.2 mm, 65", cols: 5, rows: 13, w: 38.1, h: 21.2, left: 4.75, top: 10.7, hp: 40.6, vp: 21.2),
    ]
    public static func preset(_ id: String?) -> LabelSheet? { presets.first { $0.id == id } }
}

/// One label to print: a cable, which copy, and its field values.
public struct LabelRecord: Hashable, Sendable, Identifiable {
    public var line: CableLine
    public var copy: Int
    public var values: [String: String]
    public var colors: [String: String]
    /// The project's company logo (PNG).
    public var logo: Data?
    public var id: String { "\(line.key)#\(copy)" }
}

public enum Labels {
    /// Fields a text element can use, with a sample value for the editor.
    public static let fields: [(token: String, title: String)] = [
        ("port", "Port / circuit (1A-3, MW-C4a)"), ("wall", "Screen name"), ("wallCode", "Screen code"),
        ("source", "Distro / converter (XD 1A)"), ("distro", "Distro short (1A)"), ("processor", "Processor"),
        ("length", "Cable length"), ("from", "From"), ("to", "To (first panel)"), ("medium", "Cable type"),
        ("phase", "Phase"), ("soca", "Socapex position"), ("cores", "Fiber cores (1-2)"), ("panels", "Panels on run"),
        ("load", "Load"), ("copy", "Copy (1, 2)"), ("copies", "Copies"), ("company", "Company"), ("project", "Project"),
        ("venue", "Venue"), ("client", "Client"), ("note", "Note"),
    ]

    /// TIA-598 fiber colors, core 1 = blue.
    public static let fiberHex = ["1F6FEB", "FF8C1A", "2FB344", "8B5A2B", "8A9199", "FFFFFF", "E03131", "000000",
                                  "FAD02C", "8E44AD", "F4A6C1", "3BC9DB"]
    public static func fiberHex(core n: Int) -> String { fiberHex[((n - 1) % 12 + 12) % 12] }

    public static func phaseHex(_ phase: String) -> String? {
        guard let l = phase.split(separator: "-").first else { return nil }
        switch l { case "L1": return "000000"; case "L2": return "E03131"; case "L3": return "1F6FEB"; default: return nil }
    }

    public struct Filter: Hashable, Sendable {
        public var media: Set<CableMedium> = [.cat]
        /// Empty = every wall.
        public var walls: Set<UUID> = []
        public var copies = 2
        public init() {}
    }

    public static func records(_ p: LEDProject, _ rep: Report, _ f: Filter) -> [LabelRecord] {
        let lines = Schedules.cables(p, rep, walls: p.walls).filter { l in
            f.media.contains(l.medium) && (f.walls.isEmpty || l.wallID.map(f.walls.contains) ?? true)
        }
        return lines.flatMap { l in (1...max(1, f.copies)).map { record(p, l, copy: $0, of: max(1, f.copies)) } }
    }

    public static func record(_ p: LEDProject, _ l: CableLine, copy: Int = 1, of copies: Int = 2) -> LabelRecord {
        let wall = p.walls.first { $0.id == l.wallID }
        let proc = p.processors.first { $0.id == l.processorID }
        let soca = l.from.contains(" · ") ? l.from : ""
        var v: [String: String] = [
            "port": l.run, "wall": wall?.name ?? l.wall, "wallCode": wall?.labelCode ?? "", "source": l.source,
            "distro": l.source.split(separator: " ").last.map(String.init) ?? "", "processor": proc?.name ?? "",
            "length": l.length.map { CableLengths.text($0, p.settings.units) } ?? "", "from": l.from, "to": l.to,
            "medium": l.medium.rawValue, "phase": l.phase, "soca": soca,
            "cores": l.fiberCores.isEmpty ? "" : l.fiberCores.map(String.init).joined(separator: "-"),
            "panels": l.panels > 0 ? "\(l.panels)" : "", "load": l.load, "copy": "\(copy)", "copies": "\(copies)",
            "company": p.titleBlock.company, "project": p.name, "venue": p.venue, "client": p.client, "note": l.note,
        ]
        if l.medium == .trunk || l.medium == .fiber || l.medium == .fiberBackup { v["distro"] = l.to.split(separator: " ").last.map(String.init) ?? "" }
        let screen = wall?.colorHex ?? l.sourceColorHex ?? l.colorHex ?? "CCCCCC"
        var c: [String: String] = ["screen": screen, "screen2": wall?.colorHex2 ?? screen, "port": l.colorHex ?? screen,
                                   "source": l.sourceColorHex ?? screen]
        if let ph = phaseHex(l.phase) { c["phase"] = ph }
        for (i, core) in l.fiberCores.enumerated() { c["core\(i)"] = fiberHex(core: core) }
        return LabelRecord(line: l, copy: copy, values: v, colors: c, logo: p.labelLogo)
    }

    /// Replaces {field} tokens; unknown fields stay as typed so mistakes show on the preview.
    /// A " · " separated part whose fields are all empty is dropped, so "{panels} panels · {load}" doesn't print "panels ·".
    public static func fill(_ text: String, _ r: LabelRecord) -> String {
        guard text.contains("{") else { return text }
        let parts = text.components(separatedBy: " · ").compactMap { part -> String? in
            var out = "", i = part.startIndex, fields = 0, filled = 0
            while i < part.endIndex {
                if part[i] == "{", let close = part[i...].firstIndex(of: "}") {
                    let key = String(part[part.index(after: i)..<close])
                    if let val = r.values[key] { out += val; fields += 1; if !val.isEmpty { filled += 1 } } else { out += part[i...close] }
                    i = part.index(after: close)
                } else { out.append(part[i]); i = part.index(after: i) }
            }
            return fields > 0 && filled == 0 ? nil : out
        }
        return parts.joined(separator: " · ").trimmingCharacters(in: .whitespaces)
    }

    /// Hex for a color source on this record; nil = draw nothing.
    public static func color(_ c: LabelColor, _ r: LabelRecord) -> String? {
        switch c {
        case .none, .contrast: return nil
        case .fixed(let h): return h
        case .screen: return r.colors["screen"]
        case .screen2: return r.colors["screen2"]
        case .port: return r.colors["port"]
        case .source: return r.colors["source"]
        case .phase: return r.colors["phase"] ?? "868E96"
        case .fiberCore(let n): return r.colors["core\(n)"]
        }
    }

    /// Relative luminance 0…1 of a hex color.
    public static func luminance(_ hex: String) -> Double {
        var v: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&v)
        func ch(_ x: UInt64) -> Double { let c = Double(x & 0xFF) / 255; return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * ch(v >> 16) + 0.7152 * ch(v >> 8) + 0.0722 * ch(v)
    }

    /// The fill under a point of the label (topmost filled shape below element `index`, else the background).
    public static func backdrop(_ t: LabelTemplate, below index: Int, at p: (x: Double, y: Double), _ r: LabelRecord) -> String {
        for e in t.elements[..<min(index, t.elements.count)].reversed() where e.shape == .rect || e.shape == .ellipse {
            guard let hex = color(e.fill, r) else { continue }
            if p.x >= e.x && p.x <= e.x + e.w && p.y >= e.y && p.y <= e.y + e.h { return hex }
        }
        return color(t.background, r) ?? "FFFFFF"
    }

    /// Black or white for text on `hex`.
    public static func contrast(on hex: String) -> String { luminance(hex) > 0.3 ? "000000" : "FFFFFF" }

    /// A sample record for designing without a project, or when the filter matches nothing.
    public static func sample(_ p: LEDProject) -> LabelRecord {
        var l = CableLine(wall: "Main Wall", run: "1A-3", kind: .data, medium: .cat, from: "1A-3", to: "5.8", panels: 14,
                          jumpers: 13, load: "92%", phase: "")
        l.source = "XD 1A"; l.colorHex = RunColors.hex(2, .data); l.sourceColorHex = EquipmentColors.distroHex(0)
        l.fiberCores = [1, 2]; l.length = 25 * 0.3048
        var r = record(p, l)
        r.values["wall"] = "Main Wall"; r.values["wallCode"] = "MW"
        r.colors["screen"] = "7B61FF"; r.colors["screen2"] = "9AA0A6"
        return r
    }
}

// MARK: - Built-in templates (modeled on working show labels)

extension LabelTemplate {
    static let avery5160 = (w: 66.675, h: 25.4)

    /// Cable flag: screen-color band, port-color body with a big port ID, fiber dots and a wall name strip.
    public static let cableFlag: LabelTemplate = {
        var t = LabelTemplate(name: "Cable Flag", width: avery5160.w, height: avery5160.h)
        t.id = builtInID(1)
        t.sheetID = "avery-5160"; t.media = [.cat, .backfeed]
        var band = LabelElement(.rect, 0, 0, t.width, 4.5); band.fill = .screen
        var body = LabelElement(.rect, 0, 4.5, t.width, 13.5); body.fill = .port; body.stroke = .black; body.strokeWidth = 0.6
        var logo = LabelElement(.logo, 1.5, 5.5, 13, 7); logo.text = "{company}"; logo.bold = true; logo.fontSize = 9; logo.align = .left
        var port = LabelElement(.text, 15.5, 4.8, 33.5, 13); port.text = "{port}"; port.bold = true; port.fontSize = 26
        var c1 = LabelElement(.ellipse, 50, 9.2, 5, 5); c1.fill = .fiberCore(0); c1.stroke = .black; c1.strokeWidth = 0.3
        var c2 = LabelElement(.ellipse, 56.5, 9.2, 5, 5); c2.fill = .fiberCore(1); c2.stroke = .black; c2.strokeWidth = 0.3
        var copy = LabelElement(.text, 54, 4.8, 11, 3.6); copy.text = "X{copy}"; copy.fontSize = 6; copy.align = .right
        var len = LabelElement(.text, 1.5, 12.5, 13, 4.5); len.text = "{length}"; len.fontSize = 7; len.align = .left; len.bold = true
        var strip = LabelElement(.rect, 0, 18, t.width, t.height - 18); strip.fill = .screen2
        var wall = LabelElement(.text, 2, 18.3, t.width - 4, t.height - 18.6); wall.text = "{wall}"; wall.fontSize = 10; wall.bold = true
        t.elements = [band, body, logo, port, c1, c2, copy, len, strip, wall]
        return t
    }()

    /// Distro strip: two-tone screen background, wall/distro header, big port, rotated logo, lengths and fiber cores.
    public static let distroStrip: LabelTemplate = {
        var t = LabelTemplate(name: "Distro Strip", width: avery5160.w, height: avery5160.h)
        t.id = builtInID(2)
        t.sheetID = "avery-5160"; t.media = [.cat]
        var top = LabelElement(.rect, 0, 0, t.width, t.height / 2); top.fill = .screen
        var bottom = LabelElement(.rect, 0, t.height / 2, t.width, t.height / 2); bottom.fill = .screen2
        var wall = LabelElement(.text, 1.5, 0.6, 30, 3.6); wall.text = "{wall}"; wall.fontSize = 6; wall.align = .left
        var port = LabelElement(.text, 1.5, 5, 24, 9); port.text = "{port}"; port.fontSize = 17; port.align = .left
        var to = LabelElement(.text, 1.5, 13.5, 24, 6); to.text = "→ {to}"; to.fontSize = 9; to.align = .left
        var lenL = LabelElement(.text, 19, 9, 14, 4); lenL.text = "{length}"; lenL.fontSize = 6.5; lenL.rotation = -90
        var logo = LabelElement(.logo, 24.5, 9.7, 18, 6); logo.text = "{company}"; logo.bold = true; logo.fontSize = 10; logo.rotation = -90
        var lenR = LabelElement(.text, 30.5, 9, 14, 4); lenR.text = "{length}"; lenR.fontSize = 6.5; lenR.rotation = -90
        var hdr = LabelElement(.text, 40, 0.6, 25, 3.6); hdr.text = "{source}"; hdr.fontSize = 6.5; hdr.align = .right
        var dist = LabelElement(.text, 44, 3.6, 21, 6); dist.text = "{distro}"; dist.fontSize = 11; dist.align = .right
        var c1 = LabelElement(.ellipse, 47, 11, 3.2, 3.2); c1.fill = .fiberCore(0); c1.stroke = .black; c1.strokeWidth = 0.25
        var c2 = LabelElement(.ellipse, 50.6, 11, 3.2, 3.2); c2.fill = .fiberCore(1); c2.stroke = .black; c2.strokeWidth = 0.25
        var cores = LabelElement(.text, 54.5, 10.6, 11, 4); cores.text = "{cores}"; cores.fontSize = 6; cores.bold = true; cores.align = .left
        var foot = LabelElement(.text, 1.5, 21, 30, 3.6); foot.text = "{medium}"; foot.fontSize = 5.5; foot.align = .left
        var footR = LabelElement(.text, 40, 21, 25, 3.6); footR.text = "{processor}"; footR.fontSize = 5.5; footR.align = .right
        t.elements = [top, bottom, wall, port, to, lenL, logo, lenR, hdr, dist, c1, c2, cores, foot, footR]
        return t
    }()

    /// Simple wrap: port color tab, big port, wall and length — small enough for 5167 return-address labels.
    public static let simpleWrap: LabelTemplate = {
        var t = LabelTemplate(name: "Simple Wrap", width: 44.45, height: 12.7)
        t.id = builtInID(3)
        t.sheetID = "avery-5167"; t.media = [.cat, .backfeed, .power]
        var tab = LabelElement(.rect, 0, 0, 5, t.height); tab.fill = .port
        var port = LabelElement(.text, 6, 0.5, 26, 7.5); port.text = "{port}"; port.bold = true; port.fontSize = 13; port.align = .left
        var len = LabelElement(.text, 31, 0.5, 12.5, 7.5); len.text = "{length}"; len.fontSize = 8; len.align = .right
        var sub = LabelElement(.text, 6, 8, 37.5, 4.2); sub.text = "{wall} → {to}"; sub.fontSize = 6; sub.align = .left
        t.elements = [tab, port, len, sub]
        return t
    }()

    /// Power circuit: phase color tab, circuit, Socapex position and length.
    public static let powerCircuit: LabelTemplate = {
        var t = LabelTemplate(name: "Power Circuit", width: avery5160.w, height: avery5160.h)
        t.id = builtInID(4)
        t.sheetID = "avery-5160"; t.media = [.power, .socapex]
        var band = LabelElement(.rect, 0, 0, t.width, 4.5); band.fill = .screen
        var tab = LabelElement(.rect, 0, 4.5, 10, t.height - 4.5); tab.fill = .phase
        var ph = LabelElement(.text, 0, 4.5, 10, t.height - 4.5); ph.text = "{phase}"; ph.fontSize = 8; ph.bold = true; ph.rotation = -90
        var port = LabelElement(.text, 12, 5, 40, 11); port.text = "{port}"; port.bold = true; port.fontSize = 20; port.align = .left
        var len = LabelElement(.text, 48, 5, 17, 6); len.text = "{length}"; len.fontSize = 9; len.bold = true; len.align = .right
        var soca = LabelElement(.text, 12, 16, 52, 4); soca.text = "{soca}"; soca.fontSize = 7; soca.align = .left
        var wall = LabelElement(.text, 2, 0, t.width - 4, 4.5); wall.text = "{wall}"; wall.fontSize = 7
        var load = LabelElement(.text, 12, 20.5, 52, 4); load.text = "{panels} panels · {load}"; load.fontSize = 6; load.align = .left
        t.elements = [band, tab, ph, port, len, soca, wall, load]
        return t
    }()

    /// Fiber / trunk: distro color body, cores as dots.
    public static let fiberTrunk: LabelTemplate = {
        var t = LabelTemplate(name: "Fiber Trunk", width: avery5160.w, height: avery5160.h)
        t.id = builtInID(5)
        t.sheetID = "avery-5160"; t.media = [.trunk, .fiber, .fiberBackup]
        var body = LabelElement(.rect, 0, 0, t.width, t.height); body.fill = .source
        var from = LabelElement(.text, 2, 1, 40, 5); from.text = "{from}"; from.fontSize = 8; from.align = .left
        var to = LabelElement(.text, 2, 6, 44, 11); to.text = "{to}"; to.bold = true; to.fontSize = 17; to.align = .left
        var c1 = LabelElement(.ellipse, 48, 8, 5, 5); c1.fill = .fiberCore(0); c1.stroke = .black; c1.strokeWidth = 0.3
        var c2 = LabelElement(.ellipse, 54.5, 8, 5, 5); c2.fill = .fiberCore(1); c2.stroke = .black; c2.strokeWidth = 0.3
        var cores = LabelElement(.text, 46, 13.5, 16, 4); cores.text = "Cores {cores}"; cores.fontSize = 6
        var len = LabelElement(.text, 44, 1, 21, 5); len.text = "{length}"; len.fontSize = 8; len.bold = true; len.align = .right
        var foot = LabelElement(.text, 2, 19, t.width - 4, 5); foot.text = "{medium} · {port}"; foot.fontSize = 7; foot.align = .left
        t.elements = [body, from, to, c1, c2, cores, len, foot]
        return t
    }()

    static func builtInID(_ n: Int) -> UUID { UUID(uuidString: String(format: "1AB E1000-0000-0000-0000-%012d", n).replacingOccurrences(of: " ", with: ""))! }
    public var isBuiltIn: Bool { (1...5).contains { id == Self.builtInID($0) } }

    public static let builtIns: [LabelTemplate] = [cableFlag, distroStrip, simpleWrap, powerCircuit, fiberTrunk]
}
