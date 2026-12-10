import XCTest
import simd
@testable import WallKit

final class WallKitTests: XCTestCase {
    func testStarterProjectIsFullyConnected() {
        let p = LEDProject.starter()
        let rep = Analysis.analyze(p)
        let wr = rep.walls[p.walls[0].id]!
        XCTAssertEqual(wr.panelCount, 128)
        XCTAssertEqual(wr.dataCap, 14)               // 525,000 px / (192×192)
        XCTAssertEqual(wr.powerCap, 27)              // 208 V × 20 A × 80% / 120 W
        XCTAssertEqual(wr.dataRuns.reduce(0) { $0 + $1.cells.count }, 128)
        XCTAssertTrue(rep.issues.filter { $0.level == .error }.isEmpty, "\(rep.issues.map(\.message))")
    }

    func testPortLabelsUseHouseConvention() {
        var proc = Processor(index: 0)
        XCTAssertEqual(proc.distros, 2)
        XCTAssertEqual(proc.portLabel(0), "1A-1")
        XCTAssertEqual(proc.portLabel(12), "1B-3")
        proc.model = .novaMX30
        XCTAssertEqual(proc.portLabel(2), "1-P3")
    }

    func testOverCapacityIsFlagged() {
        var p = LEDProject.starter()
        p.walls[0].cols = 40; p.walls[0].rows = 12   // 480 panels > 2 XDs worth of ports
        let rep = Analysis.analyze(p)
        XCTAssertTrue(rep.issues.contains { $0.level == .error && $0.message.contains("add distro 1C") }, "\(rep.issues.map(\.message))")
    }

    func testEveryPresetCoversEveryPanelOnce() {
        var wall = LEDProject.starter().walls[0]
        wall.disabled = [Cell(0, 7), Cell(15, 7)]
        for preset in PatternPreset.allCases {
            for chunk in Chunking.allCases {
                var pat = RunPattern(); pat.preset = preset; pat.chunk = chunk
                let runs = Routing.generate(wall, cap: 14, pattern: pat)
                let all = runs.flatMap { $0 }
                XCTAssertEqual(all.count, wall.panelCount, "\(preset) \(chunk)")
                XCTAssertEqual(Set(all).count, all.count, "\(preset) \(chunk) duplicates")
                XCTAssertTrue(runs.allSatisfy { $0.count <= 14 }, "\(preset) \(chunk) over cap")
            }
        }
    }

    func testHeaderFollowsCurvedParent() {
        var p = LEDProject.starter()
        p.walls[0].colAngles = p.walls[0].colAngles.map { _ in 5 }
        var header = Wall(name: "Header", colorHex: "FF9F43", panelTypeID: p.walls[0].panelTypeID, cols: 16, rows: 2)
        header.attach = Attachment(wallID: p.walls[0].id, edge: .top, angle: 0)
        p.walls.append(header)
        let g = Geometry.compute(p)
        let parentTop = g[p.walls[0].id]!.panel(9, 7).apply(SIMD3(0, 0.5, 0))
        let headerBottom = g[header.id]!.panel(9, 0).origin
        XCTAssertEqual(simd_distance(parentTop, headerBottom), 0, accuracy: 1e-9)
    }

    func testCornerWingMeetsParentEdge() {
        var p = LEDProject.starter()
        var wing = Wall(name: "R Wing", colorHex: "2ED573", panelTypeID: p.walls[0].panelTypeID, cols: 6, rows: 8)
        wing.attach = Attachment(wallID: p.walls[0].id, edge: .right, angle: 90)
        p.walls.append(wing)
        let g = Geometry.compute(p)
        let parentRight = g[p.walls[0].id]!.colFrames[16].origin
        XCTAssertEqual(simd_distance(parentRight, g[wing.id]!.colFrames[0].origin), 0, accuracy: 1e-9)
        // 90° concave: the wing runs toward the audience (+Z).
        XCTAssertGreaterThan(g[wing.id]!.colFrames[6].origin.z, 2.9)
    }

