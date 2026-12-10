import SwiftUI
import WallKit

extension ProjectStore {
    func wallBinding(_ id: UUID) -> Binding<Wall>? {
        guard let w = project.walls.first(where: { $0.id == id }) else { return nil }
        return Binding(get: { self.project.walls.first { $0.id == id } ?? w },
                       set: { v in if let i = self.project.wallIndex(id) { self.project.walls[i] = v } })
    }
    func processorBinding(_ id: UUID) -> Binding<Processor>? {
        guard let x = project.processors.first(where: { $0.id == id }) else { return nil }
        return Binding(get: { self.project.processors.first { $0.id == id } ?? x },
                       set: { v in if let i = self.project.processorIndex(id) { self.project.processors[i] = v } })
    }
    func serverBinding(_ id: UUID) -> Binding<MediaServer>? {
        guard let x = project.servers.first(where: { $0.id == id }) else { return nil }
        return Binding(get: { self.project.servers.first { $0.id == id } ?? x },
                       set: { v in if let i = self.project.serverIndex(id) { self.project.servers[i] = v } })
    }
    func processorProfileBinding(_ id: UUID) -> Binding<ProcessorProfile>? {
        guard let x = project.processorProfiles.first(where: { $0.id == id }) else { return nil }
        return Binding(get: { self.project.processorProfiles.first { $0.id == id } ?? x },
                       set: { self.updateProcessorProfile($0) })
    }
    func panelTypeBinding(_ id: UUID) -> Binding<PanelType>? {
        guard let x = project.panelTypes.first(where: { $0.id == id }) else { return nil }
        return Binding(get: { self.project.panelTypes.first { $0.id == id } ?? x },
                       set: { v in if let i = self.project.panelTypeIndex(id) { self.project.panelTypes[i] = v } })
    }
}

struct InspectorView: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var selection: Selection?

    var body: some View {
        Group {
            switch selection ?? .project {
            case .project: ProjectInspector()
            case .wall(let id):
                if let b = store.wallBinding(id) { WallInspector(wall: b, selection: $selection) } else { ProjectInspector() }
            case .processor(let id):
                if let b = store.processorBinding(id) { ProcessorInspector(proc: b, selection: $selection) } else { ProjectInspector() }
            case .server(let id):
                if let b = store.serverBinding(id) { ServerInspector(server: b, selection: $selection) } else { ProjectInspector() }
            case .panelType(let id):
                if let b = store.panelTypeBinding(id) { PanelTypeInspector(type: b, selection: $selection) } else { ProjectInspector() }
            case .processorProfile(let id):
                if let b = store.processorProfileBinding(id) { ProcessorProfileInspector(profile: b, selection: $selection) } else { ProjectInspector() }
            case .equipment(let id):
                if store.placedItem(id) != nil { EquipmentInspector(id: id, selection: $selection) } else { ProjectInspector() }
            }
        }
        .formStyle(.grouped)
    }
}

/// Right-aligned numeric field with a unit suffix.
struct NumberField<V: BinaryFloatingPoint>: View {
    let label: String
    @Binding var value: V
    var unit = ""
    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 4) {
                CommitField(label: label, value: Binding(get: { Double(value) }, set: { value = V($0) }))
                    .labelsHidden().multilineTextAlignment(.trailing).frame(maxWidth: 90)
                if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
            }
        }
    }
}

/// Number entry that only commits on Return or when the field loses focus, so partial input
/// like "4." or "-" isn't parsed and reformatted while you type.
struct CommitField: View {
    let label: String
    @Binding var value: Double
    var integer = false
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(label, text: $text)
            .focused($focused)
            .onSubmit(commit)
            .onExitCommand { text = format(value); focused = false }
            .onChange(of: focused) { _, f in if !f { commit() } }
            // Follow outside changes (steppers, undo, drags) unless there's an unsaved edit in progress.
            .onChange(of: value) { old, v in if !focused || text == format(old) { text = format(v) } }
            .onAppear { text = format(value) }
    }

    private func commit() {
        let cleaned = text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
        if let v = Double(cleaned), v.isFinite, v != value { value = v }
        text = format(value)
    }

    private func format(_ v: Double) -> String { integer ? String(Int(v.rounded())) : fmt((v * 1000).rounded() / 1000) }
}

/// A weight entered in pounds or kilograms, by the project's units. Stored in kilograms.
struct WeightField: View {
    @EnvironmentObject private var store: ProjectStore
    let label: String
    @Binding var kg: Double
    var body: some View {
        let lb = store.project.settings.units == .imperial
        NumberField(label: label, value: Binding(get: { lb ? (kg * lbPerKg * 100).rounded() / 100 : kg }, set: { kg = lb ? $0 / lbPerKg : $0 }), unit: lb ? "lb" : "kg")
    }
}

/// A distance entered in feet or meters, by the project's units. Stored in meters.
struct DistanceField: View {
    @EnvironmentObject private var store: ProjectStore
    let label: String
    @Binding var meters: Double
    var body: some View {
        let u = CableLengths.unit(store.project.settings.units)
        NumberField(label: label, value: Binding(get: { (meters / u * 100).rounded() / 100 }, set: { meters = $0 * u }), unit: u == 1 ? "m" : "ft")
    }
}

struct IntField: View {
    let label: String
    @Binding var value: Int
    var unit = ""
    var range: ClosedRange<Int> = 0...1_000_000
    var stepper = false
    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 4) {
                CommitField(label: label, value: Binding(get: { Double(value) }, set: { value = min(max(Int($0.rounded()), range.lowerBound), range.upperBound) }), integer: true)
                    .labelsHidden().multilineTextAlignment(.trailing).frame(maxWidth: 80).monospacedDigit()
                if stepper { Stepper(label, value: $value, in: range).labelsHidden() }
                if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
            }
        }
    }
}

// MARK: - Project

