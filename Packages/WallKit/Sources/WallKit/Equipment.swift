import Foundation
import simd

// Processors, distros, fiber converters and power distros placed in the set (meters, same frame as walls:
// Y up, walls face +Z). Only items the user has moved are stored; everything else in use gets a default
// position behind the wall it feeds, so a set always has somewhere to measure cables from.

public enum EquipmentKind: Codable, Hashable, Sendable {
    case processor(UUID)
    /// Distribution unit `index` (0 = A) of a processor.
    case distro(UUID, Int)
    /// Fiber converter fed by optical output `index` of a processor.
    case converter(UUID, Int)
    case powerDistro
    case other

    public var processorID: UUID? {
        switch self {
        case .processor(let id), .distro(let id, _), .converter(let id, _): return id
        case .powerDistro, .other: return nil
        }
    }
    public var isPower: Bool { self == .powerDistro }
}

public struct Equipment: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var kind: EquipmentKind
    /// Used for power distros and other gear; processors, distros and converters take their names from the processor.
    public var name = ""
    public var position: Vec3
    /// Degrees about Y.
    public var yaw = 0.0
    /// Power distro: walls it feeds. Empty = every wall no other power distro claims.
    public var walls: [UUID] = []
    public init(kind: EquipmentKind, name: String = "", position: Vec3, yaw: Double = 0) {
        self.kind = kind; self.name = name; self.position = position; self.yaw = yaw
        if let id = Equipment.stableID(kind) { self.id = id }
    }

    /// Processor gear gets an id derived from its processor, so a default item keeps its id until it's stored.
    public static func stableID(_ kind: EquipmentKind) -> UUID? {
        let (pid, tag): (UUID, UInt8)
        switch kind {
        case .processor(let id): (pid, tag) = (id, 0x10)
        case .distro(let id, let i): (pid, tag) = (id, 0x20 &+ UInt8(truncatingIfNeeded: i))
        case .converter(let id, let i): (pid, tag) = (id, 0x60 &+ UInt8(truncatingIfNeeded: i))
        case .powerDistro, .other: return nil
        }
        var u = pid.uuid
        u.15 ^= tag; u.14 ^= 0xE7
        return UUID(uuid: u)
    }
}

/// An item in the set, stored or defaulted, with what it needs to be drawn and measured.
public struct PlacedEquipment: Hashable, Sendable, Identifiable {
    public var item: Equipment
    /// false = a default position the user hasn't moved yet.
    public var placed: Bool
    public var title: String
    public var subtitle: String
    /// Box size in meters (w, h, d).
    public var size: SIMD3<Double>
    public var colorHex: String
    public var id: UUID { item.id }
    public var kind: EquipmentKind { item.kind }
    /// Where cables leave: the middle of the box's rear face, at the top.
    public var port: SIMD3<Double> {
        let m = M4.translate(item.position.x, item.position.y, item.position.z) * M4.rotY(item.yaw)
        return m.apply(SIMD3(0, size.y, 0))
    }
}

public enum EquipmentColors {
    /// Distro colors in the order Luke's sheets use them: A green, B red, C yellow, D blue…
    public static let distro = ["7BD389", "FF6B6B", "FFE066", "8EC5FF", "FFA94D", "C77DFF", "63E6BE", "F783AC"]
    public static let processor = "B0B7C3"
    public static let converter = "74C0FC"
    public static let power = "FF922B"
    public static func distroHex(_ i: Int) -> String { distro[((i % distro.count) + distro.count) % distro.count] }
}

public enum Placement {
    static let rackSize = SIMD3(0.48, 0.18, 0.5)
    static let distroSize = SIMD3(0.48, 0.09, 0.35)
    static let converterSize = SIMD3(0.24, 0.05, 0.18)
    static let powerSize = SIMD3(0.6, 0.55, 0.45)

    /// Rear-bottom point of a wall at column `c` (fractional), `back` meters behind it, on the floor.
    static func behind(_ g: WallGeometry, col c: Double, back: Double) -> (SIMD3<Double>, Double) {
        let n = g.colFrames.count - 1
        let ci = max(0, min(n, Int(c.rounded(.down))))
        let f = g.colFrames[ci]
        let local = SIMD3((c - Double(ci)) * g.size.w, 0, -g.size.d - back)
        var p = f.apply(local)
        p.y = 0
        let x = f.apply(SIMD3(1, 0, 0)) - f.origin
        return (p, atan2(-x.z, x.x) * 180 / .pi)
    }

