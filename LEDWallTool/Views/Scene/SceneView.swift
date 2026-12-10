import AppKit
import SceneKit
import simd
import SwiftUI
import WallKit

/// What the scene can ask the app to do.
struct SceneActions {
    var pickWall: (UUID) -> Void
    var pickGear: (UUID) -> Void
    var clear: () -> Void
    var moveGear: (UUID, Vec3, Double) -> Void
    var moveWall: (UUID, Vec3, Double) -> Void
    var removeGear: (UUID) -> Void
    /// Snap step in meters.
    var snap: Double
}

struct LEDSceneView: NSViewRepresentable {
    let input: SceneInput
    let controller: SceneController
    let actions: SceneActions

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> InteractiveSCNView {
        let v = InteractiveSCNView()
        let c = context.coordinator
        v.scene = c.scene
        v.backgroundColor = NSColor(white: 0.08, alpha: 1)
        v.allowsCameraControl = true
        v.defaultCameraController.interactionMode = .orbitTurntable
        v.defaultCameraController.inertiaEnabled = true
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = false
        v.pointOfView = c.cameraNode
        v.interaction = c
        c.view = v
        controller.view = v
        controller.fit = { [weak c] p in c?.place(p) }
        return v
    }

    func updateNSView(_ v: InteractiveSCNView, context: Context) {
        context.coordinator.actions = actions
        context.coordinator.update(input)
    }

    final class Coordinator: NSObject {
        let scene = SCNScene()
        let cameraNode = SCNNode()
        let builder = SceneBuilder()
        let roomNode = SCNNode()
        weak var view: SCNView?
        var actions: SceneActions?
        private(set) var input: SceneInput?
        private var fitted = false
        private var roomPath: String?

        private let personNode = Coordinator.person()
        /// Floor grid in 1 m or 1 ft squares, rebuilt when the units change.
        private let floorNode = SCNNode()
        private var floorUnits: UnitSystem?

        override init() {
            super.init()
            cameraNode.camera = SCNCamera()
            cameraNode.camera?.zFar = 2000
            cameraNode.camera?.zNear = 0.05
            cameraNode.camera?.fieldOfView = 45
            cameraNode.position = SCNVector3(0, 6, 22)
            scene.rootNode.addChildNode(cameraNode)
            let amb = SCNNode(); amb.light = SCNLight(); amb.light?.type = .ambient; amb.light?.intensity = 450
            let key = SCNNode(); key.light = SCNLight(); key.light?.type = .directional; key.light?.intensity = 850
            key.eulerAngles = SCNVector3(-0.8, 0.5, 0)
            let back = SCNNode(); back.light = SCNLight(); back.light?.type = .directional; back.light?.intensity = 350
            back.eulerAngles = SCNVector3(-0.6, .pi + 0.4, 0)
            [amb, key, back].forEach(scene.rootNode.addChildNode)
            scene.rootNode.addChildNode(floorNode)
            scene.rootNode.addChildNode(Self.originMarker())
            scene.rootNode.addChildNode(personNode)
            scene.rootNode.addChildNode(builder.root)
            scene.rootNode.addChildNode(roomNode)
        }

        func update(_ input: SceneInput) {
            self.input = input
            if floorUnits != input.project.settings.units {
                floorUnits = input.project.settings.units
                floorNode.childNodes.forEach { $0.removeFromParentNode() }
                floorNode.addChildNode(Self.floor(input.project.settings.units))
            }
            personNode.isHidden = !input.options.person
            builder.update(input)
            updateRoom(input.project.room)
            if !fitted, !input.project.walls.isEmpty {
                fitted = true
                // Wait for the view to have its real size before framing.
                DispatchQueue.main.async { [weak self] in self?.place(.fit) }
            }
        }

        /// Grid lines every 1 m (or 1 ft), a brighter line every 5 m (or 10 ft), brightest through 0, 0, 0.
        static func floor(_ units: UnitSystem) -> SCNNode {
            let step = CableLengths.unit(units), major = units == .metric ? 5 : 10
            let n = Int((50 / step).rounded()), extent = Double(n) * step
            var pts: [SIMD3<Double>] = [], cols: [NSColor] = []
            for i in -n...n {
                let f = Double(i) * step
                let c = NSColor(white: i == 0 ? 0.5 : i % major == 0 ? 0.3 : 0.17, alpha: 1)
                pts += [SIMD3(f, 0, -extent), SIMD3(f, 0, extent), SIMD3(-extent, 0, f), SIMD3(extent, 0, f)]
                cols += [c, c, c, c]
            }
            return SceneBuilder.lines(pts, colors: cols)
        }