struct ProjectInspector: View {
    @EnvironmentObject private var store: ProjectStore

    var body: some View {
        let t = store.report.totals
        Form {
            Section("Project") {
                TextField("Name", text: $store.project.name)
                TextField("Client", text: $store.project.client)
                TextField("Venue", text: $store.project.venue)
                TextField("Drawn by", text: $store.project.designer)
            }
            Section {
                Picker("Frame rate", selection: $store.project.settings.frameRate) {
                    ForEach(frameRates, id: \.self) { Text("\(fmt($0)) Hz").tag($0) }
                }
                Picker("Bit depth", selection: $store.project.settings.bitDepth) {
                    Text("8-bit").tag(8); Text("10-bit").tag(10); Text("12-bit").tag(12)
                }
            } header: { Text("Signal") } footer: { Text("Port capacity scales with frame rate; Novastar halves above 8-bit.") }
            Section("Power") {
                Picker("Circuits", selection: $store.project.settings.voltage) {
                    ForEach(CircuitVoltage.allCases) { Text($0.label).tag($0) }
                }
                Picker("Breaker", selection: $store.project.settings.breakerAmps) {
                    ForEach([15.0, 16, 20, 30, 32], id: \.self) { Text("\(Int($0)) A").tag($0) }
                }
                Picker("Load limit", selection: $store.project.settings.derate) {
                    Text("80% (continuous)").tag(0.8); Text("100%").tag(1.0)
                }
                Toggle("Three-phase distro (balance legs)", isOn: $store.project.settings.threePhase)
                Toggle("Socapex multicable (6 circuits each)", isOn: Binding(get: { store.project.settings.socapex ?? false }, set: { store.project.settings.socapex = $0 ? true : nil }))
                Picker("Units", selection: $store.project.settings.units) {
                    Text("Feet / pounds").tag(UnitSystem.imperial); Text("Meters / kilograms").tag(UnitSystem.metric)
                }
            }
            CableLengthSettings()
            Section("Totals") {
                LabeledContent("Panels", value: t.panels.formatted())
                LabeledContent("Pixels", value: F.mp(t.pixels))
                LabeledContent("Weight", value: F.weight(t.kg, store.project.settings.units))
                LabeledContent("Power max / typical", value: "\(F.kw(t.wMax)) / \(F.kw(t.wAvg))")
                LabeledContent("Heat (typical)", value: "\(Int(t.btuPerHour).formatted()) BTU/h")
                LabeledContent("Data runs", value: "\(t.dataRuns)")
                LabeledContent("Circuits", value: "\(t.circuits) × \(Int(store.project.settings.breakerAmps)) A")
            }
            Section("Amps — max / typical") {
                ForEach(Service.allCases) { s in
                    LabeledContent(s.rawValue, value: "\(F.amps(Analysis.amps(t.wMax, s))) / \(F.amps(Analysis.amps(t.wAvg, s)))")
                }
            }
            if store.project.settings.threePhase {
                Section {
                    ForEach(["L1", "L2", "L3"], id: \.self) { l in LabeledContent(l, value: F.amps(t.lineAmps[l] ?? 0)) }
                } header: { Text("Phase balance (max)") } footer: {
                    Text(t.feeder208.map { "Suggested 208Y/120 3Φ feeder: \($0) A (80% continuous)." } ?? "Over 1200 A — split across services.")
                }
            }
            Section { Text("Catalog specs are typical figures. Verify panel and processor specs against current manufacturer data before deployment.").font(.caption).foregroundStyle(.secondary) }
        }
        .monospacedDigit()
    }
}

// MARK: - Wall

