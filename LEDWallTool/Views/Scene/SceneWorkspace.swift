import AppKit
import ModelIO
import SceneKit
import SceneKit.ModelIO
import SwiftUI
import UniformTypeIdentifiers
import WallKit

enum SceneColorMode: String, CaseIterable, Identifiable {
    case walls = "Walls", data = "Data", power = "Power"
    var id: String { rawValue }
    var kind: WiringKind? { self == .data ? .data : self == .power ? .power : nil }
}

enum CameraPreset { case front, rear, top, side, fit }

/// What the scene shows besides the walls.
struct SceneOptions: Hashable {
    var mode: SceneColorMode
    var runPaths: Bool
    var cables: Bool
    var gear: Bool
    var tags: Bool
    var person: Bool
}

/// Bridges toolbar actions to the SCNView.
final class SceneController: ObservableObject {
    weak var view: SCNView?
    var fit: (CameraPreset) -> Void = { _ in }
    func snapshot() -> NSImage? { view?.snapshot() }
}

struct SceneWorkspace: View {
    @EnvironmentObject private var store: ProjectStore
    @Binding var selection: Selection?
    @StateObject private var controller = SceneController()
    @AppStorage("scene.mode") private var modeRaw = SceneColorMode.walls.rawValue
    @AppStorage("scene.runPaths") private var runPaths = true
    @AppStorage("scene.cables") private var cables = true
    @AppStorage("scene.gear") private var gear = true
    @AppStorage("scene.tags") private var tags = true
    @AppStorage("scene.person") private var person = true
    @State private var showRoomControls = false

    private var mode: SceneColorMode { SceneColorMode(rawValue: modeRaw) ?? .walls }

    var body: some View {
        VStack(spacing: 0) {
            ViewBar {
                Picker("Color", selection: $modeRaw) { ForEach(SceneColorMode.allCases) { Text($0.rawValue).tag($0.rawValue) } }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                Menu {
                    Toggle("Run Paths", isOn: $runPaths)
                    Toggle("Equipment", isOn: $gear)
                    Toggle("Cable Routes", isOn: $cables)
                    Toggle("Length Tags", isOn: $tags)
                    Divider()
                    Toggle("Person for Scale", isOn: $person)
                } label: { Label("Show", systemImage: "eye") }
                    .fixedSize()
                ControlGroup {
                    Button("Front") { controller.fit(.front) }
                    Button("Rear") { controller.fit(.rear) }
                    Button("Top") { controller.fit(.top) }
                    Button("Side") { controller.fit(.side) }
                    Button("Fit") { controller.fit(.fit) }
                }
                .fixedSize()
                Menu {
                    Button("Power Distro") { selection = .equipment(store.addPowerDistro()); gear = true }
                    Button("Other Equipment") { selection = .equipment(store.addOtherEquipment()); gear = true }
                } label: { Label("Add Gear", systemImage: "shippingbox") }
                    .fixedSize()
                    .help("Processors, distros and converters appear by themselves; drag them where they'll sit.")
                Button { importRoom() } label: { Label("Import Room…", systemImage: "building.2") }
                    .help("SketchUp: File ▸ Export ▸ 3D Model ▸ COLLADA (.dae), OBJ or USDZ")
                if store.project.room != nil {
                    Button { showRoomControls.toggle() } label: { Label("Room", systemImage: "slider.horizontal.3") }
                        .popover(isPresented: $showRoomControls, arrowEdge: .bottom) { RoomControls() }
                }
                Button { snapshot() } label: { Label("Snapshot", systemImage: "camera") }.help("Save the 3D view as PNG")
            }
            if store.project.walls.isEmpty {
                ContentUnavailableView("No Walls", systemImage: "cube.transparent", description: Text("Add a wall to see it in 3D."))
            } else {
                let opts = SceneOptions(mode: mode, runPaths: runPaths, cables: cables && gear, gear: gear, tags: tags, person: person)
                LEDSceneView(input: SceneInput(project: store.project, report: store.report, placed: gear ? store.placed : [],
                                               cables: opts.cables ? Schedules.cables(store.project, store.report, walls: store.project.walls) : [],
                                               options: opts, selectedWall: selectedWall, selectedGear: selectedGear),
                             controller: controller, actions: actions)
                    .overlay(alignment: .bottomLeading) { hint }
            }
        }
    }