        /// The point every X / Y / Z is measured from: axis arrows (X red, Y green, Z blue toward the audience) and a tag.
        static func originMarker() -> SCNNode {
            let n = SCNNode()
            let x = NSColor(red: 0.95, green: 0.3, blue: 0.3, alpha: 1), y = NSColor(red: 0.35, green: 0.85, blue: 0.4, alpha: 1)
            let z = NSColor(red: 0.35, green: 0.55, blue: 1, alpha: 1)
            n.addChildNode(SceneBuilder.lines([SIMD3(0, 0.004, 0), SIMD3(0.7, 0.004, 0), SIMD3(0, 0.004, 0), SIMD3(0, 0.7, 0), SIMD3(0, 0.004, 0), SIMD3(0, 0.004, 0.7)],
                                              colors: [x, x, y, y, z, z]))
            let dot = SCNNode(geometry: SCNSphere(radius: 0.03))
            dot.geometry?.firstMaterial?.diffuse.contents = NSColor.white
            dot.geometry?.firstMaterial?.lightingModel = .constant
            n.addChildNode(dot)
            for (text, pos, col) in [("0, 0, 0", SIMD3<Float>(0, 0.16, 0), NSColor.white), ("X", SIMD3(0.8, 0.03, 0), x),
                                     ("Y", SIMD3(0, 0.8, 0), y), ("Z", SIMD3(0, 0.03, 0.8), z)] {
                let t = SceneBuilder.tag(text, height: text.count > 1 ? 0.1 : 0.09, color: col, background: text.count > 1 ? NSColor(white: 0, alpha: 0.6) : nil)
                t.simdPosition = pos
                n.addChildNode(t)
            }
            return n
        }

        /// 1.8 m figure downstage for scale.
        static func person() -> SCNNode {
            let n = SCNNode(geometry: SCNCapsule(capRadius: 0.2, height: 1.8))
            n.geometry?.firstMaterial?.diffuse.contents = NSColor(white: 0.45, alpha: 1)
            n.position = SCNVector3(0, 0.9, 5)
            return n
        }

        private func updateRoom(_ room: RoomModelRef?) {
            guard let room else { roomNode.childNodes.forEach { $0.removeFromParentNode() }; roomPath = nil; return }
            if roomPath != room.path {
                roomNode.childNodes.forEach { $0.removeFromParentNode() }
                if let n = RoomLoader.load(URL(fileURLWithPath: room.path)) { roomNode.addChildNode(n) }
                roomPath = room.path
            }
            roomNode.isHidden = !room.visible
            roomNode.scale = SCNVector3(room.scale, room.scale, room.scale)
            roomNode.position = SCNVector3(room.offset.x, room.offset.y, room.offset.z)
            roomNode.eulerAngles = SCNVector3(0, room.rotY * .pi / 180, 0)
            roomNode.opacity = room.opacity
        }

        // MARK: Camera

        func place(_ preset: CameraPreset) {
            let (minB, maxB) = builder.wallsNode.boundingBox
            let empty = minB.x > maxB.x
            let c = empty ? SCNVector3(0, 2, 0) : SCNVector3((minB.x + maxB.x) / 2, (minB.y + maxB.y) / 2, (minB.z + maxB.z) / 2)
            let width = empty ? 10 : max(maxB.x - minB.x, maxB.z - minB.z), height = empty ? 5 : maxB.y - minB.y
            // Fit both the width and the height into the view, whatever its aspect ratio.
            let vfov = (cameraNode.camera?.fieldOfView ?? 45) * .pi / 180
            let bounds = view?.bounds.size ?? CGSize(width: 16, height: 9)
            let aspect = bounds.height > 0 ? bounds.width / bounds.height : 16 / 9
            let hfov = 2 * atan(tan(vfov / 2) * aspect)
            let d = max((width / 2) / tan(hfov / 2), (height / 2) / tan(vfov / 2)) * 1.08 + (empty ? 0 : (maxB.z - minB.z) / 4)
            switch preset {
            case .front: cameraNode.position = SCNVector3(c.x, c.y, c.z + d)
            case .rear: cameraNode.position = SCNVector3(c.x, c.y, c.z - d)
            case .top: cameraNode.position = SCNVector3(c.x, c.y + d, c.z + 0.01)
            case .side: cameraNode.position = SCNVector3(c.x + d, c.y, c.z)
            case .fit: cameraNode.position = SCNVector3(c.x + d * 0.35, c.y + d * 0.3, c.z + d * 0.95)
            }
            // An explicit up vector, so a top view doesn't leave the next preset rolled.
            cameraNode.look(at: c, up: preset == .top ? SCNVector3(0, 0, -1) : SCNVector3(0, 1, 0), localFront: SCNNode.localFront)
            // look(at:) can't resolve an exact half turn, so face the rear explicitly.
            if preset == .rear { cameraNode.eulerAngles = SCNVector3(0, CGFloat.pi, 0) }
            view?.pointOfView = cameraNode
            view?.defaultCameraController.target = c
        }