struct WallInspector: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var wall: Wall
    @Binding var selection: Selection?
    @State private var radius = 10.0
    @State private var colAnglesText = ""
    @State private var rowAnglesText = ""

    var body: some View {
        let p = store.project, wr = store.report.walls[wall.id], units = p.settings.units
        let spec = p.panelType(wall.panelTypeID)?.spec
        Form {
            Section {
                TextField("Name", text: $wall.name)
                TextField("Label code", text: $wall.code, prompt: Text(wall.labelCode))
                ColorPicker("Color", selection: Binding(get: { Color(hex: wall.colorHex) }, set: { wall.colorHex = $0.hex }), supportsOpacity: false)
                LabeledContent("Second color") {
                    HStack {
                        if wall.colorHex2 != nil {
                            ColorPicker("Second color", selection: Binding(get: { Color(hex: wall.colorHex2 ?? wall.colorHex) }, set: { wall.colorHex2 = $0.hex }), supportsOpacity: false)
                                .labelsHidden()
                            Button { wall.colorHex2 = nil } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.borderless).help("Use one color")
                        } else {
                            Button("Add") { wall.colorHex2 = "9AA0A6" }.help("For labels on big shows that run out of single colors")
                        }
                    }
                }
                Picker("Panel", selection: $wall.panelTypeID) {
                    ForEach(p.panelTypes) { Text($0.title).tag(Optional($0.id)) }
                }
                IntField(label: "Columns", value: $wall.cols, range: 1...400, stepper: true)
                IntField(label: "Rows", value: $wall.rows, range: 1...200, stepper: true)
                Picker("Rigging", selection: $wall.rigging) { ForEach(Rigging.allCases) { Text($0.label).tag($0) } }
                WeightField(label: "Extra per panel", kg: $wall.extraKgPerPanel)
            } header: { Text("Wall") } footer: { Text("Extra weight covers frames, bumpers and curve blocks. Rigging sets where auto-wiring starts.") }

            Section {
                ForEach(Binding(get: { wall.rigItems }, set: { wall.rigHardware = $0.isEmpty ? nil : $0 })) { $item in
                    RigItemRow(item: $item, wall: wall) {
                        let rest = wall.rigItems.filter { $0.id != item.id }
                        wall.rigHardware = rest.isEmpty ? nil : rest
                    }
                }
                Button {
                    // Start from the last piece used anywhere in the project, since most shows reuse one system.
                    let last = (wall.rigItems + store.project.walls.flatMap(\.rigItems)).last
                    var it = RigItem(name: last?.name ?? (wall.rigging == .flown ? "Flying bumper" : "Ground stack base"),
                                     every: last?.every ?? 2, perPoint: last?.perPoint ?? 1, kg: last?.kg ?? 0)
                    it.id = UUID()
                    wall.rigHardware = wall.rigItems + [it]
                } label: { Label("Add Rigging Hardware", systemImage: "plus") }
            } header: { Text("Rigging Hardware") } footer: {
                Text(wall.rigging == .flown ? "Hangs from the top row. Counts go in the parts list, and attach points show on the Structure drawings."
                                            : "Sits under the bottom row. Counts go in the parts list, and attach points show on the Structure drawings.")
            }

            if let wr {
                Section("Summary") {
                    LabeledContent("Size", value: "\(F.length(wr.widthM, units)) × \(F.length(wr.heightM, units))")
                    LabeledContent("Resolution", value: "\(wr.resW) × \(wr.resH)")
                    LabeledContent("Panels", value: "\(wr.panelCount)\(wall.disabled.isEmpty ? "" : " (\(wall.disabled.count) removed)")")
                    LabeledContent("Weight", value: F.weight(wr.kg, store.project.settings.units) + (wall.rigKg > 0 ? " (\(F.weight(wall.rigKg, store.project.settings.units)) rigging)" : ""))
                    LabeledContent("Power max / typical", value: "\(F.kw(wr.wMax)) / \(F.kw(wr.wAvg))")
                    LabeledContent("Data", value: "\(wr.dataRuns.count) ports · ≤\(wr.dataCap) per port")
                    LabeledContent("Power", value: "\(wr.powerRuns.count) circuits · ≤\(wr.powerCap) per circuit" + (wr.fer > 1 ? " · \(wr.fer)-fer, ≤\(wr.legCap)/chain" : ""))
                }
                .monospacedDigit()
            }

            processorSections(p)

            Section {
                Toggle("Include in comp", isOn: Binding(get: { wall.comp?.hidden != true }, set: { show in
                    let r = Comp.rects(store.project, store.report).first { $0.wallID == wall.id }
                    wall.comp = CompPlacement(x: wall.comp?.x ?? r?.x ?? 0, y: wall.comp?.y ?? r?.y ?? 0, hidden: !show)
                }))
                if wall.comp?.hidden != true {
                    let r = Comp.rects(store.project, store.report).first { $0.wallID == wall.id }
                    IntField(label: "Comp X", value: Binding(get: { r?.x ?? 0 }, set: { wall.comp = CompPlacement(x: $0, y: r?.y ?? 0) }), unit: "px")
                    IntField(label: "Comp Y", value: Binding(get: { r?.y ?? 0 }, set: { wall.comp = CompPlacement(x: r?.x ?? 0, y: $0) }), unit: "px")
                }
            } header: { Text("Content Comp") } footer: { Text(wall.comp == nil ? "Placed by the stage layout. Drag it in the Comp view to pin it." : "") }

            Section {
                Picker("Attach to", selection: Binding(get: { wall.attach?.wallID }, set: { id in
                    wall.attach = id.map { Attachment(wallID: $0, edge: wall.attach?.edge ?? .right, angle: wall.attach?.angle ?? 90) }
                })) {
                    Text("Free standing").tag(UUID?.none)
                    ForEach(p.walls.filter { $0.id != wall.id }) { Text($0.name).tag(Optional($0.id)) }
                }
                if let a = wall.attach {
                    Picker("Edge", selection: Binding(get: { a.edge }, set: { wall.attach?.edge = $0 })) {
                        ForEach(AttachEdge.allCases) { Text($0.label).tag($0) }
                    }
                    NumberField(label: a.edge == .top ? "Tilt" : "Corner angle", value: Binding(get: { a.angle }, set: { wall.attach?.angle = $0 }), unit: "°")
                    NumberField(label: a.edge == .top ? "Column offset" : "Height offset", value: Binding(get: { a.offset }, set: { wall.attach?.offset = $0 }), unit: a.edge == .top ? "cols" : "m")
                } else {
                    DistanceField(label: "Across (X)", meters: $wall.position.x)
                    DistanceField(label: "Height (Y)", meters: $wall.position.y)
                    DistanceField(label: "Downstage (Z)", meters: $wall.position.z)
                    NumberField(label: "Yaw", value: $wall.yaw, unit: "°")
                    NumberField(label: "Pitch", value: $wall.pitch, unit: "°")
                    NumberField(label: "Roll", value: $wall.roll, unit: "°")
                }
            } header: { Text("Placement") } footer: {
                if let a = wall.attach {
                    Text(a.edge == .top ? "Headers follow the parent wall's curve. Tilt + leans toward the audience." : "Corner + is concave (inside), − convex (outside); 90° is a square corner.")
                } else {
                    Text("Measured from the 0, 0, 0 mark on the 3D floor to the wall's bottom-left front corner, as seen from the audience (the yellow dot when it's selected). + X is to the audience's right, + Z is toward the audience.")
                }
            }

            Section {
                let uniform = wall.colAngles.first.flatMap { f in wall.colAngles.allSatisfy { $0 == f } ? f : nil }
                LabeledContent("All column hinges") {
                    HStack {
                        Menu(uniform.map { "\(fmt($0))°" } ?? "Mixed") {
                            ForEach(anglePresets.filter { abs($0) < 90 }, id: \.self) { a in Button("\(a > 0 ? "+" : "")\(fmt(a))°") { wall.colAngles = wall.colAngles.map { _ in a } } }
                        }
                        .fixedSize()
                    }
                }
                if let spec, let u = uniform, u != 0 {
                    LabeledContent("Radius", value: F.length(Geometry.radius(forAngle: u, panelWidth: spec.size.w), units))
                }
                LabeledContent("Curve to radius") {
                    HStack(spacing: 4) {
                        CommitField(label: "Radius", value: $radius).labelsHidden().multilineTextAlignment(.trailing).frame(maxWidth: 60)
                        Text(units == .metric ? "m" : "ft").foregroundStyle(.secondary)
                        Button("Apply") {
                            if let spec, radius > 0 {
                                let a = (Geometry.angle(forRadius: radius * CableLengths.unit(units), panelWidth: spec.size.w) * 100).rounded() / 100
                                wall.colAngles = wall.colAngles.map { _ in a }
                            }
                        }
                    }
                }
                LabeledContent("Column hinges") {
                    TextField("Column hinges", text: $colAnglesText, prompt: Text("0, 5, 5…"))
                        .labelsHidden()
                        .onSubmit { wall.colAngles = parse(colAnglesText, wall.cols - 1) }
                }
                LabeledContent("Row hinges") {
                    TextField("Row hinges", text: $rowAnglesText, prompt: Text("0, 0, 10…"))
                        .labelsHidden()
                        .onSubmit { wall.rowAngles = parse(rowAnglesText, wall.rows - 1) }
                }
                HStack {
                    Button("Flip Concave/Convex") { wall.colAngles = wall.colAngles.map { -$0 } }
                    Button("Flatten") { wall.colAngles = wall.colAngles.map { _ in 0 }; wall.rowAngles = wall.rowAngles.map { _ in 0 } }
                    Button("Restore Panels") { wall.disabled = [] }.disabled(wall.disabled.isEmpty)
                }
            } header: { Text("Curves & Hinges") } footer: {
                Text("Column hinges: + concave, − convex. Row hinges: + tilts upper rows toward the audience. In the 2D map's Structure layer, click any angle tag to set one hinge (curve blocks).")
            }
            .onAppear(perform: syncAngleText)
            .onChange(of: wall.colAngles) { _, _ in syncAngleText() }
            .onChange(of: wall.rowAngles) { _, _ in syncAngleText() }

            Section("Build") {
                Button("Add Header on Top") { selection = store.addAttached(to: wall.id, edge: .top).map { .wall($0) } }
                Button("Add Right Wing (90°)") { selection = store.addAttached(to: wall.id, edge: .right).map { .wall($0) } }
                Button("Add Left Wing (90°)") { selection = store.addAttached(to: wall.id, edge: .left).map { .wall($0) } }
                Button("Duplicate Wall") { selection = store.duplicateWall(wall.id).map { .wall($0) } }
                Button("Delete Wall", role: .destructive) { let id = wall.id; selection = .project; store.deleteWall(id) }
            }
        }
    }

    private func syncAngleText() {
        colAnglesText = wall.colAngles.map(fmt).joined(separator: ", ")
        rowAnglesText = wall.rowAngles.map(fmt).joined(separator: ", ")
    }

    private func parse(_ s: String, _ n: Int) -> [Double] {
        var a = s.split(whereSeparator: { $0 == "," || $0 == " " }).compactMap { Double($0) }
        while a.count < max(0, n) { a.append(a.last ?? 0) }
        return Array(a.prefix(max(0, n)))
    }

    // MARK: Processors (the wall's own, plus zones driven by others)

    @ViewBuilder
    private func processorSections(_ p: LEDProject) -> some View {
        let feeds = wall.feeds
        let multi = feeds.count > 1
        Section {
            processorPicker(multi ? "Main processor" : "Processor", Binding(get: { wall.processorID }, set: { wall.setMainProcessor($0) }), place: wall.id)
            if !(multi && feeds[0].isEmpty) {
                IntField(label: "Canvas X", value: $wall.canvasX, unit: "px")
                IntField(label: "Canvas Y", value: $wall.canvasY, unit: "px")
            }
            if multi { feedSummary(feeds[0]) }
            Menu {
                Section("Left / Right") {
                    ForEach(2...4, id: \.self) { n in Button("\(n) Processors") { store.splitWall(wall.id, into: n, axis: .columns) } }
                }
                Section("Top / Bottom") {
                    ForEach(2...3, id: \.self) { n in Button("\(n) Processors") { store.splitWall(wall.id, into: n, axis: .rows) } }
                }
                Section("Inside One Canvas") {
                    ForEach(2...4, id: \.self) { n in Button("\(n) Pieces Left / Right") { store.splitWall(wall.id, into: n, axis: .columns, sameProcessor: true) } }
                    ForEach(2...3, id: \.self) { n in Button("\(n) Pieces Top / Bottom") { store.splitWall(wall.id, into: n, axis: .rows, sameProcessor: true) } }
                }
                if multi {
                    Divider()
                    Button("All Panels Back to Main Processor") { store.splitWall(wall.id, into: 1, axis: .columns) }
                }
            } label: { Label(multi ? "Quick Split (replaces zones)" : "Split Wall", systemImage: "rectangle.split.2x1") }
            .disabled(wall.cols < 2 && wall.rows < 2)
        } header: { Text(multi ? "Data — \(feeds[0].tag) Main" : "Data") } footer: {
            Text("To give any panels or data runs to another processor or distro, paint them in the 2D Map's Processors layer, or right-click a run.")
        }
        if multi {
            ForEach(feeds.dropFirst(), id: \.index) { f in zoneSection(f) }
        }
    }

    @ViewBuilder
    private func zoneSection(_ f: Feed) -> some View {
        if let zid = f.zoneID {
            Section {
                processorPicker("Processor", zoneBinding(zid, \.processorID, nil), place: zid)
                IntField(label: "Canvas X", value: zoneBinding(zid, \.canvasX, 0), unit: "px")
                IntField(label: "Canvas Y", value: zoneBinding(zid, \.canvasY, 0), unit: "px")
                feedSummary(f)
                Button(role: .destructive) { store.assign(f.cells, wall: wall.id, to: wall.processorID) } label: {
                    Label(f.processorID == wall.processorID ? "Merge Back Into \(wall.feeds[0].tag)" : "Return to Main Processor", systemImage: "arrow.uturn.backward")
                }
            } header: { Text("\(f.tag) · \(store.project.processors.first { $0.id == f.processorID }?.name ?? "No processor")") }
        }
    }

    private func feedSummary(_ f: Feed) -> some View {
        let caps = store.report.walls[wall.id]?.dataCaps ?? []
        let runs = store.report.walls[wall.id]?.dataRuns.filter { $0.feed == f.index } ?? []
        let panels = f.cells.filter(wall.isEnabled).count
        return Group {
            LabeledContent("Panels", value: f.isEmpty ? "None" : "\(panels) · C\(f.cols.lowerBound + 1)–\(f.cols.upperBound) R\(f.rows.lowerBound + 1)–\(f.rows.upperBound)")
            LabeledContent("Ports", value: runs.isEmpty ? "—" : "\(runs.count) · \(runs.first!.label) … \(runs.last!.label) · ≤\(caps[safe: f.index] ?? 0)/port")
        }
        .monospacedDigit()
    }

    private func zoneBinding<T>(_ zid: UUID, _ kp: WritableKeyPath<WallZone, T>, _ d: T) -> Binding<T> {
        Binding(get: { wall.zoneList.first { $0.id == zid }?[keyPath: kp] ?? d },
                set: { v in
                    var w = wall; w.migrateSplit()
                    if let i = w.zones?.firstIndex(where: { $0.id == zid }) { w.zones![i][keyPath: kp] = v }
                    wall = w
                })
    }

    /// Picking a processor also finds that feed a free spot on the new processor's canvas.
    private func processorPicker(_ title: String, _ sel: Binding<UUID?>, place: UUID) -> some View {
        Picker(title, selection: Binding(get: { sel.wrappedValue }, set: { v in
            sel.wrappedValue = v; var w = wall; store.placeCanvas(&w, only: [place]); wall = w
        })) {
            Text("None").tag(UUID?.none)
            ForEach(store.project.processors) { Text($0.name).tag(Optional($0.id)) }
        }
    }
}

