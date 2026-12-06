import Foundation

/// Sample projects: a small single wall and a large multi-input, multi-screen show for Novastar and for Brompton.
public enum Demos {
    public struct Entry: Identifiable, Sendable {
        public var id: String
        public var title: String
        public var summary: String
        public var make: @Sendable () -> LEDProject
    }

    public static let all: [Entry] = [
        Entry(id: "arena", title: "Arena Set (mixed)",
              summary: "IMAG, a curved center wall split across three processors, a header, NovaPro UHD on fiber and SX40s.",
              make: { LEDProject.demo() }),
        Entry(id: "novastar-small", title: "Novastar: Simple Wall",
              summary: "One 10×6 ground-stacked wall on a VX400 Pro, fed by a laptop.",
              make: novastarSmall),
        Entry(id: "novastar-large", title: "Novastar: Concert Stage",
              summary: "Curved upstage wall split across two NovaPro UHDs on fiber, flown IMAGs, a header, a stage floor and delay screens; media server, switcher and SDI inputs.",
              make: novastarLarge),
        Entry(id: "brompton-small", title: "Brompton: Simple Wall",
              summary: "One 10×5 ROE Black Pearl wall on a Tessera S4, fed by a laptop.",
              make: bromptonSmall),
        Entry(id: "brompton-large", title: "Brompton: Arena Show",
              summary: "Curved center wall on an SX40 with two XDs, IMAGs, a header and LED floor, delay towers on an S8; media server, switcher and computer inputs.",
              make: bromptonLarge),
    ]

    public static func entry(_ id: String) -> Entry? { all.first { $0.id == id } }

    // MARK: Shared

    private static func base(_ name: String, client: String, venue: String) -> LEDProject {
        var p = LEDProject()
        p.name = name
        p.client = client
        p.venue = venue
        p.designer = "LED Wall Tool"
        p.titleBlock.company = "Your Company"
        p.titleBlock.showDates = "Load-in Day 1"
        p.settings.voltage = .v208
        return p
    }

    private static func panel(_ p: inout LEDProject, _ name: String) -> UUID {
        let t = PanelType(PanelLibrary.named(name))
        p.panelTypes.append(t)
        return t.id
    }

    private static func finish(_ p: inout LEDProject) {
        let fit = Comp.fit(Comp.rects(p, Analysis.analyze(p)))
        p.comp.width = fit.0; p.comp.height = fit.1
    }

    /// Stores positions for every processor in a row ("video world"), so the 3D view and cable lengths start realistic.
    private static func videoWorld(_ p: inout LEDProject, at origin: Vec3, spacing: Double = 0.9) {
        for (i, pr) in p.processors.enumerated() {
            let k = EquipmentKind.processor(pr.id)
            guard let id = Equipment.stableID(k) else { continue }
            p.place(k, id: id, at: Vec3(origin.x + Double(i) * spacing, origin.y, origin.z), yaw: 90)
        }
    }

    private static func powerDistro(_ p: inout LEDProject, _ name: String, at pos: Vec3, walls: [UUID]) {
        var e = Equipment(kind: .powerDistro, name: name, position: pos)
        e.walls = walls
        p.equipment.append(e)
    }

    // MARK: Novastar

    /// A laptop into a VX400 Pro driving one ground-stacked wall: the smallest useful job.
    @Sendable public static func novastarSmall() -> LEDProject {
        var p = base("Novastar Simple Wall", client: "Demo Corporate", venue: "Hotel Ballroom")
        p.settings.breakerAmps = 20
        let pl29 = panel(&p, "Absen Polaris PL2.9 V10")

        let laptop = MediaServer(name: "Playback Laptop", kind: .computer)
        p.servers = [laptop]

        var vx = Processor(index: 0, model: .novaVX400Pro)
        vx.name = "VX400 Pro"
        vx.sourceID = laptop.id
        vx.inputW = 1920; vx.inputH = 1080
        p.processors = [vx]

        var wall = Wall(name: "Main Screen", colorHex: Wall.palette[0], panelTypeID: pl29, cols: 10, rows: 6)
        wall.code = "MAIN"
        wall.position = Vec3(-2.5, 0.6, 0)
        wall.processorID = vx.id
        wall.extraKgPerPanel = 1.5
        p.walls = [wall]

        p.place(.processor(vx.id), id: Equipment.stableID(.processor(vx.id))!, at: Vec3(3.5, 0, -2), yaw: -90)
        finish(&p)
        return p
    }