        // MARK: Picking & dragging

        enum Target { case gear(UUID), wall(UUID) }
        private struct Drag {
            var target: Target
            var start: CGPoint
            var origin: Vec3
            var yaw: Double
            /// Where the ray first met the drag plane, relative to the item's origin.
            var grab: SIMD3<Double>
            var node: SCNNode
            var moved = false
        }
        private var drag: Drag?
        private var downPoint: CGPoint?
        var dragging: Bool { drag != nil }

        func hit(_ p: CGPoint, in v: SCNView) -> (Target, SCNNode)? {
            let hits = v.hitTest(p, options: [.searchMode: SCNHitTestSearchMode.all.rawValue, .rootNode: builder.root, .ignoreHiddenNodes: true])
            for h in hits {
                var n: SCNNode? = h.node
                while let node = n {
                    if let name = node.name {
                        if name.hasPrefix("gear:"), let id = UUID(uuidString: String(name.dropFirst(5))) { return (.gear(id), node) }
                        if name.hasPrefix("wall:"), let id = UUID(uuidString: String(name.dropFirst(5))) { return (.wall(id), node) }
                    }
                    n = node.parent
                }
            }
            return nil
        }

        private func ray(_ p: CGPoint, _ v: SCNView) -> (SIMD3<Double>, SIMD3<Double>) {
            let a = v.unprojectPoint(SCNVector3(p.x, p.y, 0)), b = v.unprojectPoint(SCNVector3(p.x, p.y, 1))
            let o = SIMD3(Double(a.x), Double(a.y), Double(a.z))
            return (o, simd_normalize(SIMD3(Double(b.x), Double(b.y), Double(b.z)) - o))
        }

        /// Where the mouse ray meets the horizontal plane at `y`.
        private func floorPoint(_ p: CGPoint, _ v: SCNView, y: Double) -> SIMD3<Double>? {
            let (o, d) = ray(p, v)
            guard abs(d.y) > 1e-6 else { return nil }
            let t = (y - o.y) / d.y
            return t > 0 ? o + d * t : nil
        }

        /// Where the mouse ray meets the upright plane through `at` facing the camera (for raising things).
        private func uprightPoint(_ p: CGPoint, _ v: SCNView, at: SIMD3<Double>) -> SIMD3<Double>? {
            let (o, d) = ray(p, v)
            var n = SIMD3(o.x - at.x, 0, o.z - at.z)
            guard simd_length(n) > 1e-6 else { return nil }
            n = simd_normalize(n)
            let den = simd_dot(d, n)
            guard abs(den) > 1e-6 else { return nil }
            return o + d * (simd_dot(at - o, n) / den)
        }

        private func item(_ t: Target) -> (pos: Vec3, yaw: Double)? {
            guard let input else { return nil }
            switch t {
            case .gear(let id): return input.placed.first { $0.id == id }.map { ($0.item.position, $0.item.yaw) }
            case .wall(let id): return input.project.walls.first { $0.id == id }.map { ($0.position, $0.yaw) }
            }
        }

        /// Returns true when the click starts a drag (the camera shouldn't move).
        func mouseDown(_ e: NSEvent, in v: SCNView) -> Bool {
            let p = v.convert(e.locationInWindow, from: nil)
            downPoint = p
            guard let (target, node) = hit(p, in: v), let input else { return false }
            switch target {
            case .gear(let id):
                actions?.pickGear(id)
            case .wall(let id):
                // Walls move only once selected, and only when free-standing (attached walls follow their parent).
                guard input.selectedWall == id, input.project.walls.first(where: { $0.id == id })?.attach == nil else { return false }
            }
            guard let (pos, yaw) = item(target) else { return false }
            let o = SIMD3(pos.x, pos.y, pos.z)
            let hitPt = floorPoint(p, v, y: pos.y) ?? o
            drag = Drag(target: target, start: p, origin: pos, yaw: yaw, grab: hitPt - o, node: node)
            return true
        }

