import PDFKit
import SwiftUI
import UniformTypeIdentifiers
import WallKit

/// Cable label designer: pick or design a template, choose which cables, print on label sheets.
struct LabelsView: View {
    @EnvironmentObject private var store: ProjectStore
    @ObservedObject private var library = LabelLibrary.shared
    @Environment(\.dismiss) private var dismiss

    @AppStorage("labels.template") private var templateID = LabelTemplate.cableFlag.id.uuidString
    @AppStorage("labels.sheet") private var sheetChoice = ""          // "" = the template's own sheet
    @AppStorage("labels.outlines") private var outlines = false
    @AppStorage("labels.ink") private var inkRaw = LabelInk.color.rawValue
    @State private var media: Set<CableMedium> = [.cat]
    @State private var walls: Set<UUID> = []
    @State private var copies = 2
    @State private var start = 1
    @State private var selected: UUID?
    @State private var tab = Tab.design
    @State private var previewIndex = 0
    @State private var pdf = Data()

    enum Tab: String, CaseIterable { case design = "Design", sheet = "Sheet" }

    private var ink: LabelInk { LabelInk(rawValue: inkRaw) ?? .color }

    // MARK: Template lookup and editing

    private var current: LabelTemplate {
        let id = UUID(uuidString: templateID)
        return store.project.labelTemplates.first { $0.id == id } ?? library.templates.first { $0.id == id }
            ?? LabelTemplate.builtIns.first { $0.id == id } ?? .cableFlag
    }

    /// Edits the current template. Built-ins are never changed: the first edit makes a copy in this project.
    private func edit(_ f: (inout LabelTemplate) -> Void) {
        let t = current
        // The id never changes here, even when `f` replaces the whole template.
        func keep(_ x: inout LabelTemplate) { let id = x.id; f(&x); x.id = id }
        if let i = store.project.labelTemplates.firstIndex(where: { $0.id == t.id }) {
            keep(&store.project.labelTemplates[i])
        } else if let i = library.templates.firstIndex(where: { $0.id == t.id }) {
            keep(&library.templates[i])
        } else {
            var copy = t
            copy.id = UUID()
            keep(&copy)
            store.project.labelTemplates.append(copy)
            templateID = copy.id.uuidString
        }
    }

    private var sheet: LabelSheet {
        let t = current
        if sheetChoice == "single" { return .single(w: t.width, h: t.height) }
        return LabelSheet.preset(sheetChoice.isEmpty ? t.sheetID : sheetChoice) ?? (t.sheetID.flatMap(LabelSheet.preset) ?? .single(w: t.width, h: t.height))
    }

    private var filter: Labels.Filter {
        var f = Labels.Filter()
        f.media = media; f.walls = walls; f.copies = copies
        return f
    }

    private var records: [LabelRecord] { Labels.records(store.project, store.report, filter) }

    private func select(_ t: LabelTemplate) {
        templateID = t.id.uuidString
        selected = nil
        media = Set(t.media.isEmpty ? [.cat] : t.media)
        copies = t.copies
        previewIndex = 0
    }

    // MARK: Body