    /// Concert stage: a curved 26×11 upstage wall split over two NovaPro UHDs on fiber (CVT10s, backup fiber),
    /// flown IMAGs on a VX1000 Pro from the switcher, a header on a VX600 Pro, a stage floor on a VX600 Pro,
    /// and two delay screens on a VX4S from an SDI feed.
    @Sendable public static func novastarLarge() -> LEDProject {
        var p = base("Novastar Concert Stage", client: "Demo Touring", venue: "Example Amphitheater")
        p.settings.socapex = true
        let upad = panel(&p, "Unilumin UPAD IV 2.6")
        let pl39xl = panel(&p, "Absen Polaris PL3.9 XL V10")
        let bm4 = panel(&p, "ROE Black Marble BM4 floor, matte")
        let pl39 = panel(&p, "Absen Polaris PL3.9 V10")

        var server = MediaServer(name: "Media Server", kind: .mediaServer)
        server.gpu = "NVIDIA RTX A6000 (4× DP)"
        var switcher = MediaServer(name: "IMAG Switcher", kind: .switcher)
        switcher.gpu = "Live production switcher"
        switcher.outputs = [VideoOutput(w: 3840, h: 2160)]
        var sdi = MediaServer(name: "Delay Feed", kind: .sdi)
        sdi.gpu = "1080p60"; sdi.outputs = [VideoOutput(w: 1920, h: 1080, hz: 60)]
        p.servers = [server, switcher, sdi]

        func proc(_ i: Int, _ m: ProcessorModel, _ name: String, _ src: MediaServer, _ out: Int) -> Processor {
            var pr = Processor(index: i, model: m)
            pr.name = name
            pr.sourceID = src.id; pr.sourceOutput = out
            return pr
        }
        var uhdA = proc(0, .novaUHD, "UHD A", server, 0)
        var uhdB = proc(1, .novaUHD, "UHD B", server, 1)
        for i in [0, 1] {
            var u = i == 0 ? uhdA : uhdB
            u.useFiber = true; u.fiberBackup = true
            if i == 0 { uhdA = u } else { uhdB = u }
        }
        let imag = proc(2, .novaVX1000Pro, "IMAG", switcher, 0)
        let hdr = proc(3, .novaVX600Pro, "Header", server, 2)
        let floor = proc(4, .novaVX600Pro, "Floor", server, 3)
        var delay = proc(5, .novaVX4S, "Delays", sdi, 0)
        delay.inputW = 1920; delay.inputH = 1080
        p.processors = [uhdA, uhdB, imag, hdr, floor, delay]

        // Upstage: 26×11 UPAD 2.6 (4992×2112), slight concave curve, split left/right across the two UHDs.
        var main = Wall(name: "Upstage", colorHex: Wall.palette[1], panelTypeID: upad, cols: 26, rows: 11)
        main.code = "US"
        main.colorHex2 = "C0571B"
        // The curve builds from the left edge; turning the wall by half of it makes it symmetric about center.
        main.colAngles = Array(repeating: 1.5, count: 25)
        main.yaw = 18.75
        main.position = Vec3(-6.35, 0.9, 0)
        main.extraKgPerPanel = 1.2
        main.processorID = uhdA.id
        main.assign(Set((13..<26).flatMap { c in (0..<11).map { Cell(c, $0) } }), to: uhdB.id)
        main.zones![0].canvasX = 0; main.zones![0].canvasY = 0
        main.power.pattern.fer = 2

        // Header: 20×2 above the upstage wall, tilted toward the audience.
        var header = Wall(name: "Header", colorHex: Wall.palette[3], panelTypeID: upad, cols: 20, rows: 2)
        header.code = "HDR"
        header.attach = Attachment(wallID: main.id, edge: .top, angle: 12, offset: 1.5)
        header.rigging = .flown
        header.processorID = hdr.id

        // IMAG: 12×5 PL3.9 XL each (6 m × 5 m), flown and angled in, both on one VX1000 Pro.
        var left = Wall(name: "IMAG SL", colorHex: Wall.palette[0], panelTypeID: pl39xl, cols: 12, rows: 5)
        left.code = "ISL"
        left.position = Vec3(-15.5, 2.5, 2.5); left.yaw = 20; left.rigging = .flown
        left.processorID = imag.id
        var right = Wall(name: "IMAG SR", colorHex: Wall.palette[2], panelTypeID: pl39xl, cols: 12, rows: 5)
        right.code = "ISR"
        right.position = Vec3(9.86, 2.5, 0.45); right.yaw = -20; right.rigging = .flown
        right.processorID = imag.id
        right.canvasX = 1536

        // Stage floor: 14×6 BM4 tiles laid flat downstage of the wall.
        var deck = Wall(name: "Stage Floor", colorHex: Wall.palette[5], panelTypeID: bm4, cols: 14, rows: 6)
        deck.code = "FLR"
        deck.position = Vec3(-4.27, 0.15, 5.5); deck.pitch = -90
        deck.processorID = floor.id

        // Delays: two 6×4 PL3.9 screens at the back of house, same picture from one SDI feed.
        var d1 = Wall(name: "Delay L", colorHex: Wall.palette[4], panelTypeID: pl39, cols: 6, rows: 4)
        d1.code = "DL"
        d1.position = Vec3(-14, 3, 20); d1.rigging = .flown
        d1.processorID = delay.id
        var d2 = Wall(name: "Delay R", colorHex: Wall.palette[6], panelTypeID: pl39, cols: 6, rows: 4)
        d2.code = "DR"
        d2.position = Vec3(11, 3, 20); d2.rigging = .flown
        d2.processorID = delay.id
        d2.canvasX = 768

        p.walls = [main, header, left, right, deck, d1, d2]

        videoWorld(&p, at: Vec3(-17, 0, -4))
        powerDistro(&p, "Upstage Distro", at: Vec3(-1, 0, -2.5), walls: [main.id, header.id, deck.id])
        powerDistro(&p, "IMAG Distro", at: Vec3(-14, 0, -2), walls: [left.id, right.id])
        powerDistro(&p, "FOH Distro", at: Vec3(-1.5, 0, 18), walls: [d1.id, d2.id])
        finish(&p)
        return p
    }

