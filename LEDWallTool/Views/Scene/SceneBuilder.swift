import AppKit
import SceneKit
import simd
import WallKit

/// Everything the scene is built from, captured once per SwiftUI update.
struct SceneInput {
    var project: LEDProject
    var report: Report
    var placed: [PlacedEquipment]
    var cables: [CableLine]
    var options: SceneOptions
    var selectedWall: UUID?
    var selectedGear: UUID?
}

/// Builds and caches the scene graph: one node per wall and per piece of gear, rebuilt only when that item changes.
final class SceneBuilder {
    let root = SCNNode()
    let wallsNode = SCNNode()
    let gearNode = SCNNode()
    let cableNode = SCNNode()
    private var walls: [UUID: (key: Int, node: SCNNode)] = [:]
    private var gear: [UUID: (key: Int, node: SCNNode)] = [:]
    private var cableKey: Int?
    /// Tag height in meters, from the set's size, so tags stay readable on big and small sets.
    private var tagSize = 0.15

    init() {
        wallsNode.name = "walls"; gearNode.name = "gear"
        root.addChildNode(wallsNode); root.addChildNode(gearNode); root.addChildNode(cableNode)
    }

    func update(_ input: SceneInput) {
        let geo = Geometry.compute(input.project)
        updateWalls(input, geo)
        let (mn, mx) = wallsNode.boundingBox
        let span = mn.x > mx.x ? 8 : Double(max(mx.x - mn.x, mx.z - mn.z, mx.y - mn.y))
        tagSize = min(0.6, max(0.1, span * 0.011))
        updateGear(input)
        updateCables(input)
    }

    // MARK: Walls

    private func updateWalls(_ input: SceneInput, _ geo: [UUID: WallGeometry]) {
        let opts = input.options
        var seen = Set<UUID>()
        for wall in input.project.walls {
            guard let g = geo[wall.id], let wr = input.report.walls[wall.id] else { continue }
            seen.insert(wall.id)
            let runs: [[Cell]] = switch opts.mode.kind {
            case .data: wr.dataRuns.map(\.cells)
            case .power: wr.powerRuns.flatMap(\.legs)
            case nil: []
            }
            let circuitOf: [Int] = opts.mode == .power ? wr.powerRuns.enumerated().flatMap { i, r in r.legs.map { _ in i } } : Array(runs.indices)
            var h = Hasher()
            h.combine(wall); h.combine(wr.spec); h.combine(opts.mode); h.combine(opts.runPaths); h.combine(runs)
            h.combine(input.selectedWall == wall.id)
            for f in g.colFrames { h.combine(f.columns.0); h.combine(f.columns.1); h.combine(f.columns.2); h.combine(f.columns.3) }
            let key = h.finalize()
            if walls[wall.id]?.key == key { continue }
            walls[wall.id]?.node.removeFromParentNode()
            let node = Self.wallNode(wall, g, runs: runs, circuitOf: circuitOf, mode: opts.mode, paths: opts.runPaths,
                                     selected: input.selectedWall == wall.id)
            wallsNode.addChildNode(node)
            walls[wall.id] = (key, node)
        }
        for (id, w) in walls where !seen.contains(id) { w.node.removeFromParentNode(); walls[id] = nil }
    }