// MARK: - Processor

struct ProcessorInspector: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var proc: Processor
    @Binding var selection: Selection?

    var body: some View {
        let p = store.project, r = store.report.processors[proc.id], spec = proc.spec
        Form {
            Section {
                TextField("Name", text: $proc.name)
                TextField("Number", text: $proc.number)
                Picker("Model", selection: modelChoice) {
                    ForEach(ProcessorModel.byVendor, id: \.0) { vendor, models in
                        Section(vendor) { ForEach(models) { Text($0.spec.name).tag("m:" + $0.rawValue) } }
                    }
                    if !p.processorProfiles.isEmpty {
                        Section("Profiles") { ForEach(p.processorProfiles) { Text($0.spec.title).tag("p:" + $0.id.uuidString) } }
                    }
                    Section { Text("New Custom Profile…").tag("new") }
                }
                if let pid = proc.profileID {
                    Button { selection = .processorProfile(pid) } label: { Label("Edit Profile", systemImage: "slider.horizontal.3") }
                } else {
                    Button { if let id = store.makeEditableProfile(for: proc.id) { selection = .processorProfile(id) } } label: {
                        Label("Make Editable Profile", systemImage: "square.and.pencil")
                    }
                }
            } header: { Text("Processor") } footer: {
                spec.usesDistros ? Text("Distros are lettered per processor: \(proc.distroName(0)), \(proc.distroName(1))… Ports read like \(proc.portLabel(2)).") : Text("Ports read like \(proc.portLabel(2)).")
            }
            Section("Input") {
                IntField(label: "Width", value: $proc.inputW, unit: "px")
                IntField(label: "Height", value: $proc.inputH, unit: "px")
                LabeledContent("Preset") {
                    Menu("\(proc.inputW)×\(proc.inputH)") {
                        ForEach(resolutionPresets, id: \.0) { w, h in Button("\(w)×\(h)") { proc.inputW = w; proc.inputH = h } }
                    }
                    .fixedSize()
                }
            }
            Section {
                if spec.usesDistros {
                    Toggle("Size distros automatically", isOn: $proc.autoDistros)
                    if !proc.autoDistros {
                        IntField(label: "\(spec.distributorName) distros", value: $proc.distros, range: 0...spec.trunks, stepper: true)
                    }
                }
                Toggle("Redundant backfeed (halves usable ports)", isOn: $proc.backup)
                TextField("Receiving card", text: Binding(get: { proc.receivingCard ?? "" }, set: { proc.receivingCard = $0.isEmpty ? nil : $0 }), prompt: Text("e.g. A8s"))
                IntField(label: "Port capacity override", value: $proc.portPixelsOverride, unit: "px")
            } header: { Text("Distribution") } footer: {
                Text("Backfeed loops the end of every run back to a second port\(proc.backup ? ", labelled like \(proc.portLabel(0)) → BF \(proc.portLabel(spec.maxPorts / 2))" : ""). The receiving card picks per-mode port capacities from the profile. Override is pixels per port at 60 Hz 8-bit; 0 uses the model.")
            }
            if spec.hasOptical {
                Section {
                    Toggle("Fiber to \(spec.converterName.isEmpty ? "converters" : spec.converterName)", isOn: Binding(get: { proc.useFiber ?? false }, set: { proc.useFiber = $0 }))
                    if proc.fiberActive && spec.opticalBackups > 0 {
                        Toggle("Run backup fiber (OPT \(spec.opticalPorts + 1)–\(spec.opticalPorts + spec.opticalBackups))", isOn: Binding(get: { proc.fiberBackup ?? false }, set: { proc.fiberBackup = $0 }))
                    }
                } header: { Text("Fiber") } footer: {
                    Text((0..<spec.opticalPorts).map { "OPT \($0 + 1) carries ports \($0 * spec.portsPerOptical + 1)–\(($0 + 1) * spec.portsPerOptical)" }.joined(separator: "; ")
                         + (spec.opticalBackups > 0 ? ". OPT \(spec.opticalPorts + 1)–\(spec.opticalPorts + spec.opticalBackups) are their backups." : ".")
                         + " The cable list shows fiber to each \(spec.converterName.isEmpty ? "converter" : spec.converterName) and Cat5e from there to the wall.")
                }
            }
            Section("Input") {
                Picker("Fed from", selection: $proc.sourceID) {
                    Text("None").tag(UUID?.none)
                    ForEach(p.servers) { Text($0.name).tag(Optional($0.id)) }
                }
                if let s = p.servers.first(where: { $0.id == proc.sourceID }) {
                    Picker("Output", selection: $proc.sourceOutput) {
                        ForEach(s.outputs.indices, id: \.self) { k in Text(verbatim: "\(s.outputLabel(k)) — \(s.outputs[k].w)×\(s.outputs[k].h)").tag(k) }
                    }
                }
            }
            if let r {
                Section("Capacity") {
                    LabeledContent("Model limits", value: "\(spec.maxInputW)×\(spec.maxInputH) · \(F.mp(spec.maxPixels))")
                    LabeledContent("Per port", value: "\(r.portCapacity.formatted()) px @ \(fmt(p.settings.frameRate)) Hz")
                    Text(r.capacityNote).font(.caption).foregroundStyle(.secondary)
                    if !r.opticalUsed.isEmpty {
                        LabeledContent("Fiber", value: r.opticalUsed.map(proc.opticalLabel).joined(separator: ", ") + " → \(r.opticalUsed.count) × \(spec.converterName)")
                    }
                    LabeledContent("Ports", value: "\(r.portsNeeded) used / \(r.portsAvailable) available")
                    if spec.usesDistros {
                        LabeledContent("Distros", value: (0..<max(r.distrosUsed, 0)).map(proc.distroName).joined(separator: ", ").ifEmpty("None") + " · need \(r.distrosNeeded)")
                    }
                    LabeledContent("Pixel load", value: "\(F.mp(r.pixelsUsed)) (\(Int(100 * Double(r.pixelsUsed) / Double(spec.maxPixels)))%)")
                    LabeledContent("Walls", value: r.slots.map(\.name).joined(separator: ", ").ifEmpty("None"))
                }
                .monospacedDigit()
            }
            Section {
                Button("Auto-Pack Canvas") { store.autoPack(proc.id) }
                Button("Delete Processor", role: .destructive) { let id = proc.id; selection = .project; store.deleteProcessor(id) }
            }
        }
    }
}

