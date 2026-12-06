import AppKit
import CoreGraphics
import CoreImage
import WallKit

/// How labels are printed: full color, shades of gray, or pure black and white for thermal label printers.
enum LabelInk: String, CaseIterable, Identifiable {
    case color = "Color", gray = "Grayscale", mono = "Black and White"
    var id: String { rawValue }

    func map(_ hex: String) -> String {
        switch self {
        case .color: return hex
        case .gray:
            let v = Int((pow(Labels.luminance(hex), 1 / 2.2) * 255).rounded())
            return String(format: "%02X%02X%02X", v, v, v)
        case .mono: return Labels.luminance(hex) < 0.12 ? "000000" : "FFFFFF"
        }
    }
}

/// Draws cable labels with CoreGraphics. One renderer for the editor canvas, the sheet preview, printing and PDF.
enum LabelRenderer {
    /// Points per millimeter.
    static let mm: CGFloat = 72 / 25.4

    /// Draws one label so it fills `rect` (y-down context). Templates that don't match the slot's shape are fitted and centered.
    static func draw(_ t: LabelTemplate, _ r: LabelRecord, in ctx: CGContext, rect: CGRect, ink: LabelInk = .color) {
        let natural = CGSize(width: t.width * mm, height: t.height * mm)
        guard natural.width > 0, natural.height > 0 else { return }
        let z = min(rect.width / natural.width, rect.height / natural.height)
        let origin = CGPoint(x: rect.midX - natural.width * z / 2, y: rect.midY - natural.height * z / 2)

        ctx.saveGState()
        let saved = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        defer { NSGraphicsContext.current = saved; ctx.restoreGState() }

        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.scaleBy(x: z, y: z)
        let bounds = CGRect(origin: .zero, size: natural)
        ctx.clip(to: bounds)
        if let bg = Labels.color(t.background, r) { ctx.setFillColor(NSColor(hex: ink.map(bg)).cgColor); ctx.fill(bounds) }

        for (i, e) in t.elements.enumerated() { element(t, i, e, r, ctx, ink) }
    }

    private static func element(_ t: LabelTemplate, _ index: Int, _ e: LabelElement, _ r: LabelRecord, _ ctx: CGContext, _ ink: LabelInk) {
        let frame = CGRect(x: e.x * mm, y: e.y * mm, width: e.w * mm, height: e.h * mm)
        let rawFill = Labels.color(e.fill, r)
        // A shape whose color comes from the cable but has none (no fiber cores, no phase) is left out.
        if [.rect, .ellipse, .line].contains(e.shape), e.fill != .none, rawFill == nil { return }
        let fill = rawFill.map(ink.map)
        var stroke = Labels.color(e.stroke, r).map(ink.map)
        var strokeWidth = e.strokeWidth
        // In black and white a colored area would vanish into the paper: keep its edge.
        // Big bands just go white; small marks (dots, tabs, boxes) keep an outline so they still read.
        let small = e.w * e.h < t.width * t.height * 0.2
        if ink == .mono, small, let raw = rawFill, fill == "FFFFFF", Labels.luminance(raw) < 0.9 {
            if stroke == nil || stroke == "FFFFFF" { stroke = "000000"; strokeWidth = max(strokeWidth, 0.5) }
        }
        if ink == .mono, stroke != nil { stroke = "000000" }

        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: frame.midX, y: frame.midY)
        if e.rotation != 0 { ctx.rotate(by: e.rotation * .pi / 180) }
        let local = CGRect(x: -frame.width / 2, y: -frame.height / 2, width: frame.width, height: frame.height)

