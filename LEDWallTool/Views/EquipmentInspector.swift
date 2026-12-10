import SwiftUI
import WallKit

/// A processor, distro, converter, power distro or other gear placed in the set.
struct EquipmentInspector: View {
    @EnvironmentObject private var store: ProjectStore
    let id: UUID
    @Binding var selection: Selection?

    private var units: UnitSystem { store.project.settings.units }
    private var unit: Double { CableLengths.unit(units) }
    private var unitName: String { units == .metric ? "m" : "ft" }

    var body: some View {
        if let item = store.placedItem(id) {
            Form {
                Section {
                    if item.kind == .powerDistro || item.kind == .other {
                        TextField("Name", text: Binding(get: { item.item.name }, set: { v in stored(item) { $0.name = v } }))
                    } else {
                        LabeledContent("Name", value: item.title)
                    }
                    LabeledContent("Type", value: kindName(item.kind))
                    if !item.subtitle.isEmpty { LabeledContent(item.kind == .powerDistro ? "Feeds" : "Processor", value: item.subtitle) }
                } header: { Text("Equipment") } footer: {
                    Text(item.placed ? "Placed in the set. Cable lengths are measured from here."
                                     : "At a default spot behind the wall it feeds. Drag it in the 3D view, or type a position.")
                }
                Section {
                    NumberField(label: "Across (X)", value: axis(item, \.x), unit: unitName)
                    NumberField(label: "Height (Y)", value: axis(item, \.y), unit: unitName)
                    NumberField(label: "Downstage (Z)", value: axis(item, \.z), unit: unitName)
                    NumberField(label: "Rotation", value: Binding(get: { item.item.yaw }, set: { store.move(item, to: item.item.position, yaw: $0) }), unit: "°")
                    if item.placed {
                        if item.kind == .powerDistro || item.kind == .other {
                            Button("Delete", role: .destructive) { store.removeEquipment(id); selection = .project }
                        } else {
                            Button("Back to Default Position") { store.removeEquipment(id) }
                        }
                    }
                } header: { Text("Position") } footer: {
                    Text("Measured from the 0, 0, 0 mark on the 3D floor to the center of the gear's base. + X is to the audience's right, + Z is toward the audience.")
                }
                if item.kind == .powerDistro {
                    Section {
                        ForEach(store.project.walls) { w in
                            Toggle(w.name, isOn: Binding(get: { item.item.walls.contains(w.id) }, set: { on in
                                stored(item) { e in if on { e.walls.append(w.id) } else { e.walls.removeAll { $0 == w.id } } }
                            }))
                        }
                    } header: { Text("Walls fed") } footer: { Text("None ticked: feeds every wall no other power distro claims.") }
                }
                CableList(lines: cables(item))
            }
            .monospacedDigit()
        }
    }

    private func kindName(_ k: EquipmentKind) -> String {
        switch k {
        case .processor: "Processor"
        case .distro: "Distribution unit"
        case .converter: "Fiber converter"
        case .powerDistro: "Power distro"
        case .other: "Other"
        }
    }

    /// Edits the stored entry, storing a default item first.
    private func stored(_ item: PlacedEquipment, _ f: (inout Equipment) -> Void) {
        if store.project.equipment.firstIndex(where: { $0.id == item.id }) == nil { store.move(item, to: item.item.position, yaw: item.item.yaw) }
        guard let i = store.project.equipment.firstIndex(where: { $0.id == item.id }) else { return }
        f(&store.project.equipment[i])
    }

    private func axis(_ item: PlacedEquipment, _ kp: WritableKeyPath<Vec3, Double>) -> Binding<Double> {
        Binding(get: { item.item.position[keyPath: kp] / unit }, set: { v in
            var p = item.item.position
            p[keyPath: kp] = v * unit
            store.move(item, to: p, yaw: item.item.yaw)
        })
    }

    private func cables(_ item: PlacedEquipment) -> [CableLine] {
        let all = Schedules.cables(store.project, store.report, walls: store.project.walls)
        switch item.kind {
        case .processor(let pid):
            return all.filter { $0.processorID == pid && [.trunk, .fiber, .fiberBackup].contains($0.medium) }
        case .powerDistro:
            return all.filter { l in l.kind == .power && l.wallID.flatMap { Placement.powerDistro(for: $0, in: store.placed)?.id } == item.id }
        default:
            return all.filter { $0.source == item.title && $0.kind == .data }
        }
    }
}

/// Cables with their lengths; type a length to override the estimate.
struct CableList: View {
    @EnvironmentObject private var store: ProjectStore
    let lines: [CableLine]