        func mouseDragged(_ e: NSEvent, in v: SCNView) {
            guard var d = drag else { return }
            let p = v.convert(e.locationInWindow, from: nil)
            if !d.moved && hypot(p.x - d.start.x, p.y - d.start.y) < 3 { return }
            d.moved = true
            let snap = e.modifierFlags.contains(.command) ? 0 : (actions?.snap ?? 0.25)
            func snapped(_ x: Double) -> Double { snap > 0 ? (x / snap).rounded() * snap : x }
            var pos = d.origin
            let o = SIMD3(d.origin.x, d.origin.y, d.origin.z)
            if e.modifierFlags.contains(.option) {
                if let u = uprightPoint(p, v, at: o), let u0 = uprightPoint(d.start, v, at: o) { pos.y = max(0, snapped(d.origin.y + u.y - u0.y)) }
            } else if let f = floorPoint(p, v, y: d.origin.y) {
                pos.x = snapped(f.x - d.grab.x); pos.z = snapped(f.z - d.grab.z)
            }
            // Gear nodes sit at their position; wall meshes are built in world space, so they move by the offset.
            switch d.target {
            case .gear: d.node.simdPosition = SIMD3<Float>(Float(pos.x), Float(pos.y), Float(pos.z))
            case .wall: d.node.simdPosition = SIMD3<Float>(Float(pos.x - d.origin.x), Float(pos.y - d.origin.y), Float(pos.z - d.origin.z))
            }
            dragPos = pos
            drag = d
        }
        private var dragPos: Vec3?

        /// Returns true when the event belonged to a drag.
        func mouseUp(_ e: NSEvent, in v: SCNView) -> Bool {
            defer { drag = nil; dragPos = nil; downPoint = nil }
            if let d = drag {
                if d.moved, let pos = dragPos {
                    switch d.target {
                    case .gear(let id): actions?.moveGear(id, pos, d.yaw)
                    case .wall(let id): actions?.moveWall(id, pos, d.yaw)
                    }
                } else if case .wall(let id) = d.target { actions?.pickWall(id) }
                return true
            }
            // A click (not an orbit): pick whatever is under the mouse.
            let p = v.convert(e.locationInWindow, from: nil)
            if let s = downPoint, hypot(p.x - s.x, p.y - s.y) < 4 {
                switch hit(p, in: v)?.0 {
                case .gear(let id)?: actions?.pickGear(id)
                case .wall(let id)?: actions?.pickWall(id)
                case nil: actions?.clear()
                }
            }
            return false
        }

        /// R / ⇧R rotates the selection; ⌫ resets or removes selected gear.
        func keyDown(_ e: NSEvent) -> Bool {
            guard let input, let actions else { return false }
            let key = e.charactersIgnoringModifiers?.lowercased() ?? ""
            let step = e.modifierFlags.contains(.shift) ? -15.0 : 15.0
            if key == "r" {
                if let id = input.selectedGear, let g = input.placed.first(where: { $0.id == id }) {
                    actions.moveGear(id, g.item.position, (g.item.yaw + step).truncatingRemainder(dividingBy: 360)); return true
                }
                if let id = input.selectedWall, let w = input.project.walls.first(where: { $0.id == id }), w.attach == nil {
                    actions.moveWall(id, w.position, (w.yaw + step / 3).truncatingRemainder(dividingBy: 360)); return true
                }
            }
            if e.keyCode == 51 || e.keyCode == 117, let id = input.selectedGear {   // delete / forward delete
                actions.removeGear(id); return true
            }
            return false
        }
    }
}

/// SCNView that lets the coordinator take mouse drags (moving gear and walls) before the camera does.
final class InteractiveSCNView: SCNView {
    weak var interaction: LEDSceneView.Coordinator?
    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with e: NSEvent) {
        window?.makeFirstResponder(self)
        if interaction?.mouseDown(e, in: self) == true { return }
        super.mouseDown(with: e)
    }
    override func mouseDragged(with e: NSEvent) {
        if interaction?.dragging == true { interaction?.mouseDragged(e, in: self); return }
        super.mouseDragged(with: e)
    }
    override func mouseUp(with e: NSEvent) {
        if interaction?.mouseUp(e, in: self) == true { return }
        super.mouseUp(with: e)
    }
    override func keyDown(with e: NSEvent) {
        if interaction?.keyDown(e) == true { return }
        super.keyDown(with: e)
    }
}