    var body: some View {
        let recs = records
        HStack(spacing: 0) {
            sidebar(recs)
                .frame(width: 290)
            Divider()
            VStack(spacing: 0) {
                HStack {
                    Picker("View", selection: $tab) { ForEach(Tab.allCases, id: \.self) { Text($0.rawValue) } }
                        .pickerStyle(.segmented).labelsHidden().fixedSize()
                    Spacer()
                    if tab == .design { designToolbar }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(.bar)
                Divider()
                if tab == .design {
                    let record = recs.isEmpty ? Labels.sample(store.project) : recs[min(previewIndex, recs.count - 1)]
                    LabelCanvas(template: current, record: record, ink: ink, selected: $selected) { t in edit { $0 = t } }
                        .background(Color(nsColor: .underPageBackgroundColor))
                    Divider()
                    previewBar(recs)
                } else {
                    PDFPreview(data: pdf)
                }
                Divider()
                footer(recs)
            }
            Divider()
            ScrollView {
                if let sid = selected, let i = current.elements.firstIndex(where: { $0.id == sid }) {
                    ElementInspector(element: Binding(get: { current.elements[safe: i] ?? current.elements[0] },
                                                      set: { e in edit { t in if let j = t.elements.firstIndex(where: { $0.id == e.id }) { t.elements[j] = e } } }),
                                     units: store.project.settings.units,
                                     arrange: arrange, remove: { removeSelected() }, duplicate: duplicateSelected)
                } else {
                    TemplateInspector(template: Binding(get: { current }, set: { t in edit { $0 = t } }), units: store.project.settings.units)
                }
            }
            .frame(width: 300)
        }
        .frame(minWidth: 1240, minHeight: 780)
        .onAppear { select(current) }
        .task(id: PreviewKey(t: current, sheet: sheet, start: start, outlines: outlines, ink: inkRaw, recs: recs)) {
            guard tab == .sheet || pdf.isEmpty else { return }
            await regenerate(recs)
        }
        .onChange(of: tab) { _, t in if t == .sheet { Task { await regenerate(records) } } }
    }

    private struct PreviewKey: Equatable { var t: LabelTemplate; var sheet: LabelSheet; var start: Int; var outlines: Bool; var ink: String; var recs: [LabelRecord] }

    private func regenerate(_ recs: [LabelRecord]) async {
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled else { return }
        pdf = LabelRenderer.pdf(current, recs, sheet: sheet, start: start - 1, outlines: true, ink: ink)
    }

    // MARK: Left column

    @ViewBuilder private func sidebar(_ recs: [LabelRecord]) -> some View {
        Form {
            Section {
                ForEach(LabelTemplate.builtIns) { t in templateRow(t) }
            } header: { Text("Built-in") } footer: { Text("Editing a built-in template saves a copy in this project.") }
            if !store.project.labelTemplates.isEmpty {
                Section("This Project") { ForEach(store.project.labelTemplates) { t in templateRow(t) } }
            }
            if !library.templates.isEmpty {
                Section("My Templates") { ForEach(library.templates) { t in templateRow(t) } }
            }
            Section {
                Menu {
                    ForEach(LabelSheet.presets) { s in
                        Button(s.name) {
                            var t = LabelTemplate(name: "New Label", width: s.labelW, height: s.labelH)
                            t.sheetID = s.id
                            var e = LabelElement(.text, 2, 2, s.labelW - 4, s.labelH - 4); e.text = "{port}"; e.fontSize = 18; e.bold = true
                            t.elements = [e]
                            store.project.labelTemplates.append(t); select(t)
                        }
                    }
                } label: { Label("New Blank Template", systemImage: "plus") }
            }
            Section {
                HStack {
                    if let d = store.project.labelLogo, let img = NSImage(data: d) {
                        Image(nsImage: img).resizable().scaledToFit().frame(maxWidth: 120, maxHeight: 40)
                    } else {
                        Text(store.project.titleBlock.company.isEmpty ? "No logo" : store.project.titleBlock.company).bold().foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(store.project.labelLogo == nil ? "Choose…" : "Change…") { chooseLogo() }
                    if store.project.labelLogo != nil {
                        Button { store.project.labelLogo = nil } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.borderless).help("Remove the logo")
                    }
                }
            } header: { Text("Company Logo") } footer: { Text("Shown wherever a template has a Company Logo element. Without a logo, the company name from the title block prints there.") }
            Section("Cables") {
                ForEach(CableMedium.allCases) { m in
                    Toggle(m.rawValue, isOn: Binding(get: { media.contains(m) }, set: { on in if on { media.insert(m) } else { media.remove(m) } }))
                }
                Menu(walls.isEmpty ? "All walls" : "\(walls.count) wall\(walls.count == 1 ? "" : "s")") {
                    Button("All Walls") { walls = [] }
                    Divider()
                    ForEach(store.project.walls) { w in
                        Toggle(w.name, isOn: Binding(get: { walls.contains(w.id) }, set: { on in if on { walls.insert(w.id) } else { walls.remove(w.id) } }))
                    }
                }
                Stepper("Labels per cable: \(copies)", value: $copies, in: 1...6)
            }
            Section {
                Picker("Sheet", selection: $sheetChoice) {
                    Text("Template's sheet").tag("")
                    ForEach(LabelSheet.presets) { Text($0.name).tag($0.id) }
                    Text("Label printer (one per page)").tag("single")
                }
                Picker("Print in", selection: $inkRaw) { ForEach(LabelInk.allCases) { Text($0.rawValue).tag($0.rawValue) } }
                Stepper("Start at label \(start)", value: $start, in: 1...max(1, sheet.perSheet))
                Toggle("Print label outlines", isOn: $outlines)
                let s = sheet, t = current
                if abs(s.labelW - t.width) > 0.6 || abs(s.labelH - t.height) > 0.6 {
                    Label("The template is \(dim(t.width, t.height)); this sheet's labels are \(dim(s.labelW, s.labelH)). It'll be scaled to fit.", systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                }
            } header: { Text("Print") } footer: { Text("Black and White is for thermal label printers: colored areas print white with a black edge and fiber dots show their core numbers. Start at skips labels already used on a part sheet. Outlines help on plain paper; leave them off for label stock.") }
        }
        .formStyle(.grouped)
    }

    private func dim(_ w: Double, _ h: Double) -> String {
        store.project.settings.units == .metric ? String(format: "%.1f × %.1f mm", w, h) : String(format: "%.3g × %.3g″", w / 25.4, h / 25.4)
    }

    private func templateRow(_ t: LabelTemplate) -> some View {
        let on = t.id == current.id
        return Button { select(t) } label: {
            HStack {
                LabelThumb(template: t, record: Labels.sample(store.project)).frame(width: 54, height: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(t.name).foregroundStyle(.primary)
                    Text(dim(t.width, t.height)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if on { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Duplicate") {
                var c = t; c.id = UUID(); c.name += " copy"
                c.elements = c.elements.map { var e = $0; e.id = UUID(); return e }
                store.project.labelTemplates.append(c); select(c)
            }
            if !library.templates.contains(where: { $0.id == t.id }) {
                Button("Save to My Templates") {
                    var c = t; c.id = UUID()
                    library.templates.append(c)
                }
            }
            if store.project.labelTemplates.contains(where: { $0.id == t.id }) {
                Button("Delete", role: .destructive) { store.project.labelTemplates.removeAll { $0.id == t.id }; if on { select(.cableFlag) } }
            }
            if library.templates.contains(where: { $0.id == t.id }) {
                Button("Remove from My Templates", role: .destructive) { library.templates.removeAll { $0.id == t.id }; if on { select(.cableFlag) } }
            }
        }
    }

    // MARK: Design tools

    private var designToolbar: some View {
        HStack(spacing: 8) {
            Menu {
                Button("Text") { add(.text) }
                Button("Rectangle") { add(.rect) }
                Button("Circle") { add(.ellipse) }
                Button("Line") { add(.line) }
                Button("Company Logo") { add(.logo) }
                Button("Image…") { addImage() }
                Divider()
                Menu("Fiber Core Dots") {
                    Button("Two cores") { addCores(2) }
                    Button("Four cores") { addCores(4) }
                }
            } label: { Label("Add", systemImage: "plus") }
                .fixedSize()
            Button { duplicateSelected() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                .disabled(selected == nil).keyboardShortcut("d")
            Button { arrange(1) } label: { Label("Forward", systemImage: "square.2.layers.3d.top.filled") }.disabled(selected == nil)
            Button { arrange(-1) } label: { Label("Backward", systemImage: "square.2.layers.3d.bottom.filled") }.disabled(selected == nil)
            Button { removeSelected() } label: { Label("Delete", systemImage: "trash") }.disabled(selected == nil)
        }
        .labelStyle(.iconOnly)
    }

    private func add(_ shape: LabelShape) {
        let t = current
        var e = LabelElement(shape, t.width * 0.3, t.height * 0.3, t.width * 0.4, t.height * 0.4)
        switch shape {
        case .text: e.text = "{port}"; e.fontSize = 14; e.h = min(8, t.height * 0.4)
        case .rect: e.fill = .port; e.stroke = .black
        case .ellipse: e.w = min(e.w, e.h); e.h = e.w; e.fill = .screen; e.stroke = .black; e.strokeWidth = 0.3
        case .line: e.h = 0; e.stroke = .black; e.strokeWidth = 0.75
        case .logo: e.text = "{company}"; e.bold = true; e.fontSize = 10; e.w = min(18, t.width / 3); e.h = min(8, t.height * 0.4)
        case .image: break
        }
        edit { $0.elements.append(e) }
        selected = e.id
    }

    private func chooseLogo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .pdf, .svg, .heic]
        panel.message = "Choose your company logo. A PNG with a transparent background works best."
        guard panel.runModal() == .OK, let url = panel.url, let data = LabelImage.png(url) else { return }
        store.project.labelLogo = data
    }

    private func addImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .pdf, .svg]
        panel.message = "Choose a logo. PNG with a transparent background works best."
        guard panel.runModal() == .OK, let url = panel.url, let data = LabelImage.png(url) else { return }
        let t = current
        var e = LabelElement(.image, 1, 1, min(18, t.width / 3), t.height - 2)
        e.image = data
        edit { $0.elements.append(e) }
        selected = e.id
    }

    private func addCores(_ n: Int) {
        let t = current
        let d = min(5, t.height / 4)
        var added: [LabelElement] = []
        for i in 0..<n {
            var e = LabelElement(.ellipse, t.width - Double(n - i) * (d + 1) - 1, t.height / 2 - d / 2, d, d)
            e.fill = .fiberCore(i); e.stroke = .black; e.strokeWidth = 0.3
            added.append(e)
        }
        edit { $0.elements += added }
        selected = added.last?.id
    }

    private func duplicateSelected() {
        guard let sid = selected, let e = current.elements.first(where: { $0.id == sid }) else { return }
        var c = e; c.id = UUID(); c.x += 1; c.y += 1
        edit { $0.elements.append(c) }
        selected = c.id
    }

    private func removeSelected() {
        guard let sid = selected else { return }
        edit { $0.elements.removeAll { $0.id == sid } }
        selected = nil
    }

    /// Moves the selected element up (+) or down (−) the stack; ±99 = to front / back.
    private func arrange(_ by: Int) {
        guard let sid = selected else { return }
        edit { t in
            guard let i = t.elements.firstIndex(where: { $0.id == sid }) else { return }
            let e = t.elements.remove(at: i)
            let j = by >= 99 ? t.elements.count : by <= -99 ? 0 : min(max(0, i + by), t.elements.count)
            t.elements.insert(e, at: j)
        }
    }

    private func previewBar(_ recs: [LabelRecord]) -> some View {
        HStack {
            if recs.isEmpty {
                Text("No cables match — showing a sample.").foregroundStyle(.secondary)
            } else {
                Button { previewIndex = max(0, previewIndex - 1) } label: { Image(systemName: "chevron.left") }.disabled(previewIndex == 0)
                Button { previewIndex = min(recs.count - 1, previewIndex + 1) } label: { Image(systemName: "chevron.right") }.disabled(previewIndex >= recs.count - 1)
                let r = recs[min(previewIndex, recs.count - 1)]
                Text("\(r.line.wall) · \(r.line.run)\(r.values["length"].map { $0.isEmpty ? "" : " · " + $0 } ?? "")").monospacedDigit()
                Text("\(min(previewIndex, recs.count - 1) + 1) of \(recs.count)").foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
            Text("Drag to move, corners resize · arrows nudge (⇧ more) · ⌘ while dragging turns off snapping")
                .font(.caption).foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12).padding(.vertical, 6)
    }

    private func footer(_ recs: [LabelRecord]) -> some View {
        let s = sheet, per = max(1, s.perSheet)
        let pages = recs.isEmpty ? 0 : (start - 1 + recs.count + per - 1) / per
        return HStack {
            Text("\(recs.count / max(1, copies)) cables · \(recs.count) labels · \(pages) sheet\(pages == 1 ? "" : "s") of \(s.id == "single" ? "labels" : s.name)")
                .foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            Button { exportCSV(recs) } label: { Label("Export CSV…", systemImage: "tablecells") }
            Button { printLabels(recs) } label: { Label("Print…", systemImage: "printer") }.disabled(recs.isEmpty)
            Button { exportPDF(recs) } label: { Label("Export PDF…", systemImage: "square.and.arrow.up") }
                .keyboardShortcut(.defaultAction).disabled(recs.isEmpty)
        }
        .padding(12)
        .background(.bar)
    }

    // MARK: Output

    private func output(_ recs: [LabelRecord]) -> Data {
        LabelRenderer.pdf(current, recs, sheet: sheet, start: start - 1, outlines: outlines, ink: ink, title: "\(store.project.name) — \(current.name) labels")
    }

    private func exportPDF(_ recs: [LabelRecord]) {
        Exporters.save(output(recs), name: "\(store.project.name) \(current.name) Labels.pdf", type: .pdf)
    }

    private func exportCSV(_ recs: [LabelRecord]) {
        Exporters.save(Data(LabelRenderer.csv(recs).utf8), name: "\(store.project.name) Labels.csv", type: .commaSeparatedText)
    }

    private func printLabels(_ recs: [LabelRecord]) {
        guard let doc = PDFDocument(data: output(recs)) else { return }
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        let s = sheet
        info.paperSize = NSSize(width: s.pageW * LabelRenderer.mm, height: s.pageH * LabelRenderer.mm)
        info.orientation = s.pageW > s.pageH ? .landscape : .portrait
        info.topMargin = 0; info.bottomMargin = 0; info.leftMargin = 0; info.rightMargin = 0
        info.isHorizontallyCentered = false; info.isVerticallyCentered = false
        // Label stock needs actual size: scaling to the printable area would miss every label.
        guard let op = doc.printOperation(for: info, scalingMode: .pageScaleNone, autoRotate: false) else { return }
        op.jobTitle = "\(store.project.name) labels"
        if let w = NSApp.keyWindow { op.runModal(for: w, delegate: nil, didRun: nil, contextInfo: nil) } else { op.run() }
    }
}

// MARK: - Canvas

/// The label at screen size, with selection, drag-to-move and corner handles.
struct LabelCanvas: View {
    let template: LabelTemplate
    let record: LabelRecord
    var ink = LabelInk.color
    @Binding var selected: UUID?
    var commit: (LabelTemplate) -> Void

    @State private var draft: LabelTemplate?
    @State private var drag: DragState?
    @FocusState private var focused: Bool

    private struct DragState { var id: UUID; var handle: Int?; var start: LabelElement }
    private struct Layout { var origin: CGPoint; var s: CGFloat }   // s = points per millimeter on screen

    private func layout(_ size: CGSize, _ t: LabelTemplate) -> Layout {
        let s = max(1, min((size.width - 80) / t.width, (size.height - 80) / t.height))
        return Layout(origin: CGPoint(x: (size.width - t.width * s) / 2, y: (size.height - t.height * s) / 2), s: s)
    }

    var body: some View {
        GeometryReader { geo in
            let t = draft ?? template
            let L = layout(geo.size, t)
            Canvas { ctx, _ in
                let r = CGRect(x: L.origin.x, y: L.origin.y, width: t.width * L.s, height: t.height * L.s)
                ctx.fill(Path(r.offsetBy(dx: 0, dy: 2)), with: .color(.black.opacity(0.25)))
                ctx.withCGContext { cg in LabelRenderer.draw(t, record, in: cg, rect: r, ink: ink) }
                ctx.stroke(Path(r), with: .color(.gray.opacity(0.6)), lineWidth: 0.5)
                if let sid = selected, let e = t.elements.first(where: { $0.id == sid }) {
                    let corners = Self.corners(e, L)
                    var p = Path(); p.addLines(corners); p.closeSubpath()
                    ctx.stroke(p, with: .color(.accentColor), lineWidth: 1.5)
                    for c in corners {
                        let h = CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)
                        ctx.fill(Path(h), with: .color(.white)); ctx.stroke(Path(h), with: .color(.accentColor), lineWidth: 1.5)
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in dragChanged(v, L) }
                .onEnded { _ in
                    if let d = draft, d != template { commit(d) }
                    draft = nil; drag = nil
                })
        }
        .focusable(interactions: .edit)
        .focusEffectDisabled()
        .focused($focused)
        .onMoveCommand { dir in nudge(dir) }
        .onDeleteCommand {
            guard let sid = selected else { return }
            var t = template; t.elements.removeAll { $0.id == sid }; commit(t); selected = nil
        }
    }

    /// The element's corners on screen, after rotation: top-left, top-right, bottom-right, bottom-left.
    private static func corners(_ e: LabelElement, _ L: Layout) -> [CGPoint] {
        let c = CGPoint(x: L.origin.x + (e.x + e.w / 2) * L.s, y: L.origin.y + (e.y + e.h / 2) * L.s)
        let hw = max(e.w, 0.6) * L.s / 2, hh = max(e.h, 0.6) * L.s / 2
        let a = e.rotation * .pi / 180
        return [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)].map { (x, y) in
            CGPoint(x: c.x + x * cos(a) - y * sin(a), y: c.y + x * sin(a) + y * cos(a))
        }
    }

    /// The point in the element's own (unrotated) millimeter frame.
    private static func local(_ p: CGPoint, _ e: LabelElement, _ L: Layout) -> CGPoint {
        let cx = e.x + e.w / 2, cy = e.y + e.h / 2
        let mx = (p.x - L.origin.x) / L.s - cx, my = (p.y - L.origin.y) / L.s - cy
        let a = -e.rotation * .pi / 180
        return CGPoint(x: cx + mx * cos(a) - my * sin(a), y: cy + mx * sin(a) + my * cos(a))
    }

    private func dragChanged(_ v: DragGesture.Value, _ L: Layout) {
        if !focused { focused = true }
        var t = draft ?? template
        if drag == nil {
            // Corner of the selected element first, then the topmost element under the pointer.
            if let sid = selected, let e = t.elements.first(where: { $0.id == sid }),
               let h = Self.corners(e, L).firstIndex(where: { hypot($0.x - v.startLocation.x, $0.y - v.startLocation.y) < 8 }) {
                drag = DragState(id: sid, handle: h, start: e)
            } else if let e = t.elements.reversed().first(where: { e in
                let p = Self.local(v.startLocation, e, L), pad = 0.8
                return p.x >= e.x - pad && p.x <= e.x + e.w + pad && p.y >= e.y - pad && p.y <= e.y + e.h + pad
            }) {
                selected = e.id
                drag = DragState(id: e.id, handle: nil, start: e)
            } else {
                selected = nil
                return
            }
        }
        guard let d = drag, let i = t.elements.firstIndex(where: { $0.id == d.id }) else { return }
        // A click only selects: nothing moves (or snaps) until the pointer does.
        guard hypot(v.translation.width, v.translation.height) > 1.5 else { return }
        let free = NSEvent.modifierFlags.contains(.command)
        func snap(_ x: Double) -> Double { free ? x : (x * 2).rounded() / 2 }
        var e = d.start
        let dx = v.translation.width / L.s, dy = v.translation.height / L.s
        if let h = d.handle {
            // Resize in the element's own axes, keeping the opposite corner where it is.
            let a = -e.rotation * .pi / 180
            let lx = dx * cos(a) - dy * sin(a), ly = dx * sin(a) + dy * cos(a)
            let minSize = e.shape == .line ? 0.0 : 1.0
            if h == 0 || h == 3 { let nw = max(minSize, snap(e.w - lx)); e.x += e.w - nw; e.w = nw } else { e.w = max(minSize, snap(e.w + lx)) }
            if h == 0 || h == 1 { let nh = max(minSize, snap(e.h - ly)); e.y += e.h - nh; e.h = nh } else { e.h = max(minSize, snap(e.h + ly)) }
            if e.shape == .ellipse, NSEvent.modifierFlags.contains(.shift) { let m = max(e.w, e.h); e.w = m; e.h = m }
        } else {
            e.x = snap(d.start.x + dx); e.y = snap(d.start.y + dy)
        }
        t.elements[i] = e
        draft = t
    }

    private func nudge(_ dir: MoveCommandDirection) {
        guard let sid = selected, let i = template.elements.firstIndex(where: { $0.id == sid }) else { return }
        let step = NSEvent.modifierFlags.contains(.shift) ? 2.0 : 0.25
        var t = template
        switch dir {
        case .left: t.elements[i].x -= step
        case .right: t.elements[i].x += step
        case .up: t.elements[i].y -= step
        case .down: t.elements[i].y += step
        @unknown default: return
        }
        commit(t)
    }
}

/// A small rendering of a template, for the list.
struct LabelThumb: View {
    let template: LabelTemplate
    let record: LabelRecord
    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width / template.width, size.height / template.height)
            let r = CGRect(x: (size.width - template.width * k) / 2, y: (size.height - template.height * k) / 2, width: template.width * k, height: template.height * k)
            ctx.withCGContext { cg in LabelRenderer.draw(template, record, in: cg, rect: r) }
            ctx.stroke(Path(r), with: .color(.gray.opacity(0.5)), lineWidth: 0.5)
        }
    }
}