    var body: some View {
        if !lines.isEmpty {
            Section {
                if !store.project.settings.lengthsOn {
                    Text("Cable lengths are off (Project Settings).").foregroundStyle(.secondary)
                }
                ForEach(lines, id: \.key) { l in
                    LabeledContent {
                        if store.project.settings.lengthsOn { LengthField(line: l) }
                    } label: {
                        HStack(spacing: 6) {
                            Circle().fill(Color(hex: l.colorHex ?? "888888")).frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(l.run)
                                Text("\(l.wall == l.run ? "" : l.wall + " · ")→ \(l.to)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } header: { Text("Cables (\(lines.count))") } footer: {
                if store.project.settings.lengthsOn { Text("Estimated lengths round up to stock. Type a length to override; clear it to go back to the estimate.") }
            }
        }
    }
}

/// Shows a cable's length; typing replaces the estimate, an empty field clears the override.
struct LengthField: View {
    @EnvironmentObject private var store: ProjectStore
    let line: CableLine
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        let u = store.project.settings.units
        HStack(spacing: 4) {
            TextField("Length", text: $text, prompt: Text(line.estimate.map { "≈ " + CableLengths.text($0, u) } ?? "—"))
                .labelsHidden().multilineTextAlignment(.trailing).frame(width: 70)
                .focused($focused)
                .onSubmit(commit)
                .onChange(of: focused) { _, f in if !f { commit() } }
                .foregroundStyle(line.lengthEstimated ? .secondary : .primary)
            if !line.lengthEstimated, line.length != nil {
                Button { store.setLength(line.key, nil) } label: { Image(systemName: "arrow.uturn.backward.circle") }
                    .buttonStyle(.borderless).help("Back to the estimate")
            }
        }
        .onAppear(perform: sync)
        .onChange(of: line.length) { _, _ in if !focused { sync() } }
    }

    private func sync() { text = line.length.map { CableLengths.text($0, store.project.settings.units) } ?? "" }

    private func commit() {
        let u = store.project.settings.units
        let shown = line.length.map { CableLengths.text($0, u) } ?? ""
        guard text != shown else { return }
        if text.trimmingCharacters(in: .whitespaces).isEmpty { store.setLength(line.key, nil) }
        else if let m = CableLengths.parse(text, u) { store.setLength(line.key, m) }
        sync()
    }
}

/// Project-wide cable length options.
struct CableLengthSettings: View {
    @EnvironmentObject private var store: ProjectStore

    var body: some View {
        let s = store.project.settings
        let u = CableLengths.unit(s.units), unitName = s.units == .metric ? "m" : "ft"
        Section {
            Toggle("Estimate cable lengths", isOn: Binding(get: { s.lengthsOn }, set: { store.project.settings.cableLengths = $0 ? nil : false }))
            if s.lengthsOn {
                NumberField(label: "Slack", value: Binding(get: { s.slackPercent }, set: { store.project.settings.cableSlackPercent = max(0, $0) }), unit: "%")
                NumberField(label: "Service loop each end", value: Binding(get: { s.serviceLoop / u }, set: { store.project.settings.cableServiceLoop = max(0, $0 * u) }), unit: unitName)
                DisclosureGroup("Stock lengths (\(unitName))") {
                    ForEach([CableMedium.cat, .trunk, .power, .socapex], id: \.self) { m in
                        StockField(medium: m)
                    }
                }
                if !store.project.cableOverrides.isEmpty {
                    Button("Clear \(store.project.cableOverrides.count) Typed Length\(store.project.cableOverrides.count == 1 ? "" : "s")") { store.project.cableOverrides = [:] }
                }
            }
        } header: { Text("Cable Lengths") } footer: {
            Text(s.lengthsOn ? "Measured from where gear sits in the 3D view to each run's first panel, plus slack and loops, rounded up to stock. Type over any length in the gear's inspector."
                             : "No lengths on labels, drawings or the pull list.")
        }
    }
}

private struct StockField: View {
    @EnvironmentObject private var store: ProjectStore
    let medium: CableMedium
    @State private var text = ""

    var body: some View {
        let s = store.project.settings
        LabeledContent(medium == .cat ? "Cat5e" : medium == .trunk ? "Fiber" : medium.rawValue) {
            TextField(medium.rawValue, text: $text).labelsHidden().multilineTextAlignment(.trailing)
                .onSubmit {
                    let vals = text.split(whereSeparator: { $0 == "," || $0 == " " }).compactMap { Double($0) }.filter { $0 > 0 }
                    var dict = s.cableStock ?? [:]
                    let keys: [CableMedium] = medium == .cat ? [.cat, .backfeed] : medium == .trunk ? [.trunk, .fiber, .fiberBackup] : [medium]
                    for k in keys { dict[k.rawValue] = vals.isEmpty ? nil : vals.sorted() }
                    store.project.settings.cableStock = dict.isEmpty ? nil : dict
                    text = CableLengths.stock(medium, store.project.settings).map { fmt($0) }.joined(separator: ", ")
                }
        }
        .onAppear { text = CableLengths.stock(medium, s).map { fmt($0) }.joined(separator: ", ") }
        .onChange(of: s.units) { _, _ in text = CableLengths.stock(medium, store.project.settings).map { fmt($0) }.joined(separator: ", ") }
    }
}