extension ProcessorInspector {
    /// "m:<model>" for a built-in model, "p:<uuid>" for a profile, "new" to start a custom profile.
    var modelChoice: Binding<String> {
        Binding(get: { proc.profileID.map { "p:" + $0.uuidString } ?? "m:" + proc.model.rawValue },
                set: { v in
                    if v == "new" {
                        proc.profileID = nil; proc.profile = nil; proc.model = .custom
                        if let id = store.makeEditableProfile(for: proc.id) { selection = .processorProfile(id) }
                    } else if v.hasPrefix("p:"), let id = UUID(uuidString: String(v.dropFirst(2))) {
                        store.setProfile(id, for: proc.id)
                    } else if let m = ProcessorModel(rawValue: String(v.dropFirst(2))) {
                        proc.profileID = nil; proc.profile = nil; proc.model = m
                    }
                })
    }
}

/// The panel library grouped by manufacturer; estimates are marked so nobody plans off them unawares.
struct PanelLibraryMenu: View {
    @ObservedObject private var mine = MyPanels.shared
    /// Adds a "New Custom Panel…" item that starts from a blank spec.
    var includeBlank = false
    let pick: (PanelSpec) -> Void
    var body: some View {
        if includeBlank {
            Button("New Custom Panel…") { pick(.blank) }
            Divider()
        }
        if !mine.panels.isEmpty {
            Menu("My Panels") {
                ForEach(mine.panels, id: \.self) { s in Button("\(s.mfr) \(s.name)") { pick(s) } }
            }
            Divider()
        }
        let groups = Dictionary(grouping: PanelLibrary.all, by: \.mfr)
        ForEach(groups.keys.sorted(), id: \.self) { mfr in
            Menu(mfr) {
                ForEach(groups[mfr]!, id: \.name) { s in Button(s.needsCheck ? "\(s.name) — power estimated" : s.name) { pick(s) } }
            }
        }
    }
}