    /// Every piece of gear in use, stored positions first, then defaults for anything not placed yet.
    public static func resolve(_ p: LEDProject, _ rep: Report, geometry: [UUID: WallGeometry]? = nil) -> [PlacedEquipment] {
        let geo = geometry ?? Geometry.compute(p)
        var out: [PlacedEquipment] = []
        var stored: [EquipmentKind: Equipment] = [:]
        for e in p.equipment where e.kind != .powerDistro && e.kind != .other { stored[e.kind] = e }

        // Set bounds on the floor, for gear that isn't tied to one wall.
        var minP = SIMD3(Double.infinity, 0, Double.infinity), maxP = -minP
        for (_, g) in geo {
            for f in g.colFrames { minP = simd_min(minP, f.origin); maxP = simd_max(maxP, f.origin) }
        }
        if minP.x > maxP.x { minP = SIMD3(-4, 0, 0); maxP = SIMD3(4, 0, 0) }
        let centerX = (minP.x + maxP.x) / 2, backZ = minP.z

        // First panel column (fractional) of every run on a processor port, by port index.
        func runStarts(_ procID: UUID, _ ports: (Int) -> Bool) -> [(UUID, Double)] {
            var out: [(UUID, Double)] = []
            for w in p.walls {
                guard let wr = rep.walls[w.id] else { continue }
                for r in wr.dataRuns where r.processorID == procID && ports(r.portIndex) {
                    if let c = r.cells.first { out.append((w.id, Double(c.c) + 0.5)) }
                }
            }
            return out
        }
        func near(_ starts: [(UUID, Double)], back: Double, spread: Int) -> (Vec3, Double) {
            // The wall with the most runs, at the middle of their start columns.
            let byWall = Dictionary(grouping: starts, by: \.0)
            guard let (wid, list) = byWall.max(by: { $0.value.count < $1.value.count }), let g = geo[wid] else {
                return (Vec3(centerX + Double(spread) * 0.7, 0, backZ - back - 1), 0)
            }
            let col = list.map(\.1).reduce(0, +) / Double(list.count)
            let (pt, yaw) = behind(g, col: col, back: back + Double(spread % 2) * 0.5)
            return (Vec3(pt.x, 0, pt.z), yaw)
        }

        for (pi, proc) in p.processors.enumerated() {
            guard let pr = rep.processors[proc.id], !pr.wallIDs.isEmpty else { continue }
            let spec = proc.spec
            let kind = EquipmentKind.processor(proc.id)
            let e = stored[kind] ?? Equipment(kind: kind, position: Vec3(centerX - Double(p.processors.count - 1) * 0.6 + Double(pi) * 1.2, 0, backZ - 5))
            out.append(PlacedEquipment(item: e, placed: stored[kind] != nil, title: proc.name, subtitle: spec.title,
                                       size: rackSize, colorHex: EquipmentColors.processor))
            if spec.usesDistros {
                for d in 0..<pr.distrosUsed {
                    let k = EquipmentKind.distro(proc.id, d)
                    let ppd = max(1, spec.portsPerDistributor)
                    let starts = runStarts(proc.id) { $0 / ppd == d || (proc.backup && ($0 - pr.portsAvailable) / ppd == d) }
                    let (pos, yaw) = near(starts, back: 1, spread: d)
                    let e = stored[k] ?? Equipment(kind: k, position: pos, yaw: yaw)
                    out.append(PlacedEquipment(item: e, placed: stored[k] != nil, title: "\(spec.distributorName.isEmpty ? "Distro" : spec.distributorName) \(proc.distroName(d))",
                                               subtitle: proc.name, size: distroSize, colorHex: EquipmentColors.distroHex(d)))
                }
            }
            for o in pr.opticalUsed {
                let k = EquipmentKind.converter(proc.id, o)
                let per = max(1, spec.portsPerOptical)
                let starts = runStarts(proc.id) { $0 / per == o }
                let (pos, yaw) = near(starts, back: 1, spread: o)
                let e = stored[k] ?? Equipment(kind: k, position: pos, yaw: yaw)
                out.append(PlacedEquipment(item: e, placed: stored[k] != nil, title: proc.converterLabel(o), subtitle: proc.name,
                                           size: converterSize, colorHex: EquipmentColors.distroHex(o)))
            }
        }

        var powers = p.equipment.filter { $0.kind == .powerDistro }
        if powers.isEmpty && !p.walls.isEmpty {
            var e = Equipment(kind: .powerDistro, name: "Power Distro", position: Vec3(maxP.x + 1.5, 0, backZ - 2))
            e.id = Placement.defaultPowerID
            out.append(PlacedEquipment(item: e, placed: false, title: e.name, subtitle: "Default — place it in 3D", size: powerSize, colorHex: EquipmentColors.power))
            powers = []
        }
        for e in powers {
            let n = e.walls.compactMap { id in p.walls.first { $0.id == id }?.name }
            out.append(PlacedEquipment(item: e, placed: true, title: e.name.isEmpty ? "Power Distro" : e.name,
                                       subtitle: n.isEmpty ? "All other walls" : n.joined(separator: ", "), size: powerSize, colorHex: EquipmentColors.power))
        }
        for e in p.equipment where e.kind == .other {
            out.append(PlacedEquipment(item: e, placed: true, title: e.name.isEmpty ? "Equipment" : e.name, subtitle: "", size: rackSize, colorHex: "868E96"))
        }
        return out
    }

    /// Stable id for the default power distro, so the 3D view can select it before it's stored.
    public static let defaultPowerID = UUID(uuidString: "00000000-0000-0000-0000-00000000D157")!

    /// The power distro feeding a wall: one that lists it, else one that lists no walls, else the default.
    public static func powerDistro(for wallID: UUID, in placed: [PlacedEquipment]) -> PlacedEquipment? {
        let pds = placed.filter { $0.kind == .powerDistro }
        return pds.first { $0.item.walls.contains(wallID) } ?? pds.first { $0.item.walls.isEmpty } ?? pds.first
    }
}

extension LEDProject {
    /// Stores a position for a piece of gear (creating the entry the first time a default item is moved).
    public mutating func place(_ kind: EquipmentKind, id: UUID, at pos: Vec3, yaw: Double) {
        if let i = equipment.firstIndex(where: { $0.id == id }) {
            equipment[i].position = pos; equipment[i].yaw = yaw; return
        }
        if kind != .powerDistro && kind != .other, let i = equipment.firstIndex(where: { $0.kind == kind }) {
            equipment[i].position = pos; equipment[i].yaw = yaw; return
        }
        var e = Equipment(kind: kind, name: kind == .powerDistro ? "Power Distro" : "", position: pos, yaw: yaw)
        e.id = id
        equipment.append(e)
    }
}