enum LabelImage {
    /// Reads any image file as PNG, capped at 1200 px so projects stay small.
    static func png(_ url: URL) -> Data? {
        guard let img = NSImage(contentsOf: url) else { return nil }
        let maxSide: CGFloat = 1200
        let k = min(1, maxSide / max(img.size.width, img.size.height, 1))
        let w = Int(max(1, img.size.width * k * 2)), h = Int(max(1, img.size.height * k * 2))
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: min(w, 2400), pixelsHigh: min(h, 2400), bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        img.draw(in: NSRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh))
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}

// MARK: - Inspectors

/// Millimeters or inches, following the project's units.
private struct LabelLength {
    let units: UnitSystem
    var k: Double { units == .metric ? 1 : 25.4 }
    var name: String { units == .metric ? "mm" : "in" }
    func binding(_ b: Binding<Double>) -> Binding<Double> { Binding(get: { b.wrappedValue / k }, set: { b.wrappedValue = $0 * k }) }
}

struct TemplateInspector: View {
    @Binding var template: LabelTemplate
    let units: UnitSystem

    var body: some View {
        let L = LabelLength(units: units)
        Form {
            Section {
                TextField("Name", text: $template.name)
                NumberField(label: "Width", value: L.binding($template.width), unit: L.name)
                NumberField(label: "Height", value: L.binding($template.height), unit: L.name)
                LabelColorPicker(title: "Background", color: $template.background)
                Stepper("Labels per cable: \(template.copies)", value: $template.copies, in: 1...6)
                Picker("Designed for", selection: Binding(get: { template.sheetID ?? "" }, set: { template.sheetID = $0.isEmpty ? nil : $0 })) {
                    Text("Label printer").tag("")
                    ForEach(LabelSheet.presets) { Text($0.name).tag($0.id) }
                }
                if let s = LabelSheet.preset(template.sheetID), abs(s.labelW - template.width) > 0.3 || abs(s.labelH - template.height) > 0.3 {
                    Button("Scale to \(s.name.components(separatedBy: " — ").first ?? "Sheet") Size") { scale(to: s) }
                }
            } header: { Text("Template") } footer: { Text("Click an element on the label to edit it. Text can use fields like {port}, {wall} and {length}; colors can follow the screen, port, distro, phase or fiber core.") }
            Section("Prints by default") {
                ForEach(CableMedium.allCases) { m in
                    Toggle(m.rawValue, isOn: Binding(get: { template.media.contains(m) }, set: { on in
                        if on { template.media.append(m) } else { template.media.removeAll { $0 == m } }
                    }))
                }
            }
            Section("Elements") {
                ForEach(template.elements.reversed()) { e in
                    HStack {
                        Image(systemName: icon(e.shape)).frame(width: 18)
                        Text(e.shape == .text ? (e.text.isEmpty ? "Text" : e.text) : e.shape.title).lineLimit(1)
                        Spacer()
                        Text(e.fill == .none ? "" : e.fill.title).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func icon(_ s: LabelShape) -> String {
        switch s { case .text: "textformat"; case .rect: "rectangle"; case .ellipse: "circle"; case .image: "photo"; case .line: "line.diagonal"; case .logo: "seal" }
    }

    private func scale(to s: LabelSheet) {
        let kx = s.labelW / template.width, ky = s.labelH / template.height, kf = min(kx, ky)
        template.elements = template.elements.map { e in
            var e = e
            e.x *= kx; e.w *= kx; e.y *= ky; e.h *= ky; e.fontSize *= kf; e.radius *= kf
            return e
        }
        template.width = s.labelW; template.height = s.labelH
    }
}

struct ElementInspector: View {
    @Binding var element: LabelElement
    let units: UnitSystem
    var arrange: (Int) -> Void
    var remove: () -> Void
    var duplicate: () -> Void

    var body: some View {
        let L = LabelLength(units: units)
        Form {
            if element.shape == .text {
                Section {
                    TextField("Text", text: $element.text, axis: .vertical).lineLimit(1...3)
                    Menu("Insert Field") {
                        ForEach(Labels.fields, id: \.token) { f in
                            Button(f.title) { element.text += "{\(f.token)}" }
                        }
                    }
                    NumberField(label: "Size", value: $element.fontSize, unit: "pt")
                    Toggle("Bold", isOn: $element.bold)
                    Toggle("Monospaced", isOn: $element.mono)
                    Toggle("Shrink to fit", isOn: $element.shrink)
                    Picker("Align", selection: $element.align) {
                        Image(systemName: "text.alignleft").tag(LabelAlign.left)
                        Image(systemName: "text.aligncenter").tag(LabelAlign.center)
                        Image(systemName: "text.alignright").tag(LabelAlign.right)
                    }
                    .pickerStyle(.segmented)
                    LabelColorPicker(title: "Text color", color: $element.textColor, allowContrast: true)
                    LabelColorPicker(title: "Fill", color: $element.fill)
                } header: { Text("Text") }
            } else if element.shape == .logo {
                Section {
                    TextField("Without a logo", text: $element.text, prompt: Text("{company}"))
                    NumberField(label: "Size", value: $element.fontSize, unit: "pt")
                    Toggle("Bold", isOn: $element.bold)
                    Picker("Align", selection: $element.align) {
                        Image(systemName: "text.alignleft").tag(LabelAlign.left)
                        Image(systemName: "text.aligncenter").tag(LabelAlign.center)
                        Image(systemName: "text.alignright").tag(LabelAlign.right)
                    }
                    .pickerStyle(.segmented)
                } header: { Text("Company Logo") } footer: { Text("Prints the project's logo, set on the left under Company Logo. Without one, this text prints instead.") }
            } else if element.shape == .image {
                Section("Image") {
                    Button("Choose Image…") {
                        let panel = NSOpenPanel()
                        panel.allowedContentTypes = [.png, .jpeg, .tiff, .pdf, .svg]
                        if panel.runModal() == .OK, let url = panel.url, let d = LabelImage.png(url) { element.image = d }
                    }
                }
            } else {
                Section(element.shape.title) {
                    if element.shape != .line { LabelColorPicker(title: "Fill", color: $element.fill) }
                    LabelColorPicker(title: element.shape == .line ? "Color" : "Outline", color: $element.stroke)
                    NumberField(label: element.shape == .line ? "Weight" : "Outline width", value: $element.strokeWidth, unit: "pt")
                    if element.shape == .rect { NumberField(label: "Corner radius", value: L.binding($element.radius), unit: L.name) }
                }
            }
            Section("Position") {
                NumberField(label: "X", value: L.binding($element.x), unit: L.name)
                NumberField(label: "Y", value: L.binding($element.y), unit: L.name)
                NumberField(label: "Width", value: L.binding($element.w), unit: L.name)
                NumberField(label: "Height", value: L.binding($element.h), unit: L.name)
                Picker("Rotation", selection: $element.rotation) {
                    Text("0°").tag(0.0); Text("90°").tag(90.0); Text("180°").tag(180.0); Text("−90°").tag(-90.0)
                    if ![0.0, 90, 180, -90].contains(element.rotation) { Text(fmt(element.rotation) + "°").tag(element.rotation) }
                }
            }
            Section("Arrange") {
                HStack {
                    Button("To Front") { arrange(99) }
                    Button("Forward") { arrange(1) }
                    Button("Backward") { arrange(-1) }
                    Button("To Back") { arrange(-99) }
                }
                HStack {
                    Button("Duplicate", action: duplicate)
                    Button("Delete", role: .destructive, action: remove)
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Picks where a color comes from: a fixed color or something on the cable.
struct LabelColorPicker: View {
    let title: String
    @Binding var color: LabelColor
    var allowContrast = false

    private var key: String {
        switch color {
        case .none: "none"; case .fixed: "fixed"; case .screen: "screen"; case .screen2: "screen2"; case .port: "port"
        case .source: "source"; case .phase: "phase"; case .fiberCore(let n): "core\(n)"; case .contrast: "contrast"
        }
    }

    var body: some View {
        LabeledContent(title) {
            HStack {
                Picker(title, selection: Binding(get: { key }, set: { k in
                    switch k {
                    case "none": color = .none
                    case "fixed": if case .fixed = color {} else { color = .black }
                    case "screen": color = .screen
                    case "screen2": color = .screen2
                    case "port": color = .port
                    case "source": color = .source
                    case "phase": color = .phase
                    case "contrast": color = .contrast
                    default: if k.hasPrefix("core"), let n = Int(k.dropFirst(4)) { color = .fiberCore(n) }
                    }
                })) {
                    if allowContrast { Text("Auto (black or white)").tag("contrast") } else { Text("None").tag("none") }
                    Text("Fixed color").tag("fixed")
                    Divider()
                    Text("Screen color").tag("screen")
                    Text("Screen color 2").tag("screen2")
                    Text("Port / circuit color").tag("port")
                    Text("Distro color").tag("source")
                    Text("Phase color").tag("phase")
                    Divider()
                    ForEach(0..<4, id: \.self) { n in Text("Fiber core \(n + 1)").tag("core\(n)") }
                }
                .labelsHidden()
                if case .fixed(let hex) = color {
                    ColorPicker(title, selection: Binding(get: { Color(hex: hex) }, set: { color = .fixed($0.hex) }), supportsOpacity: false)
                        .labelsHidden()
                }
            }
        }
    }
}