/// Save / update / remove the panel in the user's own library.
private struct MyPanelsSection: View {
    @ObservedObject private var mine = MyPanels.shared
    let spec: PanelSpec
    var body: some View {
        Section {
            if !mine.contains(spec) {
                Button { mine.save(spec) } label: { Label("Save to My Panels", systemImage: "star") }
            } else {
                if mine.differs(spec) {
                    Button { mine.save(spec) } label: { Label("Update My Panels", systemImage: "arrow.triangle.2.circlepath") }
                } else {
                    Label("Saved in My Panels", systemImage: "star.fill").foregroundStyle(.secondary)
                }
                Button("Remove from My Panels", role: .destructive) { mine.remove(spec) }
            }
        } footer: {
            Text("My Panels are saved on this Mac and show up in the panel menus of every project.")
        }
    }
}

// MARK: - Processor profile

struct ProcessorProfileInspector: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var profile: ProcessorProfile
    @Binding var selection: Selection?

    var body: some View {
        let spec = $profile.spec
        let users = store.project.processors.filter { $0.profileID == profile.id }
        Form {
            Section {
                TextField("Vendor", text: spec.vendor)
                TextField("Name", text: spec.name)
            } header: { Text("Processor Profile") } footer: {
                Text(users.isEmpty ? "Not used yet. Pick it as a processor's model." : "Used by \(users.map(\.name).joined(separator: ", ")). Changes apply to them right away.")
            }
            Section("Input & Capacity") {
                IntField(label: "Max input width", value: spec.maxInputW, unit: "px")
                IntField(label: "Max input height", value: spec.maxInputH, unit: "px")
                IntField(label: "Total pixel capacity", value: spec.maxPixels, unit: "px")
            }
            Section {
                IntField(label: "Distro trunks", value: spec.trunks, range: 0...16, stepper: true)
                if profile.spec.trunks > 0 {
                    TextField("Distro name", text: spec.distributorName, prompt: Text("e.g. XD"))
                    IntField(label: "Ports per distro", value: spec.portsPerDistributor, range: 1...64, stepper: true)
                } else {
                    IntField(label: "Ethernet ports", value: spec.directPorts, range: 1...128, stepper: true)
                }
                IntField(label: "Pixels per port", value: spec.portPixels, unit: "px")
                Toggle("Halve per-port pixels above 8-bit", isOn: spec.halfAbove8Bit)
            } header: { Text("Outputs") } footer: { Text("Pixels per port is the 60 Hz, 8-bit figure; it scales with frame rate unless a mode below matches.") }
            Section {
                IntField(label: "Optical outputs", value: spec.opticalPorts, range: 0...16, stepper: true)
                if profile.spec.opticalPorts > 0 {
                    IntField(label: "Ethernet ports per optical", value: spec.portsPerOptical, range: 1...64, stepper: true)
                    IntField(label: "Backup optical outputs", value: spec.opticalBackups, range: 0...16, stepper: true)
                    TextField("Converter", text: spec.converterName, prompt: Text("e.g. CVT10"))
                }
            } header: { Text("Fiber") } footer: { Text("Main optical outputs carry Ethernet ports in order (OPT 1 = ports 1–8…). Backup outputs mirror them and add no capacity.") }
            Section {
                ForEach(spec.modeOverrides) { $m in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Picker("Rate", selection: $m.frameRate) {
                                Text("Any rate").tag(Double?.none)
                                ForEach(frameRates, id: \.self) { Text("\(fmt($0)) Hz").tag(Optional($0)) }
                            }
                            .labelsHidden()
                            Picker("Depth", selection: $m.bitDepth) {
                                Text("Any depth").tag(Int?.none)
                                ForEach([8, 10, 12], id: \.self) { Text("\($0)-bit").tag(Optional($0)) }
                            }
                            .labelsHidden()
                        }
                        HStack {
                            TextField("Card", text: $m.receivingCard, prompt: Text("Any card")).labelsHidden()
                            CommitField(label: "Pixels", value: Binding(get: { Double(m.portPixels) }, set: { m.portPixels = max(1, Int($0)) }), integer: true)
                                .labelsHidden().multilineTextAlignment(.trailing).frame(width: 90)
                            Text("px").foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { profile.spec.modeOverrides.remove(atOffsets: $0) }
                Button { profile.spec.modeOverrides.append(PortModeOverride(frameRate: store.project.settings.frameRate, bitDepth: store.project.settings.bitDepth, portPixels: profile.spec.portPixels)) } label: {
                    Label("Add Mode", systemImage: "plus")
                }
            } header: { Text("Per-Mode Port Capacity") } footer: {
                Text("When the project's frame rate and bit depth (and the processor's receiving card) match a row, that row's pixels per port are used exactly. Swipe or right-click to delete.")
            }
            Section {
                Button { Exporters.exportProcessorProfiles(store, only: [profile.id]) } label: { Label("Export Profile…", systemImage: "square.and.arrow.up") }
                Button("Delete Profile", role: .destructive) { let id = profile.id; selection = .project; store.deleteProcessorProfile(id) }
            }
        }
        .monospacedDigit()
    }
}