    private var selectedWall: UUID? { if case .wall(let id) = selection { return id }; return nil }
    private var selectedGear: UUID? { if case .equipment(let id) = selection { return id }; return nil }

    private var hint: some View {
        Text(selectedWall.flatMap { id in store.project.walls.first { $0.id == id } }.map { $0.attach == nil ? "Drag the selected wall to move it · ⌥-drag raises it · R / ⇧R rotates" : "Attached walls follow their parent" }
             ?? "Drag gear across the floor · ⌥-drag raises it · R / ⇧R rotates · ⌘ turns off snapping · ⌫ resets")
            .font(.caption).foregroundStyle(.secondary)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
            .padding(10)
            .allowsHitTesting(false)
    }

    private var actions: SceneActions {
        SceneActions(
            pickWall: { id in selection = .wall(id); store.focusWallID = id },
            pickGear: { id in selection = .equipment(id) },
            clear: { selection = .project },
            moveGear: { id, pos, yaw in if let item = store.placedItem(id) { store.move(item, to: pos, yaw: yaw) } },
            moveWall: { id, pos, yaw in store.updateWall(id) { $0.position = pos; $0.yaw = yaw } },
            removeGear: { id in store.removeEquipment(id) },
            snap: store.project.settings.units == .metric ? 0.25 : 0.1524)
    }

    private func importRoom() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["dae", "obj", "usdz", "usd", "usda", "usdc", "scn", "stl", "ply", "abc"].compactMap { UTType(filenameExtension: $0) }
        panel.message = "Choose a room model. From SketchUp: File ▸ Export ▸ 3D Model ▸ COLLADA (.dae)."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let node = RoomLoader.load(url) else { store.alert("Couldn't read \(url.lastPathComponent)", "Try exporting COLLADA (.dae) or OBJ from SketchUp."); return }
        // SketchUp exports are usually inches: a model hundreds of units across is not in meters.
        let (minB, maxB) = node.boundingBox
        let span = max(maxB.x - minB.x, maxB.y - minB.y, maxB.z - minB.z)
        store.project.room = RoomModelRef(path: url.path, scale: span > 300 ? 0.0254 : 1)
        showRoomControls = true
    }

    private func snapshot() {
        guard let img = controller.snapshot(), let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(store.project.name) 3D.png"
        if panel.runModal() == .OK, let url = panel.url { try? png.write(to: url) }
    }
}

// MARK: - Room model

enum RoomLoader {
    static var cache: [String: SCNNode] = [:]
    static func load(_ url: URL) -> SCNNode? {
        if let n = cache[url.path] { return n.clone() }
        let scene: SCNScene?
        if ["obj", "stl", "ply"].contains(url.pathExtension.lowercased()) {
            scene = SCNScene(mdlAsset: MDLAsset(url: url))
        } else {
            scene = try? SCNScene(url: url, options: [.convertToYUp: true, .checkConsistency: false])
        }
        guard let scene else { return nil }
        let root = SCNNode()
        for c in scene.rootNode.childNodes { root.addChildNode(c) }
        root.enumerateHierarchy { n, _ in n.geometry?.materials.forEach { $0.isDoubleSided = true } }
        cache[url.path] = root
        return root.clone()
    }
}

struct RoomControls: View {
    @EnvironmentObject private var store: ProjectStore
    var body: some View {
        if let room = store.project.room {
            let b = Binding(get: { store.project.room ?? room }, set: { store.project.room = $0 })
            Form {
                Text(URL(fileURLWithPath: room.path).lastPathComponent).font(.headline)
                Picker("Model units", selection: b.scale) {
                    Text("Meters").tag(1.0); Text("Centimeters").tag(0.01); Text("Millimeters").tag(0.001)
                    Text("Inches").tag(0.0254); Text("Feet").tag(0.3048)
                }
                NumberField(label: "Offset X", value: b.offset.x, unit: "m")
                NumberField(label: "Offset Y", value: b.offset.y, unit: "m")
                NumberField(label: "Offset Z", value: b.offset.z, unit: "m")
                NumberField(label: "Rotation", value: b.rotY, unit: "°")
                LabeledContent("Opacity") { Slider(value: b.opacity, in: 0.05...1) }
                Toggle("Show room", isOn: b.visible)
                Button("Remove Room", role: .destructive) { store.project.room = nil }
            }
            .formStyle(.grouped)
            .frame(width: 320)
        }
    }
}