    func testRadiusAngleRoundTrip() {
        let a = Geometry.angle(forRadius: 10, panelWidth: 0.5)
        XCTAssertEqual(Geometry.radius(forAngle: a, panelWidth: 0.5), 10, accuracy: 1e-9)
    }

    func testProjectRoundTripsThroughJSON() throws {
        var p = LEDProject.starter()
        p.walls[0].disabled = [Cell(1, 1)]
        p.walls[0].data.custom = true
        p.walls[0].data.runs = [Run(cells: [Cell(0, 0), Cell(0, 1)], port: 3)]
        let back = try JSONDecoder().decode(LEDProject.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(back, p)
    }

    func testOlderProjectFilesStillOpen() throws {
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(LEDProject.starter())) as! [String: Any]
        json["titleBlock"] = nil; json["drawing"] = nil
        let p = try JSONDecoder().decode(LEDProject.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(p.drawing, DrawingOptions())
        XCTAssertEqual(p.walls.count, 1)
    }

    func testScheduleAndBOMCountsMatchRuns() {
        let p = LEDProject.starter()
        let rep = Analysis.analyze(p)
        let cables = Schedules.cables(p, rep, walls: p.walls)
        let wr = rep.walls[p.walls[0].id]!
        XCTAssertEqual(cables.filter { $0.medium == .cat }.count, wr.dataRuns.count)
        XCTAssertEqual(cables.filter { $0.medium == .trunk }.count, 2)          // SX40 → XD 1A, 1B
        let bom = Schedules.bom(p, rep, walls: p.walls, sparesPercent: 10)
        let panels = bom.first { $0.category == "LED" }!
        XCTAssertEqual(panels.qty, 128)
        XCTAssertEqual(panels.spares, 13)
        let jumpers = bom.first { $0.item.hasPrefix("Panel-to-panel data") }!
        XCTAssertEqual(jumpers.qty, 128 - wr.dataRuns.count)
    }

    func testWallSplitAcrossTwoProcessors() {
        var p = LEDProject.starter()
        let p2 = Processor(index: 1)
        p.processors.append(p2)
        p.walls[0].cols = 40; p.walls[0].rows = 10                    // too big for one SX40's 2 XDs
        p.walls[0].split = WallSplit(axis: .columns, sections: [WallSection(start: 20, processorID: p2.id)])
        let wall = p.walls[0]
        XCTAssertEqual(wall.feeds.map(\.cols), [0..<20, 20..<40])
        let rep = Analysis.analyze(p)
        let wr = rep.walls[wall.id]!
        // Every run stays inside one section and is labelled on that section's processor.
        for r in wr.dataRuns {
            XCTAssertTrue(r.cells.allSatisfy { wall.feedIndex($0) == r.feed })
            XCTAssertTrue(r.label.hasPrefix(r.feed == 0 ? "1" : "2"), r.label)
        }
        XCTAssertEqual(wr.dataRuns.reduce(0) { $0 + $1.cells.count }, 400)
        XCTAssertEqual(rep.processors[p2.id]!.slots.map(\.w), [20 * 192])
        XCTAssertEqual(rep.processors[p.processors[0].id]!.pixelsUsed + rep.processors[p2.id]!.pixelsUsed, wr.pixels)
        XCTAssertFalse(rep.issues.contains { $0.level == .error }, "\(rep.issues.map(\.message))")

        // A hand-wired run that crosses the split is flagged.
        p.walls[0].data.custom = true
        p.walls[0].data.runs = [Run(cells: [Cell(19, 0), Cell(20, 0)])]
        XCTAssertTrue(Analysis.analyze(p).issues.contains { $0.message.contains("crosses") })
    }

    func testWallSplitInsideOneCanvas() {
        var p = LEDProject.starter()
        let proc = p.processors[0]
        p.walls[0].cols = 6; p.walls[0].rows = 15                     // 1152 x 2880, too tall for a 2160 canvas
        var top = WallZone(processorID: proc.id, cells: Set((0..<6).flatMap { c in (8..<15).map { Cell(c, $0) } }))
        top.canvasX = 1152
        p.walls[0].zones = [top]
        let wall = p.walls[0]
        XCTAssertEqual(wall.feeds.count, 2)
        XCTAssertEqual(wall.processorIDs, [proc.id])
        let rep = Analysis.analyze(p)
        let wr = rep.walls[wall.id]!
        XCTAssertEqual(rep.processors[proc.id]!.slots.map(\.x).sorted(), [0, 1152])
        XCTAssertEqual(rep.processors[proc.id]!.pixelsUsed, wr.pixels)
        for r in wr.dataRuns { XCTAssertTrue(r.cells.allSatisfy { wall.feedIndex($0) == r.feed }) }
        XCTAssertFalse(rep.issues.contains { $0.level == .error }, "\(rep.issues.map(\.message))")

        // Changing the wall's processor takes the canvas pieces with it.
        let other = Processor(index: 1)
        p.processors.append(other)
        p.walls[0].setMainProcessor(other.id)
        XCTAssertEqual(p.walls[0].processorIDs, [other.id])
    }

    func testRiggingHardwareCounts() {
        var p = LEDProject.starter()                                  // 16 x 8
        let before = Analysis.analyze(p).walls[p.walls[0].id]!.kg
        p.walls[0].rigHardware = [RigItem(name: "Ground stack base", every: 3, perPoint: 1, kg: 20),
                                  RigItem(name: "Brace", every: 3, perPoint: 2, kg: 5)]
        let wall = p.walls[0]
        // Every third column plus the last one: C1, C4, C7, C10, C13, C16.
        XCTAssertEqual(wall.rigItems[0].attachColumns(wall), [0, 3, 6, 9, 12, 15])
        XCTAssertEqual(wall.rigItems[1].quantity(wall), 12)
        let rep = Analysis.analyze(p)
        XCTAssertEqual(rep.walls[wall.id]!.kg, before + 6 * 20 + 12 * 5, accuracy: 0.001)
        let bom = Schedules.bom(p, rep, walls: p.walls, sparesPercent: 10)
        XCTAssertEqual(bom.first { $0.item == "Ground stack base" }?.qty, 6)
        XCTAssertEqual(bom.first { $0.item == "Brace" }?.category, "Rigging")

        // Hand-picked columns win, and columns with every panel removed are skipped.
        p.walls[0].rigHardware![0].columns = [0, 7, 15]
        for r in 0..<8 { p.walls[0].disabled.insert(Cell(7, r)) }
        XCTAssertEqual(p.walls[0].rigItems[0].attachColumns(p.walls[0]), [0, 15])
    }

    func testCompStageLayoutUnrollsHeadersAndWings() {
        var p = LEDProject.starter()
        let main = p.walls[0]                                         // 16×8 of 192 px → 3072×1536
        var header = Wall(name: "Header", colorHex: "FF9F43", panelTypeID: main.panelTypeID, cols: 16, rows: 2)
        header.attach = Attachment(wallID: main.id, edge: .top, angle: 0)
        var wing = Wall(name: "Wing", colorHex: "2ED573", panelTypeID: main.panelTypeID, cols: 4, rows: 4)
        wing.attach = Attachment(wallID: main.id, edge: .right, angle: 90)
        p.walls += [header, wing]
        let rects = Dictionary(uniqueKeysWithValues: Comp.rects(p, Analysis.analyze(p)).map { ($0.wallID, $0) })
        XCTAssertEqual(rects[header.id].map { [$0.x, $0.y] }, [0, 0])
        XCTAssertEqual(rects[main.id].map { [$0.x, $0.y] }, [0, 384])
        XCTAssertEqual(rects[wing.id].map { [$0.x, $0.y, $0.w] }, [3072, 384 + 1536 - 768, 768])
        XCTAssertTrue(Comp.fit(Array(rects.values)) == (3840, 1920))

        p.walls[2].comp = CompPlacement(x: 0, y: 0, hidden: true)
        XCTAssertEqual(Comp.rects(p, Analysis.analyze(p)).count, 2)
        XCTAssertEqual(Comp.slices(p, Analysis.analyze(p)).first { $0.wallID == main.id }?.output, 1)
    }

    func testPaintedZonesCenterSplitPlusBottomRows() {
        var p = LEDProject.starter()                                  // 16×8
        let p2 = Processor(index: 1), p3 = Processor(index: 2)
        p.processors += [p2, p3]
        var w = p.walls[0]
        w.assign(Set((8..<16).flatMap { c in (0..<8).map { Cell(c, $0) } }), to: p2.id)   // right half → 2
        w.assign(Set((0..<16).flatMap { c in (0..<2).map { Cell(c, $0) } }), to: p3.id) // bottom 2 rows → 3
        p.walls[0] = w
        let feeds = w.feeds
        XCTAssertEqual(feeds.map(\.cells.count), [48, 48, 32])
        XCTAssertEqual(feeds[1].rows, 2..<8)
        XCTAssertEqual(feeds[2].cols, 0..<16)
        let rep = Analysis.analyze(p)
        let wr = rep.walls[w.id]!
        for r in wr.dataRuns { XCTAssertTrue(r.cells.allSatisfy { feeds[r.feed].contains($0) }) }
        XCTAssertEqual(wr.dataRuns.reduce(0) { $0 + $1.cells.count }, 128)
        XCTAssertEqual(rep.processors[p3.id]!.slots.first.map { [$0.w, $0.h] }, [16 * 192, 2 * 192])
        XCTAssertEqual(Set(wr.dataRuns.map { $0.label.prefix(1) }), ["1", "2", "3"])

        // Handing panels back to the wall's own processor shrinks the zone.
        w.assign(Set((0..<16).map { Cell($0, 0) }), to: w.processorID)
        XCTAssertEqual(w.feeds.map(\.cells.count), [64, 48, 16])
    }

    func testDemoProjectHasNoErrors() {
        let p = LEDProject.demo()
        let rep = Analysis.analyze(p)
        XCTAssertEqual(rep.errorCount, 0, "\(rep.issues.map(\.message))")
        XCTAssertEqual(rep.walls[p.walls[1].id]!.feeds.count, 3)
    }

    // MARK: 1.1

    func testNovaProUHDFiberToCVT10WithBackupsAndBackfeed() {
        var p = LEDProject.starter()
        p.processors[0].model = .novaUHD
        p.processors[0].useFiber = true
        p.processors[0].fiberBackup = true
        p.processors[0].backup = true
        // 16×8 UPAD at 650k px/port → 8 runs of 16: exactly OPT1.
        let rep = Analysis.analyze(p)
        let pr = rep.processors[p.processors[0].id]!
        XCTAssertEqual(pr.spec.directPorts, 16)
        XCTAssertEqual(pr.spec.maxPixels, 10_400_000)
        let cables = Schedules.cables(p, rep, walls: p.walls)
        let runs = rep.walls[p.walls[0].id]!.dataRuns
        // Ports 1–8 ride OPT1; with backup on, only 8 ports are usable, so one CVT10.
        XCTAssertTrue(runs.allSatisfy { $0.converter?.hasPrefix("CVT10 1-1") == true }, "\(runs.map(\.converter))")
        XCTAssertEqual(cables.filter { $0.medium == .fiber }.map(\.from), ["1-OPT1"])
        XCTAssertEqual(cables.filter { $0.medium == .fiberBackup }.map(\.from), ["1-OPT3"])
        XCTAssertEqual(cables.filter { $0.medium == .cat }.count, runs.count)
        XCTAssertEqual(cables.filter { $0.medium == .backfeed }.count, runs.count)
        XCTAssertEqual(runs.first?.label, "1-P1")
        XCTAssertEqual(runs.first?.backfeedLabel, "1-P9")
        let bom = Schedules.bom(p, rep, walls: p.walls, sparesPercent: 0)
        XCTAssertEqual(bom.first { $0.item.contains("CVT10") }?.qty, 1)
    }

    func testModeOverrideSetsPortCapacity() {
        var p = LEDProject.starter()
        var spec = ProcessorModel.custom.spec
        spec.directPorts = 16; spec.maxPixels = 10_400_000
        spec.modeOverrides = [PortModeOverride(frameRate: 120, bitDepth: 10, receivingCard: "A8s", portPixels: 200_000)]
        p.processors[0].profile = spec
        p.processors[0].receivingCard = "a8s"
        p.settings.frameRate = 120; p.settings.bitDepth = 10
        XCTAssertEqual(Analysis.portCapacity(p, p.processors[0]), 200_000)
        p.settings.bitDepth = 8                                         // no longer matches → scaled default
        XCTAssertEqual(Analysis.portCapacity(p, p.processors[0]), 325_000)
        // Profiles round-trip and older spec JSON without the new fields still decodes.
        let data = try! JSONEncoder().encode([ProcessorProfile(spec)])
        XCTAssertEqual(try! JSONDecoder().decode([ProcessorProfile].self, from: data).first?.spec, spec)
        let old = #"{"vendor":"X","name":"Old","maxInputW":1920,"maxInputH":1080,"maxPixels":2000000,"directPorts":4,"trunks":0,"distributorName":"","portsPerDistributor":0,"portPixels":650000,"halfAbove8Bit":true}"#
        XCTAssertEqual(try! JSONDecoder().decode(ProcessorSpec.self, from: Data(old.utf8)).opticalPorts, 0)
    }

    func testTwoFersAndSocapex() {
        var p = LEDProject.starter()                                    // 16×8 UPAD, 27 per 20 A @ 208 V
        p.panelTypes[0].spec.maxPerPowerLink = 10
        p.walls[0].power.pattern.fer = 2
        p.settings.socapex = true
        let rep = Analysis.analyze(p)
        let wr = rep.walls[p.walls[0].id]!
        XCTAssertEqual(wr.fer, 2)
        XCTAssertTrue(wr.powerRuns.allSatisfy { $0.cells.count <= 20 && $0.legs.allSatisfy { $0.count <= 10 } })
        XCTAssertEqual(wr.powerRuns.reduce(0) { $0 + $1.cells.count }, 128)
        XCTAssertEqual(wr.powerRuns.first?.legLabel(1), "MW-C1b")
        XCTAssertEqual(wr.powerRuns.first?.soca, "MW-S1 · 1")
        XCTAssertFalse(rep.issues.contains { $0.level == .error && $0.kind == .power }, "\(rep.issues.map(\.message))")
        let bom = Schedules.bom(p, rep, walls: p.walls, sparesPercent: 0)
        XCTAssertNotNil(bom.first { $0.item == "2-fer" })
        XCTAssertEqual(bom.first { $0.item.hasPrefix("Socapex multicable") }?.qty, Int(ceil(Double(wr.powerRuns.count) / 6)))
    }

    func testFerOnOneCircuit() {
        var p = LEDProject.starter()
        let before = Analysis.analyze(p).walls[p.walls[0].id]!.powerRuns
        p.walls[0].power.ferOverrides = [2: 3]                         // 3-fer on MW-C3 only
        let after = Analysis.analyze(p).walls[p.walls[0].id]!.powerRuns
        XCTAssertEqual(after.count, before.count)
        XCTAssertEqual(after[2].legs.count, 3)
        XCTAssertEqual(Set(after[2].cells), Set(before[2].cells))       // same panels, now three chains
        XCTAssertEqual(after[2].legLabel(2), "MW-C3c")
        XCTAssertTrue(after.enumerated().allSatisfy { $0.offset == 2 || $0.element.legs.count == 1 })
        // Works on hand-wired power too.
        p.walls[0].power.custom = true
        p.walls[0].power.runs = before.map { Run(cells: $0.cells) }
        p.walls[0].power.ferOverrides = [0: 2]
        XCTAssertEqual(Analysis.analyze(p).walls[p.walls[0].id]!.powerRuns[0].legs.count, 2)
    }

    func testInputsKeepOldFilesAndDefaultByKind() throws {
        // A file from before 1.2 has no input kind: it was a media server.
        var p = LEDProject.starter()
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
        var servers = json["servers"] as! [[String: Any]]
        servers[0].removeValue(forKey: "kind")
        json["servers"] = servers
        let old = try JSONDecoder().decode(LEDProject.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.servers[0].inputKind, .mediaServer)
        XCTAssertEqual(old.servers[0].outputLabel(1), "Output 2")

        let sdi = MediaServer(name: "Camera", kind: .sdi)
        XCTAssertEqual(sdi.outputs.count, 1)
        XCTAssertEqual(sdi.outputs[0].hz, 59.94)
        XCTAssertEqual(sdi.outputLabel(0), "SDI 1")
        XCTAssertEqual(MediaServer(name: "Laptop", kind: .computer).outputs.map(\.w), [1920])

        // Only media servers run a mosaic: a two-output SDI source gets no mosaic warning and no desktop.
        var two = MediaServer(name: "Router", kind: .sdi)
        two.outputs.append(two.outputs[0]); two.mosaicCols = 1; two.mosaicRows = 1
        XCTAssertFalse(two.usesMosaic)
        XCTAssertEqual(Analysis.mosaic(two).map(\.x), [0, 1920])                 // side by side, not stacked
        var q = LEDProject.starter(); q.servers = [two]
        XCTAssertFalse(Analysis.analyze(q).issues.contains { $0.message.contains("mosaic") })
        var ms = MediaServer(name: "MS", kind: .mediaServer); ms.mosaicCols = 1; ms.mosaicRows = 1
        q.servers = [ms]
        XCTAssertTrue(Analysis.analyze(q).issues.contains { $0.message.contains("mosaic") })

        // A one-output computer feeding a processor round-trips with its kind.
        p.servers = [MediaServer(name: "Laptop", kind: .computer)]
        p.processors[0].sourceID = p.servers[0].id
        p.processors[0].sourceOutput = 0
        let back = try JSONDecoder().decode(LEDProject.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(back.servers[0].kind, .computer)
        XCTAssertEqual(Analysis.analyze(back).servers[p.servers[0].id]?.cells.count, 1)
    }

    func testNovastarH5Cards() {
        let a = ProcessorModel.novaH5_20RJ45.spec, b = ProcessorModel.novaH5_16RJ45Fiber.spec, c = ProcessorModel.novaH5_4Fiber.spec
        XCTAssertEqual([a.directPorts, b.directPorts, c.directPorts], [20, 16, 32])
        XCTAssertEqual([a.maxPixels, b.maxPixels, c.maxPixels], [13_000_000, 10_400_000, 20_800_000])
        XCTAssertFalse(a.hasOptical)
        XCTAssertEqual(b.opticalPorts * b.portsPerOptical, b.directPorts)
        XCTAssertEqual(c.opticalPorts * c.portsPerOptical, c.directPorts)
        XCTAssertTrue(ProcessorModel.byVendor.first { $0.0 == "Novastar" }!.1.contains(.novaH5_4Fiber))
    }

    func testColorlightAndNewPanelsInCatalog() {
        let z6 = ProcessorModel.clZ6ProG2.spec
        XCTAssertTrue(z6.hasOptical)
        XCTAssertEqual(z6.opticalPorts * z6.portsPerOptical, z6.directPorts)
        XCTAssertTrue(ProcessorModel.byVendor.contains { $0.0 == "Colorlight" })
        XCTAssertNotNil(PanelLibrary.all.first { $0.mfr == "Artfox" && $0.name.hasPrefix("Flex Pro P2.9L") })
        XCTAssertTrue(PanelLibrary.all.filter { $0.mfr == "Artfox" }.allSatisfy(\.needsCheck))   // no published power
        XCTAssertNotNil(PanelLibrary.all.first { $0.mfr == "Imagine Screens" })
        // Every library panel has a pitch that matches its size within a few percent on both axes.
        for s in PanelLibrary.all {
            let px = s.mmW / Double(s.pxW), py = s.mmH / Double(s.pxH)
            XCTAssertEqual(px, py, accuracy: px * 0.04, "\(s.mfr) \(s.name)")
        }
        // Names are unique within a manufacturer (menus and My Panels key on them).
        let keys = PanelLibrary.all.map { "\($0.mfr)|\($0.name)" }
        XCTAssertEqual(Set(keys).count, keys.count)
    }

    // MARK: 1.3

    func testDefaultEquipmentForEveryDistroInUse() {
        let p = LEDProject.starter()
        let rep = Analysis.analyze(p)
        let placed = Placement.resolve(p, rep)
        let proc = p.processors[0].id
        XCTAssertEqual(Set(placed.map(\.kind)), [.processor(proc), .distro(proc, 0), .distro(proc, 1), .powerDistro])
        XCTAssertTrue(placed.allSatisfy { !$0.placed })
        // Defaults keep their ids between passes, so the 3D view can select them.
        XCTAssertEqual(Placement.resolve(p, rep).map(\.id), placed.map(\.id))
        // Distros sit behind the wall (walls face +Z).
        let xd = placed.first { $0.kind == .distro(proc, 0) }!
        XCTAssertLessThan(xd.item.position.z, 0)
    }

    func testCableLengthsEstimateOverrideAndOff() {
        var p = LEDProject.starter()
        let rep = Analysis.analyze(p)
        let cat = Schedules.cables(p, rep, walls: p.walls).filter { $0.medium == .cat }
        XCTAssertTrue(cat.allSatisfy { $0.length != nil && $0.lengthEstimated })
        // Every estimate is rounded up to a stock length in feet.
        for l in cat {
            let ft = l.length! / 0.3048
            XCTAssertTrue(CableLengths.stock(.cat, .imperial).contains { abs($0 - ft) < 1e-6 }, "\(ft)")
            XCTAssertGreaterThanOrEqual(l.length!, l.estimate!)
        }
        XCTAssertEqual(Set(cat.map(\.key)).count, cat.count)

        p.cableOverrides[cat[0].key] = 30 * 0.3048
        let over = Schedules.cables(p, Analysis.analyze(p), walls: p.walls).first { $0.key == cat[0].key }!
        XCTAssertEqual(over.length!, 30 * 0.3048, accuracy: 1e-9)
        XCTAssertFalse(over.lengthEstimated)

        p.settings.cableLengths = false
        XCTAssertTrue(Schedules.cables(p, Analysis.analyze(p), walls: p.walls).allSatisfy { $0.length == nil })
    }

    func testMovingADistroChangesItsLengths() {
        var p = LEDProject.starter()
        let proc = p.processors[0].id
        let key = Schedules.cables(p, Analysis.analyze(p), walls: p.walls).first { $0.medium == .cat }!.key
        let id = Equipment.stableID(.distro(proc, 0))!
        p.place(.distro(proc, 0), id: id, at: Vec3(40, 0, -40), yaw: 0)
        XCTAssertEqual(p.equipment.count, 1)
        XCTAssertEqual(p.equipment[0].id, id)
        let far = Schedules.cables(p, Analysis.analyze(p), walls: p.walls).first { $0.key == key }!
        XCTAssertGreaterThan(far.length!, 50 * 0.3048)
        let back = try! JSONDecoder().decode(LEDProject.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(back, p)
    }

    func testStockRoundingAndParsing() {
        var s = ProjectSettings()
        XCTAssertEqual(CableLengths.roundUp(4 * 0.3048, .cat, s) / 0.3048, 5, accuracy: 1e-9)
        XCTAssertEqual(CableLengths.roundUp(400 * 0.3048, .cat, s) / 0.3048, 400, accuracy: 1e-9)   // past stock: next 5
        s.units = .metric
        XCTAssertEqual(CableLengths.roundUp(11, .cat, s), 15)
        XCTAssertEqual(CableLengths.text(25 * 0.3048, .imperial), "25′")
        XCTAssertEqual(CableLengths.parse("25'", .metric)!, 25 * 0.3048, accuracy: 1e-9)
        XCTAssertEqual(CableLengths.parse("7.5", .metric), 7.5)
    }

    func testLabelRecordsAndTemplates() {
        var p = LEDProject.starter()
        p.titleBlock.company = "Fuse"
        p.walls[0].colorHex2 = "AAAAAA"
        let rep = Analysis.analyze(p)
        var f = Labels.Filter(); f.media = [.cat]; f.copies = 2
        let recs = Labels.records(p, rep, f)
        XCTAssertEqual(recs.count, rep.walls[p.walls[0].id]!.dataRuns.count * 2)
        let r = recs[0]
        XCTAssertEqual(Labels.fill("{port} · {wall}", r), "1A-1 · Main Wall")
        XCTAssertEqual(Labels.fill("{company} {nope}", r), "Fuse {nope}")
        XCTAssertEqual(Labels.fill("{port} · {soca} spare · {wall}", r), "1A-1 · Main Wall")   // empty field drops its part
        XCTAssertEqual(Labels.color(.screen, r), p.walls[0].colorHex)
        XCTAssertEqual(Labels.color(.screen2, r), "AAAAAA")
        XCTAssertEqual(Labels.color(.fiberCore(0), r), "1F6FEB")                 // XD A: cores 1-2, blue/orange
        XCTAssertEqual(r.values["cores"], "1-2")
        XCTAssertEqual(Labels.contrast(on: "000000"), "FFFFFF")
        XCTAssertEqual(LabelTemplate.builtIns.map(\.id), LabelTemplate.builtIns.map(\.id))
        XCTAssertTrue(LabelTemplate.builtIns.allSatisfy(\.isBuiltIn))
        let t = LabelTemplate.cableFlag
        XCTAssertEqual(try JSONDecoder().decode(LabelTemplate.self, from: JSONEncoder().encode(t)), t)
    }

    func testAverySheetMath() {
        let s = LabelSheet.preset("avery-5160")!
        XCTAssertEqual(s.perSheet, 30)
        let last = s.frame(29)
        // Right margin mirrors the left one and the last row ends half an inch from the bottom.
        XCTAssertEqual(s.pageW - (last.x + last.w), s.left, accuracy: 0.01)
        XCTAssertEqual(s.pageH - (last.y + last.h), 12.7, accuracy: 0.01)
        for sheet in LabelSheet.presets {
            let f = sheet.frame(sheet.perSheet - 1)
            XCTAssertLessThanOrEqual(f.x + f.w, sheet.pageW + 0.01, sheet.id)
            XCTAssertLessThanOrEqual(f.y + f.h, sheet.pageH + 0.01, sheet.id)
        }
    }
}

final class DemoTests: XCTestCase {
    func testDemosHaveNoErrors() {
        for d in Demos.all {
            let p = d.make()
            let rep = Analysis.analyze(p)
            for i in rep.issues { print("DEMO \(d.id) [\(i.level)] \(i.message)") }
            XCTAssertFalse(rep.issues.contains { $0.level == .error }, d.id)
            let back = try? JSONDecoder().decode(LEDProject.self, from: JSONEncoder().encode(p))
            XCTAssertEqual(back, p, d.id)
        }
    }
}