// MARK: - Input

struct ServerInspector: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var server: MediaServer
    @Binding var selection: Selection?

    var body: some View {
        let r = store.report.servers[server.id]
        Form {
            Section {
                TextField("Name", text: $server.name)
                Picker("Type", selection: Binding(get: { server.inputKind }, set: { server.kind = $0 })) {
                    ForEach(InputKind.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                TextField(server.inputKind.deviceLabel, text: $server.gpu, prompt: Text(server.inputKind == .sdi ? "e.g. 1080p59.94" : "Optional"))
                IntField(label: "Outputs", value: Binding(get: { server.outputs.count }, set: { n in
                    let n = max(1, min(16, n))
                    while server.outputs.count < n { server.outputs.append(server.outputs.last ?? VideoOutput()) }
                    server.outputs = Array(server.outputs.prefix(n))
                }), range: 1...16, stepper: true)
                if server.usesMosaic {
                    IntField(label: "Mosaic columns", value: $server.mosaicCols, range: 1...16, stepper: true)
                    IntField(label: "Mosaic rows", value: $server.mosaicRows, range: 1...16, stepper: true)
                }
            } header: { Text("Input") } footer: {
                if server.usesMosaic, let r { Text(verbatim: "Mosaic desktop \(r.canvasW)×\(r.canvasH)") }
                else if server.outputs.count > 1 { Text("Each output is a separate signal. Only a media server with a pro GPU (Quadro / RTX Pro) spans its outputs as one mosaic desktop.") }
                else { Text("Anything that sends video to a processor: a media server, a laptop or playback computer, a switcher, or an SDI feed.") }
            }
            ForEach(server.outputs.indices, id: \.self) { k in
                Section {
                    IntField(label: "Width", value: $server.outputs[k].w, unit: "px")
                    IntField(label: "Height", value: $server.outputs[k].h, unit: "px")
                    Picker("Refresh", selection: $server.outputs[k].hz) { ForEach(frameRates, id: \.self) { Text("\(fmt($0)) Hz").tag($0) } }
                } header: {
                    let feeds = store.project.processors.filter { $0.sourceID == server.id && $0.sourceOutput == k }.map(\.name)
                    Text("\(server.outputLabel(k))\(feeds.isEmpty ? " — unused" : " → " + feeds.joined(separator: ", "))")
                }
            }
            Section { Button("Delete Input", role: .destructive) { let id = server.id; selection = .project; store.deleteServer(id) } }
        }
    }
}

// MARK: - Panel type

struct PanelTypeInspector: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var type: PanelType
    @Binding var selection: Selection?

    var body: some View {
        let used = store.project.walls.filter { $0.panelTypeID == type.id }.count
        Form {
            Section {
                LabeledContent("Load preset") {
                    Menu("Library") { PanelLibraryMenu { type.spec = $0 } }
                    .fixedSize()
                }
                TextField("Manufacturer", text: $type.spec.mfr)
                TextField("Model", text: $type.spec.name)
            } header: { Text("Panel Type") }
            MyPanelsSection(spec: type.spec)
            if type.spec.needsCheck {
                Section {
                    Label("The manufacturer doesn't publish power for this panel, so max and typical watts are estimates. Enter the figures from your supplier or a measured panel, then mark it checked.", systemImage: "bolt.trianglebadge.exclamationmark.fill")
                        .foregroundStyle(.orange)
                    Button("Mark Power as Checked") { type.spec.verified = true }
                }
            }
            Section("Pixels & Size") {
                IntField(label: "Pixels wide", value: $type.spec.pxW, range: 1...4096)
                IntField(label: "Pixels high", value: $type.spec.pxH, range: 1...4096)
                NumberField(label: "Width", value: $type.spec.mmW, unit: "mm")
                NumberField(label: "Height", value: $type.spec.mmH, unit: "mm")
                NumberField(label: "Depth", value: $type.spec.mmD, unit: "mm")
                LabeledContent("Pitch", value: String(format: "%.2f mm", type.spec.mmW / Double(max(1, type.spec.pxW))))
            }
            Section("Weight & Power") {
                WeightField(label: "Weight", kg: $type.spec.kg)
                NumberField(label: "Max power", value: $type.spec.wMax, unit: "W")
                NumberField(label: "Typical power", value: $type.spec.wAvg, unit: "W")
                ForEach(CircuitVoltage.allCases) { v in
                    LabeledContent("Per circuit @ \(Int(v.volts)) V", value: "\(Analysis.circuitCapacity(store.project, type.spec, voltage: v)) panels")
                }
            }
            Section {
                IntField(label: "Max per data port", value: $type.spec.maxPerPort)
                IntField(label: "Max per power link", value: $type.spec.maxPerPowerLink)
            } header: { Text("Limits") } footer: { Text("0 = no limit. Power link is the manufacturer's max panels on one powerCON/TRUE1 daisy chain.") }
            Section {
                Text("Verify against the current manufacturer spec sheet.").font(.caption).foregroundStyle(.orange)
                Button("Duplicate Panel Type") { var t = type; t.id = UUID(); t.spec.name += " copy"; store.project.panelTypes.append(t); selection = .panelType(t.id) }
                Button("Delete Panel Type", role: .destructive) { let id = type.id; selection = .project; store.deletePanelType(id) }
                    .disabled(used > 0)
                    .help(used > 0 ? "Used by \(used) wall(s)" : "")
            }
        }
    }
}