    static func wallNode(_ wall: Wall, _ g: WallGeometry, runs: [[Cell]], circuitOf: [Int], mode: SceneColorMode, paths: Bool, selected: Bool) -> SCNNode {
        let node = SCNNode()
        node.name = "wall:\(wall.id.uuidString)"
        var runOf: [Cell: Int] = [:]
        for (i, r) in runs.enumerated() { for c in r { runOf[c] = circuitOf[safe: i] ?? i } }
        let base = NSColor(hex: wall.colorHex)
        let shade = base.blended(withFraction: 0.18, of: .black) ?? base

        // Panels as one mesh: an LED face per panel (grouped by color) and a cabinet body.
        var mesh = Mesh()
        let gap = 0.003, s = g.size
        for c in 0..<wall.cols {
            for r in 0..<wall.rows where wall.isEnabled(Cell(c, r)) {
                let m = g.panel(c, r)
                let face: String
                switch mode.kind {
                case nil: face = (c + r) % 2 == 0 ? "a" : "b"
                case let kind?: face = runOf[Cell(c, r)].map { "r\(RunColors.hex($0, kind))" } ?? "none"
                }
                mesh.box(m, x0: gap, x1: s.w - gap, y0: gap, y1: s.h - gap, z0: -s.d, z1: 0, front: face, body: "body")
            }
        }
        let materials: [String: SCNMaterial] = {
            var out: [String: SCNMaterial] = [:]
            for k in mesh.groups.keys {
                let m = SCNMaterial()
                switch k {
                case "a": m.diffuse.contents = base; m.lightingModel = .constant
                case "b": m.diffuse.contents = shade; m.lightingModel = .constant
                case "none": m.diffuse.contents = NSColor(white: 0.16, alpha: 1); m.lightingModel = .constant
                case "body": m.diffuse.contents = NSColor(white: selected ? 0.32 : 0.2, alpha: 1); m.roughness.contents = 0.7; m.lightingModel = .blinn
                default: m.diffuse.contents = NSColor(hex: String(k.dropFirst())); m.lightingModel = .constant
                }
                out[k] = m
            }
            return out
        }()
        node.addChildNode(SCNNode(geometry: mesh.geometry(materials)))

        // Outline of the wall's shape (cut-outs included) when it's selected.
        if selected {
            var pts: [SIMD3<Double>] = []
            for c in 0..<wall.cols {
                for r in 0..<wall.rows where wall.isEnabled(Cell(c, r)) {
                    let m = g.panel(c, r)
                    func open(_ dc: Int, _ dr: Int) -> Bool {
                        let n = Cell(c + dc, r + dr)
                        return n.c < 0 || n.r < 0 || n.c >= wall.cols || n.r >= wall.rows || !wall.isEnabled(n)
                    }
                    for z in [0.012, -s.d - 0.012] {
                        let p = { (x: Double, y: Double) in m.apply(SIMD3(x, y, z)) }
                        if open(-1, 0) { pts += [p(0, 0), p(0, s.h)] }
                        if open(1, 0) { pts += [p(s.w, 0), p(s.w, s.h)] }
                        if open(0, -1) { pts += [p(0, 0), p(s.w, 0)] }
                        if open(0, 1) { pts += [p(0, s.h), p(s.w, s.h)] }
                    }
                }
            }
            node.addChildNode(lines(pts, colors: Array(repeating: .white, count: pts.count)))
            // The corner X / Y / Z measure to (free-standing walls; attached ones follow their parent).
            if wall.attach == nil {
                let p = g.colFrames[0].apply(SIMD3(0, 0, 0))
                let dot = SCNNode(geometry: SCNSphere(radius: 0.035))
                dot.geometry?.firstMaterial?.diffuse.contents = NSColor.systemYellow
                dot.geometry?.firstMaterial?.lightingModel = .constant
                dot.simdPosition = SIMD3<Float>(Float(p.x), Float(p.y), Float(p.z))
                node.addChildNode(dot)
                let t = tag("Position point", height: 0.09, color: .black, background: .systemYellow)
                t.simdPosition = SIMD3<Float>(Float(p.x), Float(p.y) - 0.13, Float(p.z) + 0.05)
                node.addChildNode(t)
            }
        }

        // Run paths across the LED face, start dot on each.
        if paths, let kind = mode.kind {
            var pts: [SIMD3<Double>] = [], cols: [NSColor] = []
            for (i, run) in runs.enumerated() where !run.isEmpty {
                let col = NSColor(hex: RunColors.hex(circuitOf[safe: i] ?? i, kind)).blended(withFraction: 0.55, of: .white) ?? .white
                let centers = run.map { g.panel($0.c, $0.r).apply(SIMD3(s.w / 2, s.h / 2, 0.015)) }
                for k in centers.indices.dropLast() { pts += [centers[k], centers[k + 1]]; cols += [col, col] }
                let dot = SCNNode(geometry: SCNSphere(radius: min(s.w, s.h) * 0.1))
                dot.geometry?.firstMaterial?.diffuse.contents = NSColor.white
                dot.geometry?.firstMaterial?.lightingModel = .constant
                dot.simdPosition = SIMD3<Float>(centers[0])
                node.addChildNode(dot)
            }
            if !pts.isEmpty { node.addChildNode(lines(pts, colors: cols)) }
        }
        return node
    }

    // MARK: Gear

    private func updateGear(_ input: SceneInput) {
        var seen = Set<UUID>()
        for item in input.placed {
            seen.insert(item.id)
            var h = Hasher()
            h.combine(item); h.combine(input.selectedGear == item.id); h.combine(tagSize)
            let key = h.finalize()
            if gear[item.id]?.key == key { continue }
            gear[item.id]?.node.removeFromParentNode()
            let n = Self.gearNode(item, selected: input.selectedGear == item.id, tagSize: tagSize)
            gearNode.addChildNode(n)
            gear[item.id] = (key, n)
        }
        for (id, g) in gear where !seen.contains(id) { g.node.removeFromParentNode(); gear[id] = nil }
    }