        switch e.shape {
        case .rect, .ellipse:
            let path = e.shape == .ellipse ? CGPath(ellipseIn: local, transform: nil)
                : CGPath(roundedRect: local, cornerWidth: min(e.radius * mm, local.width / 2), cornerHeight: min(e.radius * mm, local.height / 2), transform: nil)
            if let fill { ctx.addPath(path); ctx.setFillColor(NSColor(hex: fill).cgColor); ctx.fillPath() }
            if let stroke, strokeWidth > 0 {
                ctx.addPath(path); ctx.setStrokeColor(NSColor(hex: stroke).cgColor); ctx.setLineWidth(strokeWidth); ctx.strokePath()
            }
            // Fiber core dots lose their color in black and white, so they get the core number instead.
            if ink == .mono, case .fiberCore(let n) = e.fill, let cores = r.values["cores"]?.split(separator: "-"), n < cores.count {
                var te = e; te.bold = true; te.shrink = true; te.align = .center; te.fontSize = 12
                text(String(cores[n]), te, in: local.insetBy(dx: local.width * 0.12, dy: local.height * 0.12),
                     color: NSColor(hex: Labels.contrast(on: fill ?? "FFFFFF")))
            }
        case .line:
            ctx.move(to: CGPoint(x: local.minX, y: local.minY)); ctx.addLine(to: CGPoint(x: local.maxX, y: local.maxY))
            ctx.setStrokeColor(NSColor(hex: stroke ?? fill ?? "000000").cgColor); ctx.setLineWidth(max(0.1, e.strokeWidth)); ctx.strokePath()
        case .image:
            if !image(e.image, in: local, ink, align: e.align) {
                ctx.setStrokeColor(NSColor.gray.cgColor); ctx.setLineWidth(0.4); ctx.setLineDash(phase: 0, lengths: [2, 2])
                ctx.stroke(local)
            }
        case .logo, .text:
            if e.shape == .logo, image(r.logo, in: local, ink, align: e.align) { return }
            if let fill { ctx.setFillColor(NSColor(hex: fill).cgColor); ctx.fill(local) }
            let s = Labels.fill(e.shape == .logo && e.text.isEmpty ? "{company}" : e.text, r)
            guard !s.isEmpty else { return }
            let behind = fill ?? ink.map(Labels.backdrop(t, below: index, at: (e.x + e.w / 2, e.y + e.h / 2), r))
            let hex: String
            if e.textColor == .contrast || ink == .mono {
                hex = Labels.contrast(on: behind)
            } else { hex = ink.map(Labels.color(e.textColor, r) ?? "000000") }
            text(s, e, in: local, color: NSColor(hex: hex))
        }
    }

    /// Draws image data fitted and centered in `r`; false when there's nothing to draw.
    private static func image(_ data: Data?, in r: CGRect, _ ink: LabelInk, align: LabelAlign = .center) -> Bool {
        guard let data, let img = picture(data, gray: ink != .color), img.size.width > 0 else { return false }
        let k = min(r.width / img.size.width, r.height / img.size.height)
        let sz = CGSize(width: img.size.width * k, height: img.size.height * k)
        let x = align == .left ? r.minX : align == .right ? r.maxX - sz.width : r.midX - sz.width / 2
        img.draw(in: CGRect(x: x, y: r.midY - sz.height / 2, width: sz.width, height: sz.height),
                 from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        return true
    }

    private static var pictures: [Int: NSImage] = [:]
    private static func picture(_ data: Data, gray: Bool) -> NSImage? {
        let key = data.hashValue ^ (gray ? 1 : 0)
        if let img = pictures[key] { return img }
        guard let img = NSImage(data: data) else { return nil }
        var out = img
        if gray, let ci = CIImage(data: data), let f = CIFilter(name: "CIColorControls") {
            f.setValue(ci, forKey: kCIInputImageKey); f.setValue(0, forKey: kCIInputSaturationKey)
            if let o = f.outputImage, let cg = CIContext().createCGImage(o, from: o.extent) { out = NSImage(cgImage: cg, size: img.size) }
        }
        if pictures.count > 40 { pictures.removeAll() }
        pictures[key] = out
        return out
    }

    static func font(_ e: LabelElement, _ size: CGFloat) -> NSFont {
        let w: NSFont.Weight = e.bold ? .heavy : .medium
        return e.mono ? .monospacedSystemFont(ofSize: size, weight: w) : .systemFont(ofSize: size, weight: w)
    }

    /// One line, vertically centered, shrunk to fit when the element allows it.
    private static func text(_ s: String, _ e: LabelElement, in r: CGRect, color: NSColor) {
        var size = CGFloat(e.fontSize)
        func attr(_ sz: CGFloat) -> NSAttributedString {
            let para = NSMutableParagraphStyle()
            para.alignment = e.align == .left ? .left : e.align == .right ? .right : .center
            para.lineBreakMode = .byClipping
            return NSAttributedString(string: s, attributes: [.font: font(e, sz), .foregroundColor: color, .paragraphStyle: para])
        }
        var a = attr(size)
        if e.shrink {
            let m = a.size()
            let k = min(1, (r.width - 0.5) / max(1, m.width), r.height / max(1, m.height * 0.82))
            if k < 1 { size = max(2.5, size * k); a = attr(size) }
        }
        let h = a.size().height
        // Center the capitals in the box rather than the whole line (descenders hang below).
        let f = font(e, size)
        let y = r.midY + f.capHeight / 2 - f.ascender
        a.draw(with: CGRect(x: r.minX, y: y, width: r.width, height: h + 2), options: [.usesLineFragmentOrigin])
    }

    // MARK: Sheets

    /// Label pages as PDF. `start` skips used labels on the first sheet; `outlines` draws each label's edge (for preview or plain paper).
    static func pdf(_ t: LabelTemplate, _ records: [LabelRecord], sheet: LabelSheet, start: Int = 0, outlines: Bool = false, ink: LabelInk = .color, title: String = "Labels") -> Data {
        let size = CGSize(width: sheet.pageW * mm, height: sheet.pageH * mm)
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: size)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: title, kCGPDFContextCreator as String: "LED Wall Tool"] as CFDictionary)
        else { return Data() }
        let per = max(1, sheet.perSheet), first = max(0, min(start, per - 1))
        let slots = records.isEmpty ? 0 : first + records.count
        let pages = max(1, (slots + per - 1) / per)
        for page in 0..<pages {
            ctx.beginPDFPage(nil)
            ctx.saveGState()
            ctx.translateBy(x: 0, y: size.height); ctx.scaleBy(x: 1, y: -1)
            for k in 0..<per {
                let slot = page * per + k
                let f = sheet.frame(k)
                let rect = CGRect(x: f.x * mm, y: f.y * mm, width: f.w * mm, height: f.h * mm)
                let i = slot - first
                if i >= 0, i < records.count { draw(t, records[i], in: ctx, rect: rect, ink: ink) }
                if outlines {
                    let rad = min(1.5 * mm, rect.height / 4)
                    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: rad, cornerHeight: rad, transform: nil))
                    ctx.setStrokeColor(NSColor(white: 0.7, alpha: 1).cgColor); ctx.setLineWidth(0.4); ctx.strokePath()
                }
            }
            ctx.restoreGState()
            ctx.endPDFPage()
        }
        ctx.closePDF()
        return data as Data
    }

    /// Fields and colors per label, for label software that does its own layout (merge printing).
    static func csv(_ records: [LabelRecord]) -> String {
        let keys = Labels.fields.map(\.token)
        let colorKeys = ["screen", "screen2", "port", "source", "phase", "core0", "core1"]
        func q(_ s: String) -> String { s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s }
        var rows = [(keys + colorKeys.map { $0 + "Color" }).joined(separator: ",")]
        for r in records {
            rows.append((keys.map { q(r.values[$0] ?? "") } + colorKeys.map { r.colors[$0].map { "#" + $0 } ?? "" }).joined(separator: ","))
        }
        return rows.joined(separator: "\n") + "\n"
    }
}

/// Label templates saved on this Mac, available in every project.
final class LabelLibrary: ObservableObject {
    static let shared = LabelLibrary()
    @Published var templates: [LabelTemplate] = [] { didSet { write() } }

    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LED Wall Tool", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("My Label Templates.json")
    }()

    private init() {
        if let d = try? Data(contentsOf: url), let t = try? JSONDecoder().decode([LabelTemplate].self, from: d) { templates = t }
    }

    private func write() {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? e.encode(templates) { try? d.write(to: url, options: .atomic) }
    }
}