extension String {
    func ifEmpty(_ s: String) -> String { isEmpty ? s : self }
}

/// One piece of rigging hardware in the wall inspector.
struct RigItemRow: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var item: RigItem
    let wall: Wall
    let onDelete: () -> Void
    @State private var columnsText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField("Name", text: $item.name, prompt: Text("ProX XTP-GSLED7X300BLK"))
                Button(role: .destructive, action: onDelete) { Image(systemName: "trash") }.buttonStyle(.borderless).help("Remove")
            }
            IntField(label: "Every", value: $item.every, unit: "columns", range: 1...100, stepper: true)
                .disabled(item.columns != nil)
            IntField(label: "Per point", value: $item.perPoint, unit: "pcs", range: 1...20, stepper: true)
            WeightField(label: "Weight each", kg: $item.kg)
            LabeledContent("Columns") {
                TextField("Columns", text: $columnsText, prompt: Text("Auto"))
                    .labelsHidden()
                    .onSubmit(commitColumns)
            }
            Text("\(item.quantity(wall)) pcs at C" + item.attachColumns(wall).map { "\($0 + 1)" }.joined(separator: ", C")
                 + (item.kg > 0 ? " · \(F.weight(Double(item.quantity(wall)) * item.kg, store.project.settings.units)) total" : ""))
                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            if item.kg <= 0 {
                Label("Set a weight each to add it to the wall's weight.", systemImage: "scalemass")
                    .font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 2)
        .onAppear(perform: syncColumns)
        .onChange(of: item.columns) { _, _ in syncColumns() }
    }

    private func syncColumns() { columnsText = item.columns.map { $0.map { "\($0 + 1)" }.joined(separator: ", ") } ?? "" }

    /// "1, 4, 8" (1-based, as on the drawings) sets the columns by hand; empty goes back to even spacing.
    private func commitColumns() {
        let n = columnsText.split(whereSeparator: { $0 == "," || $0 == " " }).compactMap { Int($0) }.filter { (1...wall.cols).contains($0) }
        item.columns = n.isEmpty ? nil : n.map { $0 - 1 }
        syncColumns()
    }
}