    static func gearNode(_ item: PlacedEquipment, selected: Bool, tagSize: Double) -> SCNNode {
        let node = SCNNode()
        node.name = "gear:\(item.id.uuidString)"
        let e = item.item
        node.simdPosition = SIMD3<Float>(Float(e.position.x), Float(e.position.y), Float(e.position.z))
        node.simdEulerAngles = SIMD3<Float>(0, Float(e.yaw * .pi / 180), 0)
        let sz = item.size
        let box = SCNBox(width: sz.x, height: sz.y, length: sz.z, chamferRadius: min(0.015, sz.y * 0.2))
        let m = SCNMaterial()
        m.diffuse.contents = NSColor(hex: item.colorHex)
        m.roughness.contents = 0.55
        if selected { m.emission.contents = NSColor(white: 0.35, alpha: 1) }
        box.materials = [m]
        let body = SCNNode(geometry: box)
        body.simdPosition = SIMD3<Float>(0, Float(sz.y / 2), 0)
        body.opacity = item.placed ? 1 : 0.6
        node.addChildNode(body)
        // Front panel strip so it reads which way it faces.
        let strip = SCNNode(geometry: SCNBox(width: sz.x * 0.9, height: sz.y * 0.35, length: 0.004, chamferRadius: 0))
        strip.geometry?.firstMaterial?.diffuse.contents = NSColor(white: 0.08, alpha: 1)
        strip.simdPosition = SIMD3<Float>(0, Float(sz.y / 2), Float(sz.z / 2))
        node.addChildNode(strip)
        if selected {
            let ring = SCNNode(geometry: SCNTube(innerRadius: max(sz.x, sz.z) * 0.62, outerRadius: max(sz.x, sz.z) * 0.68, height: 0.004))
            ring.geometry?.firstMaterial?.diffuse.contents = NSColor.white
            ring.geometry?.firstMaterial?.lightingModel = .constant
            ring.simdPosition = SIMD3<Float>(0, Float(-e.position.y + 0.003), 0)
            node.addChildNode(ring)
        }
        // A drop line to the floor for gear that's up in the air.
        if e.position.y > 0.2 {
            node.addChildNode(lines([SIMD3(0, 0, 0), SIMD3(0, -e.position.y, 0)], colors: [.gray, .gray]))
        }
        let label = tag(item.title, height: tagSize, color: .white, background: NSColor(white: 0, alpha: 0.55))
        label.simdPosition = SIMD3<Float>(0, Float(sz.y + tagSize * 1.1), 0)
        node.addChildNode(label)
        return node
    }

    // MARK: Cables

    private func updateCables(_ input: SceneInput) {
        var h = Hasher()
        for c in input.cables { h.combine(c.path); h.combine(c.colorHex); h.combine(c.length) }
        h.combine(input.options.tags); h.combine(input.project.settings.units); h.combine(tagSize)
        let key = h.finalize()
        guard key != cableKey else { return }
        cableKey = key
        cableNode.childNodes.forEach { $0.removeFromParentNode() }
        var pts: [SIMD3<Double>] = [], cols: [NSColor] = []
        for c in input.cables where c.path.count > 1 {
            let col = NSColor(hex: c.colorHex ?? "FFFFFF")
            for k in c.path.indices.dropLast() { pts += [c.path[k], c.path[k + 1]]; cols += [col, col] }
            if input.options.tags, let len = c.length {
                // Tag on the last leg, near the panel, so a bundle's tags spread out along the wall.
                let a = c.path[c.path.count - 2], b = c.path[c.path.count - 1]
                let t = Self.tag(CableLengths.text(len, input.project.settings.units) + (c.lengthEstimated ? "" : " ✎"),
                            height: tagSize * 0.7, color: .black, background: col)
                t.simdPosition = SIMD3<Float>(a + (b - a) * 0.5)
                cableNode.addChildNode(t)
            }
        }
        if !pts.isEmpty { cableNode.addChildNode(Self.lines(pts, colors: cols)) }
    }

    // MARK: Helpers