    // MARK: Brompton

    /// A laptop into a Tessera S4 driving one ROE Black Pearl wall.
    @Sendable public static func bromptonSmall() -> LEDProject {
        var p = base("Brompton Simple Wall", client: "Demo Corporate", venue: "Conference Center")
        let bp2 = panel(&p, "ROE Black Pearl BP2 V2")

        let laptop = MediaServer(name: "Playback Laptop", kind: .computer)
        p.servers = [laptop]

        var s4 = Processor(index: 0, model: .bromptonS4)
        s4.name = "Tessera S4"
        s4.sourceID = laptop.id
        s4.inputW = 1920; s4.inputH = 1080
        p.processors = [s4]

        var wall = Wall(name: "Main Screen", colorHex: Wall.palette[1], panelTypeID: bp2, cols: 10, rows: 5)
        wall.code = "MAIN"
        wall.position = Vec3(-2.5, 0.6, 0)
        wall.processorID = s4.id
        wall.extraKgPerPanel = 1.5
        p.walls = [wall]

        p.place(.processor(s4.id), id: Equipment.stableID(.processor(s4.id))!, at: Vec3(3.5, 0, -2), yaw: -90)
        finish(&p)
        return p
    }

    /// Arena show: a curved 21×11 Black Pearl center wall on an SX40 with XDs and backup, Carbon CB3 IMAGs on a
    /// second SX40 from the switcher, a header and a BM4 floor sharing a third SX40, and two delay towers on an S8
    /// fed by a computer.
    @Sendable public static func bromptonLarge() -> LEDProject {
        var p = base("Brompton Arena Show", client: "Demo Live", venue: "Example Arena")
        p.settings.socapex = true
        let bp2 = panel(&p, "ROE Black Pearl BP2 V2")
        let cb3 = panel(&p, "ROE Carbon CB3 MKII")
        let bm4 = panel(&p, "ROE Black Marble BM4 floor, glass")
        let pl39xl = panel(&p, "Absen Polaris PL3.9 XL V10")

        var server = MediaServer(name: "Media Server", kind: .mediaServer)
        server.gpu = "NVIDIA RTX A6000 (4× DP)"
        var switcher = MediaServer(name: "IMAG Switcher", kind: .switcher)
        switcher.gpu = "Live production switcher"
        switcher.outputs = [VideoOutput(w: 3840, h: 2160)]
        var computer = MediaServer(name: "Delay Computer", kind: .computer)
        computer.gpu = "Mac Studio"
        p.servers = [server, switcher, computer]

        func proc(_ i: Int, _ m: ProcessorModel, _ name: String, _ src: MediaServer, _ out: Int) -> Processor {
            var pr = Processor(index: i, model: m)
            pr.name = name
            pr.sourceID = src.id; pr.sourceOutput = out
            return pr
        }
        var center = proc(0, .bromptonSX40, "SX40 Center", server, 0)
        center.inputW = 3696; center.inputH = 1936
        center.distros = 2
        let imag = proc(1, .bromptonSX40, "SX40 IMAG", switcher, 0)
        let aux = proc(2, .bromptonSX40, "SX40 Header + Floor", server, 1)
        var delay = proc(3, .bromptonS8, "S8 Delays", computer, 0)
        delay.inputW = 1920; delay.inputH = 1080
        p.processors = [center, imag, aux, delay]

        // Center: 21×11 BP2 V2 (3696×1936), concave.
        var main = Wall(name: "Center", colorHex: Wall.palette[0], panelTypeID: bp2, cols: 21, rows: 11)
        main.code = "CTR"
        main.colorHex2 = "1F3F8F"
        main.colAngles = Array(repeating: 2, count: 20)
        main.yaw = 20
        main.position = Vec3(-5.1, 0.9, 0)
        main.extraKgPerPanel = 1.2
        main.processorID = center.id
        main.power.pattern.fer = 2

        // Header: 21×2 on top of the center wall.
        var header = Wall(name: "Header", colorHex: Wall.palette[3], panelTypeID: bp2, cols: 21, rows: 2)
        header.code = "HDR"
        header.attach = Attachment(wallID: main.id, edge: .top, angle: 10)
        header.rigging = .flown
        header.processorID = aux.id

        // Floor: 14×6 BM4 glass tiles (1792×768) downstage, on the same SX40 as the header.
        var deck = Wall(name: "LED Floor", colorHex: Wall.palette[5], panelTypeID: bm4, cols: 14, rows: 6)
        deck.code = "FLR"
        deck.position = Vec3(-4.27, 0.15, 5.0); deck.pitch = -90
        deck.processorID = aux.id
        deck.canvasY = 352 + 64

        // IMAG: 10×4 Carbon CB3 each (6 m × 4.8 m), flown and angled in.
        var left = Wall(name: "IMAG L", colorHex: Wall.palette[2], panelTypeID: cb3, cols: 10, rows: 4)
        left.code = "IL"
        left.position = Vec3(-15.5, 3, 2); left.yaw = 18; left.rigging = .flown
        left.processorID = imag.id
        var right = Wall(name: "IMAG R", colorHex: Wall.palette[4], panelTypeID: cb3, cols: 10, rows: 4)
        right.code = "IR"
        right.position = Vec3(9.79, 3, 0.15); right.yaw = -18; right.rigging = .flown
        right.processorID = imag.id
        right.canvasX = 1600

        // Delay towers: 4×3 PL3.9 XL (2 m × 3 m) each, ground stacked, at the back of the floor.
        var d1 = Wall(name: "Delay Tower L", colorHex: Wall.palette[6], panelTypeID: pl39xl, cols: 4, rows: 3)
        d1.code = "DTL"
        d1.position = Vec3(-12, 0.5, 22)
        d1.processorID = delay.id
        var d2 = Wall(name: "Delay Tower R", colorHex: Wall.palette[7], panelTypeID: pl39xl, cols: 4, rows: 3)
        d2.code = "DTR"
        d2.position = Vec3(10, 0.5, 22)
        d2.processorID = delay.id
        d2.canvasX = 512

        p.walls = [main, header, deck, left, right, d1, d2]

        videoWorld(&p, at: Vec3(-16, 0, -4))
        powerDistro(&p, "Stage Distro", at: Vec3(0, 0, -2.5), walls: [main.id, header.id, deck.id])
        powerDistro(&p, "IMAG Distro", at: Vec3(-13, 0, -2), walls: [left.id, right.id])
        powerDistro(&p, "FOH Distro", at: Vec3(-1, 0, 20), walls: [d1.id, d2.id])
        finish(&p)
        return p
    }
}