    /// Line segments (pairs of points) with per-vertex colors.
    static func lines(_ pts: [SIMD3<Double>], colors: [NSColor]) -> SCNNode {
        let v = pts.map { SCNVector3($0.x, $0.y, $0.z) }
        let rgba: [Float] = colors.flatMap { c -> [Float] in
            let s = c.usingColorSpace(.sRGB) ?? c
            return [Float(s.redComponent), Float(s.greenComponent), Float(s.blueComponent), 1]
        }
        let colorSource = SCNGeometrySource(data: Data(bytes: rgba, count: rgba.count * 4), semantic: .color, vectorCount: colors.count,
                                            usesFloatComponents: true, componentsPerVector: 4, bytesPerComponent: 4, dataOffset: 0,
                                            dataStride: 16)
        let el = SCNGeometryElement(indices: (0..<Int32(v.count)).map { $0 }, primitiveType: .line)
        let geo = SCNGeometry(sources: [SCNGeometrySource(vertices: v), colorSource], elements: [el])
        geo.firstMaterial?.lightingModel = .constant
        geo.firstMaterial?.diffuse.contents = NSColor.white
        return SCNNode(geometry: geo)
    }

    /// A camera-facing text tag `height` meters tall.
    static func tag(_ text: String, height: Double, color: NSColor, background: NSColor?) -> SCNNode {
        let t = SCNText(string: text, extrusionDepth: 0)
        t.font = .systemFont(ofSize: 10, weight: .semibold)
        t.flatness = 0.15
        t.firstMaterial?.diffuse.contents = color
        t.firstMaterial?.lightingModel = .constant
        t.firstMaterial?.readsFromDepthBuffer = false
        let tn = SCNNode(geometry: t)
        let (mn, mx) = tn.boundingBox
        let w = CGFloat(mx.x - mn.x), h = CGFloat(mx.y - mn.y)
        tn.pivot = SCNMatrix4MakeTranslation(mn.x + w / 2, mn.y + h / 2, 0)
        tn.renderingOrder = 101
        let holder = SCNNode()
        let k = height / 10
        holder.scale = SCNVector3(k, k, k)
        if let background {
            let plate = SCNNode(geometry: SCNPlane(width: w + 4, height: h + 3))
            plate.geometry?.firstMaterial?.diffuse.contents = background
            plate.geometry?.firstMaterial?.lightingModel = .constant
            plate.geometry?.firstMaterial?.readsFromDepthBuffer = false
            (plate.geometry as? SCNPlane)?.cornerRadius = 1.5
            plate.renderingOrder = 100
            plate.position.z = -0.01
            holder.addChildNode(plate)
        }
        holder.addChildNode(tn)
        let c = SCNBillboardConstraint()
        c.freeAxes = .all
        holder.constraints = [c]
        return holder
    }
}

/// Triangle mesh with faces grouped by material key.
struct Mesh {
    var positions: [SCNVector3] = []
    var normals: [SCNVector3] = []
    var groups: [String: [Int32]] = [:]

    mutating func quad(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>, _ d: SIMD3<Double>, _ key: String) {
        let n = simd_normalize(simd_cross(b - a, d - a))
        let i = Int32(positions.count)
        for p in [a, b, c, d] { positions.append(SCNVector3(p.x, p.y, p.z)); normals.append(SCNVector3(n.x, n.y, n.z)) }
        groups[key, default: []] += [i, i + 1, i + 2, i, i + 2, i + 3]
    }

    /// A box in the frame `m`; the +Z face gets `front`, the rest `body`.
    mutating func box(_ m: Mat4, x0: Double, x1: Double, y0: Double, y1: Double, z0: Double, z1: Double, front: String, body: String) {
        func p(_ x: Double, _ y: Double, _ z: Double) -> SIMD3<Double> { m.apply(SIMD3(x, y, z)) }
        quad(p(x0, y0, z1), p(x1, y0, z1), p(x1, y1, z1), p(x0, y1, z1), front)       // front (+Z)
        quad(p(x1, y0, z0), p(x0, y0, z0), p(x0, y1, z0), p(x1, y1, z0), body)        // back
        quad(p(x0, y0, z0), p(x0, y0, z1), p(x0, y1, z1), p(x0, y1, z0), body)        // left
        quad(p(x1, y0, z1), p(x1, y0, z0), p(x1, y1, z0), p(x1, y1, z1), body)        // right
        quad(p(x0, y1, z1), p(x1, y1, z1), p(x1, y1, z0), p(x0, y1, z0), body)        // top
        quad(p(x0, y0, z0), p(x1, y0, z0), p(x1, y0, z1), p(x0, y0, z1), body)        // bottom
    }

    func geometry(_ materials: [String: SCNMaterial]) -> SCNGeometry {
        let keys = groups.keys.sorted()
        let geo = SCNGeometry(sources: [SCNGeometrySource(vertices: positions), SCNGeometrySource(normals: normals)],
                              elements: keys.map { SCNGeometryElement(indices: groups[$0]!, primitiveType: .triangles) })
        geo.materials = keys.map { materials[$0] ?? SCNMaterial() }
        return geo
    }
}
