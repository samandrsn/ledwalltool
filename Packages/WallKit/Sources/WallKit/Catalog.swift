import Foundation

// Device catalogs. Spec values are typical published figures — verify against current
// manufacturer spec sheets before deployment. Everything is editable per project.

public struct PanelSpec: Codable, Hashable, Sendable {
    public var mfr: String
    public var name: String
    public var pxW: Int
    public var pxH: Int
    public var mmW: Double
    public var mmH: Double
    public var mmD: Double
    public var kg: Double
    public var wMax: Double
    public var wAvg: Double
    /// 0 = no limit beyond pixel capacity.
    public var maxPerPort: Int = 0
    /// Max panels on one powerCON/TRUE1 daisy chain; 0 = no limit.
    public var maxPerPowerLink: Int = 0
    /// false = a catalog estimate (weight/power not confirmed from a spec sheet). nil = entered by the user.
    public var verified: Bool?

    public var needsCheck: Bool { verified == false }
}

extension PanelSpec {
    /// Starting point for a panel the user types in from a spec sheet.
    public static let blank = PanelSpec(mfr: "Custom", name: "New Panel", pxW: 128, pxH: 128, mmW: 500, mmH: 500, mmD: 80,
                                        kg: 8, wMax: 150, wAvg: 50, verified: nil)
}

public enum PanelLibrary {
    private static func panel(_ mfr: String, _ name: String, px: (Int, Int), mm: (Double, Double), depth: Double, kg: Double,
                              w: (Double, Double), perPort: Int = 0, perLink: Int = 0, verified: Bool?) -> PanelSpec {
        PanelSpec(mfr: mfr, name: name, pxW: px.0, pxH: px.1, mmW: mm.0, mmH: mm.1, mmD: depth, kg: kg, wMax: w.0, wAvg: w.1,
                  maxPerPort: perPort, maxPerPowerLink: perLink, verified: verified)
    }

    /// `verified: true` = pixels, weight and power taken from the manufacturer's spec sheet (Absen lists power per m²;
    /// converted per panel here). `verified: false` = power estimated (not published); shown as "power estimated" in the app.
    public static let all: [PanelSpec] = [
        // Unilumin
        panel("Unilumin", "UPAD IV 2.6 (500×500)", px: (192, 192), mm: (500, 500), depth: 70, kg: 6.3, w: (120, 40), verified: true),
        panel("Unilumin", "UPAD IV 3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 70.1, kg: 6.3, w: (120, 40), verified: true),
        // Absen Polaris V10 (Absen spec sheets, V2021–2022)
        panel("Absen", "Polaris PL3.9 XL V10 (500×1000)", px: (128, 256), mm: (500, 1000), depth: 88, kg: 12.6, w: (270, 90), perPort: 20, verified: true),
        panel("Unilumin", "UPAD III 2.6 (500×500)", px: (192, 192), mm: (500, 500), depth: 86, kg: 9.0, w: (120, 40), verified: true),
        panel("Absen", "Polaris PL2.9 XL V10 (500×1000)", px: (168, 336), mm: (500, 1000), depth: 88, kg: 12.6, w: (270, 90), verified: true),
        panel("Absen", "Polaris PL3.9 V10 (500×500)", px: (128, 128), mm: (500, 500), depth: 88, kg: 7.7, w: (135, 45), verified: true),
        panel("Absen", "Polaris PL2.9 V10 (500×500)", px: (168, 168), mm: (500, 500), depth: 88, kg: 8.0, w: (135, 45), verified: true),
        panel("Absen", "Polaris PL2.9 Lite V10 (500×500)", px: (168, 168), mm: (500, 500), depth: 87, kg: 7.6, w: (135, 45), verified: true),
        panel("Absen", "Polaris PL2.5 Pro V10 (500×500)", px: (200, 200), mm: (500, 500), depth: 88, kg: 8.8, w: (170, 58), verified: true),
        panel("Absen", "Polaris PL1.9 Pro V10 (500×500)", px: (256, 256), mm: (500, 500), depth: 88, kg: 9.0, w: (180, 60), verified: true),
        panel("Absen", "Polaris PL3.9 Pro V10 outdoor (500×500)", px: (128, 128), mm: (500, 500), depth: 88, kg: 8.4, w: (170, 58), verified: true),
        panel("Absen", "Polaris PL3.9 Pro XL V10 outdoor (500×1000)", px: (128, 256), mm: (500, 1000), depth: 88, kg: 13.7, w: (340, 115), verified: true),
        panel("Absen", "Polaris PL4.8 Pro V10 outdoor (500×500)", px: (104, 104), mm: (500, 500), depth: 88, kg: 8.1, w: (180, 60), verified: true),
        panel("Absen", "Polaris PL4.8 Pro XL V10 outdoor (500×1000)", px: (104, 208), mm: (500, 1000), depth: 88, kg: 13.7, w: (360, 120), verified: true),
        // Absen A3 Pro (weight and max from the spec sheet; average power estimated)
        panel("Absen", "A3 Pro 3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 96, kg: 9.2, w: (135, 45), verified: true),
        // ROE Visual (ROE spec sheets)
        panel("ROE", "Black Pearl BP2 V2 (500×500)", px: (176, 176), mm: (500, 500), depth: 90, kg: 9.35, w: (160, 80), verified: true),
        panel("ROE", "Carbon CB3 MKII (600×1200)", px: (160, 320), mm: (600, 1200), depth: 79, kg: 14.0, w: (600, 300), verified: true),
        panel("ROE", "Carbon CB5 MKII (600×1200)", px: (104, 208), mm: (600, 1200), depth: 79, kg: 12.2, w: (480, 240), verified: true),
        panel("ROE", "Carbon CB8 MKII (600×1200)", px: (72, 144), mm: (600, 1200), depth: 79, kg: 11.0, w: (530, 260), verified: true),
        panel("ROE", "Black Onyx BO2 (500×500)", px: (176, 176), mm: (500, 500), depth: 90, kg: 9.35, w: (160, 80), verified: true),
        panel("ROE", "Black Onyx BO3 (500×500)", px: (144, 144), mm: (500, 500), depth: 90, kg: 9.35, w: (170, 85), verified: true),
        panel("ROE", "Black Marble BM4 floor, matte (609.6×609.6)", px: (128, 128), mm: (609.6, 609.6), depth: 130, kg: 16.0, w: (280, 140), verified: true),
        panel("ROE", "Black Marble BM4 floor, glass (609.6×609.6)", px: (128, 128), mm: (609.6, 609.6), depth: 130, kg: 21.65, w: (280, 140), verified: true),
        // THOR AV (thorav.us spec sheets)
        panel("THOR", "Element 2.6 (500×500)", px: (192, 192), mm: (500, 500), depth: 88, kg: 8.1, w: (110, 75), verified: true),
        panel("THOR", "Element 2.6 (500×1000)", px: (192, 384), mm: (500, 1000), depth: 88, kg: 11.9, w: (225, 100), verified: true),
        panel("THOR", "Element 3.1 (500×500)", px: (160, 160), mm: (500, 500), depth: 88, kg: 8.1, w: (110, 75), verified: true),
        panel("THOR", "Element 3.1 (500×1000)", px: (160, 320), mm: (500, 1000), depth: 88, kg: 11.9, w: (225, 100), verified: true),
        panel("THOR", "Terra 2.6 (500×500)", px: (192, 192), mm: (500, 500), depth: 88, kg: 8, w: (110, 75), verified: true),
        panel("THOR", "Terra 2.6 (500×1000)", px: (192, 384), mm: (500, 1000), depth: 88, kg: 12, w: (225, 100), verified: true),
        panel("THOR", "Terra 3.1 (500×500)", px: (160, 160), mm: (500, 500), depth: 88, kg: 8, w: (110, 75), verified: true),
        panel("THOR", "Terra 3.1 (500×1000)", px: (160, 320), mm: (500, 1000), depth: 88, kg: 12, w: (225, 100), verified: true),
        panel("THOR", "Slate 3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 88, kg: 10.5, w: (170, 80), verified: true),
        // ReveLux (revelux.com Marvel / Starlight / Cinepaper spec sheets; Cinepaper power is per m², converted per panel)
        panel("Revelux", "Marvel MV2650 2.6 (500×500)", px: (192, 192), mm: (500, 500), depth: 85, kg: 6.5, w: (130, 46), verified: true),
        panel("Revelux", "Marvel MV2950 2.9 (500×500)", px: (168, 168), mm: (500, 500), depth: 85, kg: 6.5, w: (130, 46), verified: true),
        panel("Revelux", "Marvel MV3950 3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 85, kg: 6.5, w: (130, 46), verified: true),
        panel("Revelux", "Marvel MV2600 2.6 (500×1000)", px: (192, 384), mm: (500, 1000), depth: 85, kg: 12.4, w: (260, 91), verified: true),
        panel("Revelux", "Marvel MV2900 2.9 (500×1000)", px: (168, 336), mm: (500, 1000), depth: 85, kg: 12.4, w: (260, 91), verified: true),
        panel("Revelux", "Marvel MV3900 3.9 (500×1000)", px: (128, 256), mm: (500, 1000), depth: 85, kg: 12.4, w: (260, 91), verified: true),
        panel("Revelux", "Starlight SL2650 2.6 (500×500)", px: (192, 192), mm: (500, 500), depth: 50, kg: 5.6, w: (130, 46), verified: true),
        panel("Revelux", "Starlight SL2950 2.9 (500×500)", px: (168, 168), mm: (500, 500), depth: 50, kg: 5.6, w: (150, 50), verified: true),
        panel("Revelux", "Starlight SL3950 3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 50, kg: 5.6, w: (130, 46), verified: true),
        panel("Revelux", "Cinepaper CP2675 2.6 (750×281)", px: (288, 108), mm: (750, 281), depth: 38, kg: 5.925, w: (101, 35), verified: true),
        panel("Revelux", "Cinepaper CP3925 3.9 (1250×281)", px: (320, 72), mm: (1250, 281), depth: 38, kg: 9.875, w: (169, 59), verified: true),
        // Artfox (artfox.net Flex Pro / Smart Pro spec sheets and brochure V30: pixels, size and weight. Artfox publishes
        // no power or depth for these lines anywhere, so watts and depth are estimates and show "power estimated")
        panel("Artfox", "Flex Pro P2.9L (500×1000)", px: (168, 336), mm: (500, 1000), depth: 85, kg: 13.8, w: (280, 95), verified: false),
        panel("Artfox", "Flex Pro P3.9L (500×1000)", px: (128, 256), mm: (500, 1000), depth: 85, kg: 13.8, w: (270, 90), verified: false),
        panel("Artfox", "Flex Pro P2.6L (500×1000)", px: (192, 384), mm: (500, 1000), depth: 85, kg: 13.8, w: (280, 95), verified: false),
        panel("Artfox", "Flex Pro P1.9L (500×1000)", px: (256, 512), mm: (500, 1000), depth: 85, kg: 13.8, w: (300, 100), verified: false),
        panel("Artfox", "Flex Pro P3.9L outdoor (500×1000)", px: (128, 256), mm: (500, 1000), depth: 85, kg: 13.8, w: (500, 170), verified: false),
        panel("Artfox", "Flex Pro P2.9 (500×500)", px: (168, 168), mm: (500, 500), depth: 85, kg: 8, w: (140, 48), verified: false),
        panel("Artfox", "Flex Pro P3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 85, kg: 8, w: (135, 45), verified: false),
        panel("Artfox", "Flex Pro P2.6 (500×500)", px: (192, 192), mm: (500, 500), depth: 85, kg: 8, w: (140, 48), verified: false),
        panel("Artfox", "Flex Pro P2.5 (500×500)", px: (200, 200), mm: (500, 500), depth: 85, kg: 8, w: (140, 48), verified: false),
        panel("Artfox", "Flex Pro P1.9 (500×500)", px: (256, 256), mm: (500, 500), depth: 85, kg: 8, w: (150, 50), verified: false),
        panel("Artfox", "Smart Pro P3.9L (500×1000)", px: (128, 256), mm: (500, 1000), depth: 85, kg: 13.8, w: (270, 90), verified: false),
        panel("Artfox", "Smart Pro P2.9L (500×1000)", px: (168, 336), mm: (500, 1000), depth: 85, kg: 13.8, w: (280, 95), verified: false),
        panel("Artfox", "Smart Pro P4.8L (500×1000)", px: (104, 208), mm: (500, 1000), depth: 85, kg: 13.8, w: (260, 85), verified: false),
        panel("Artfox", "Smart Pro P3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 85, kg: 8, w: (135, 45), verified: false),
        panel("Artfox", "Smart Pro P2.9 (500×500)", px: (168, 168), mm: (500, 500), depth: 85, kg: 8, w: (140, 48), verified: false),
        // Imagine Screens (imaginescreens.com product page: size, weight, max/typical power; pixels follow from the pitch)
        panel("Imagine Screens", "Variant 3.9 (500×500)", px: (128, 128), mm: (500, 500), depth: 66, kg: 7.3, w: (120, 50), verified: true),
        panel("Imagine Screens", "Variant 2.9 (500×500)", px: (168, 168), mm: (500, 500), depth: 66, kg: 7.3, w: (120, 50), verified: true),
        panel("Imagine Screens", "Variant 2.5 (500×500)", px: (200, 200), mm: (500, 500), depth: 66, kg: 7.3, w: (120, 50), verified: true),
        panel("Imagine Screens", "Studio HD4k 2.5 (600×675)", px: (240, 270), mm: (600, 675), depth: 36, kg: 9.3, w: (150, 75), verified: true),
        panel("Imagine Screens", "Studio HD4k 1.875 (600×675)", px: (320, 360), mm: (600, 675), depth: 36, kg: 9.3, w: (150, 75), verified: true),
        panel("Imagine Screens", "Variant HD4k 3.75 (600×675)", px: (160, 180), mm: (600, 675), depth: 60, kg: 10, w: (150, 75), verified: true),
        panel("Imagine Screens", "Variant HD4k 2.5 (600×675)", px: (240, 270), mm: (600, 675), depth: 60, kg: 10, w: (150, 75), verified: true),
        // Generic
        panel("Generic", "2.6 mm (500×500), typical", px: (192, 192), mm: (500, 500), depth: 80, kg: 8, w: (180, 60), verified: nil),
        panel("Generic", "3.9 mm (500×500), typical", px: (128, 128), mm: (500, 500), depth: 80, kg: 8, w: (160, 55), verified: nil),
    ]

    public static func named(_ prefix: String) -> PanelSpec { all.first { "\($0.mfr) \($0.name)".hasPrefix(prefix) } ?? all[0] }
}

/// An explicit port capacity for one operating mode. Any field left empty matches every mode.
public struct PortModeOverride: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    /// Frame rate in Hz; nil = any.
    public var frameRate: Double?
    /// Bit depth; nil = any.
    public var bitDepth: Int?
    /// Receiving card, e.g. "A8s"; empty = any.
    public var receivingCard = ""
    /// Pixels per port in this mode (used as-is, no frame-rate scaling).
    public var portPixels: Int
    public init(frameRate: Double? = nil, bitDepth: Int? = nil, receivingCard: String = "", portPixels: Int) {
        self.frameRate = frameRate; self.bitDepth = bitDepth; self.receivingCard = receivingCard; self.portPixels = portPixels
    }

    public func matches(frameRate fr: Double, bitDepth bd: Int, card: String) -> Bool {
        (frameRate.map { abs($0 - fr) < 0.01 } ?? true) && (bitDepth.map { $0 == bd } ?? true)
            && (receivingCard.isEmpty || receivingCard.caseInsensitiveCompare(card) == .orderedSame)
    }

    public var label: String {
        [frameRate.map { "\(fmt($0)) Hz" }, bitDepth.map { "\($0)-bit" }, receivingCard.isEmpty ? nil : receivingCard]
            .compactMap { $0 }.joined(separator: " · ").ifEmptyString("Any mode")
    }
}

extension String {
    func ifEmptyString(_ s: String) -> String { isEmpty ? s : self }
}

public struct ProcessorSpec: Codable, Hashable, Sendable {
    public var vendor: String
    public var name: String
    public var maxInputW: Int
    public var maxInputH: Int
    public var maxPixels: Int
    /// Ethernet ports on the processor itself (Novastar, Tessera S-series).
    public var directPorts: Int
    /// Trunks to distribution units (Brompton SX40 → XD). 0 = no distros.
    public var trunks: Int
    public var distributorName: String
    public var portsPerDistributor: Int
    /// Pixels per 1G port at 60 Hz, 8-bit.
    public var portPixels: Int
    /// Port capacity halves above 8-bit (Novastar).
    public var halfAbove8Bit: Bool
    /// Optical outputs carrying Ethernet ports to a fiber converter (NovaPro UHD: OPT 1–2). 0 = none.
    public var opticalPorts: Int = 0
    /// Ethernet ports carried by each optical output (8 on the NovaPro UHD).
    public var portsPerOptical: Int = 0
    /// Optical outputs that back up the main ones rather than add capacity (OPT 3–4).
    public var opticalBackups: Int = 0
    /// Fiber-to-Ethernet converter used with the optical outputs, e.g. CVT10.
    public var converterName: String = ""
    /// Explicit pixels-per-port for particular frame rates, bit depths or receiving cards.
    public var modeOverrides: [PortModeOverride] = []

    public var usesDistros: Bool { trunks > 0 }
    public var maxPorts: Int { usesDistros ? trunks * portsPerDistributor : directPorts }
    public var hasOptical: Bool { opticalPorts > 0 && portsPerOptical > 0 }
    public var title: String { vendor.isEmpty ? name : "\(vendor) \(name)" }
}

// Decoding in an extension keeps the memberwise initializer; newer fields default when absent.
extension ProcessorSpec {
    private enum CodingKeys: String, CodingKey {
        case vendor, name, maxInputW, maxInputH, maxPixels, directPorts, trunks, distributorName, portsPerDistributor, portPixels, halfAbove8Bit
        case opticalPorts, portsPerOptical, opticalBackups, converterName, modeOverrides
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ d: T) throws -> T { try c.decodeIfPresent(T.self, forKey: k) ?? d }
        self.init(vendor: try v(.vendor, ""), name: try v(.name, "Processor"), maxInputW: try v(.maxInputW, 3840), maxInputH: try v(.maxInputH, 2160),
                  maxPixels: try v(.maxPixels, 8_294_400), directPorts: try v(.directPorts, 8), trunks: try v(.trunks, 0),
                  distributorName: try v(.distributorName, ""), portsPerDistributor: try v(.portsPerDistributor, 0),
                  portPixels: try v(.portPixels, 650_000), halfAbove8Bit: try v(.halfAbove8Bit, false),
                  opticalPorts: try v(.opticalPorts, 0), portsPerOptical: try v(.portsPerOptical, 0), opticalBackups: try v(.opticalBackups, 0),
                  converterName: try v(.converterName, ""), modeOverrides: try v(.modeOverrides, []))
    }
}

/// A reusable processor definition kept in the project, like a panel type. Export and import as JSON.
public struct ProcessorProfile: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var spec: ProcessorSpec
    public init(_ spec: ProcessorSpec) { self.spec = spec }
}

public enum ProcessorModel: String, Codable, CaseIterable, Identifiable, Sendable {
    case bromptonSX40, bromptonS8, bromptonS4
    case novaVX4S, novaVX6S, novaVX400Pro, novaVX600Pro, novaVX1000Pro, novaVX2000Pro, novaVX16s
    case novaUHD, novaUHDJr, novaMX20, novaMX30, novaMX40Pro
    case novaH5_20RJ45, novaH5_16RJ45Fiber, novaH5_4Fiber
    case clX2, clX4e, clX8m, clX16, clZ6ProG2
    case afVWiFi240s, afVP64K, afVP104K
    case custom

    public var id: String { rawValue }

    public var spec: ProcessorSpec {
        switch self {
        case .bromptonSX40: return .init(vendor: "Brompton", name: "Tessera SX40", maxInputW: 4096, maxInputH: 2160, maxPixels: 4096 * 2160, directPorts: 0, trunks: 4, distributorName: "XD", portsPerDistributor: 10, portPixels: 525_000, halfAbove8Bit: false)
        case .bromptonS8: return .init(vendor: "Brompton", name: "Tessera S8", maxInputW: 4096, maxInputH: 2160, maxPixels: 8 * 525_000, directPorts: 8, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 525_000, halfAbove8Bit: false)
        case .bromptonS4: return .init(vendor: "Brompton", name: "Tessera S4", maxInputW: 2048, maxInputH: 1080, maxPixels: 4 * 525_000, directPorts: 4, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 525_000, halfAbove8Bit: false)
        case .novaVX4S: return .init(vendor: "Novastar", name: "VX4S", maxInputW: 3840, maxInputH: 1920, maxPixels: 2_300_000, directPorts: 4, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaVX6S: return .init(vendor: "Novastar", name: "VX6s", maxInputW: 10240, maxInputH: 8192, maxPixels: 3_900_000, directPorts: 6, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaVX400Pro: return .init(vendor: "Novastar", name: "VX400 Pro", maxInputW: 4096, maxInputH: 2160, maxPixels: 2_600_000, directPorts: 4, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaVX600Pro: return .init(vendor: "Novastar", name: "VX600 Pro", maxInputW: 4096, maxInputH: 2160, maxPixels: 3_900_000, directPorts: 6, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaVX1000Pro: return .init(vendor: "Novastar", name: "VX1000 Pro", maxInputW: 4096, maxInputH: 2160, maxPixels: 6_500_000, directPorts: 10, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaVX2000Pro: return .init(vendor: "Novastar", name: "VX2000 Pro", maxInputW: 4096, maxInputH: 2160, maxPixels: 13_000_000, directPorts: 20, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaVX16s: return .init(vendor: "Novastar", name: "VX16s", maxInputW: 4096, maxInputH: 2160, maxPixels: 10_400_000, directPorts: 16, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true,
                                      opticalPorts: 2, portsPerOptical: 8, opticalBackups: 2, converterName: "CVT10")
        case .novaUHD: return .init(vendor: "Novastar", name: "NovaPro UHD", maxInputW: 4096, maxInputH: 2160, maxPixels: 10_400_000, directPorts: 16, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true,
                                    opticalPorts: 2, portsPerOptical: 8, opticalBackups: 2, converterName: "CVT10", modeOverrides: Self.uhdModes)
        case .novaUHDJr: return .init(vendor: "Novastar", name: "NovaPro UHD Jr", maxInputW: 4096, maxInputH: 2160, maxPixels: 10_400_000, directPorts: 16, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true,
                                      opticalPorts: 2, portsPerOptical: 8, opticalBackups: 2, converterName: "CVT10", modeOverrides: Self.uhdModes)
        case .novaMX20: return .init(vendor: "Novastar", name: "COEX MX20", maxInputW: 4096, maxInputH: 2160, maxPixels: 3_900_000, directPorts: 6, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaMX30: return .init(vendor: "Novastar", name: "COEX MX30", maxInputW: 4096, maxInputH: 2160, maxPixels: 6_500_000, directPorts: 10, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .novaMX40Pro: return .init(vendor: "Novastar", name: "COEX MX40 Pro", maxInputW: 4096, maxInputH: 2160, maxPixels: 9_000_000, directPorts: 20, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        // H5 splicer, one entry per LED sending card (spec V1.13.0).
        case .novaH5_20RJ45: return .init(vendor: "Novastar", name: "H5 (H_20xRJ45)", maxInputW: 4096, maxInputH: 2160, maxPixels: 13_000_000, directPorts: 20, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true,
                                          modeOverrides: Self.uhdModes)
        case .novaH5_16RJ45Fiber: return .init(vendor: "Novastar", name: "H5 (H_16xRJ45+2xfiber)", maxInputW: 4096, maxInputH: 2160, maxPixels: 10_400_000, directPorts: 16, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true,
                                                opticalPorts: 2, portsPerOptical: 8, opticalBackups: 0, converterName: "CVT10", modeOverrides: Self.uhdModes)
        // Four 10G OPT outputs of 8 ports each, shown as 32 ports (independent mode).
        case .novaH5_4Fiber: return .init(vendor: "Novastar", name: "H5 (H_4xfiber)", maxInputW: 4096, maxInputH: 2160, maxPixels: 20_800_000, directPorts: 32, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true,
                                          opticalPorts: 4, portsPerOptical: 8, opticalBackups: 0, converterName: "CVT10", modeOverrides: Self.uhdModes)
        // Colorlight: 655,360 px per 1G port at 60 Hz 8-bit. Totals from Colorlight's site where published
        // (Z6 PRO-G2 8.8 M), otherwise from distributor spec tables.
        case .clX2: return .init(vendor: "Colorlight", name: "X2", maxInputW: 2560, maxInputH: 2560, maxPixels: 1_300_000, directPorts: 2, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 655_360, halfAbove8Bit: true)
        case .clX4e: return .init(vendor: "Colorlight", name: "X4e", maxInputW: 4096, maxInputH: 2560, maxPixels: 2_300_000, directPorts: 4, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 655_360, halfAbove8Bit: true)
        case .clX8m: return .init(vendor: "Colorlight", name: "X8m", maxInputW: 16384, maxInputH: 8192, maxPixels: 5_240_000, directPorts: 8, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 655_360, halfAbove8Bit: true)
        case .clX16: return .init(vendor: "Colorlight", name: "X16", maxInputW: 8192, maxInputH: 8192, maxPixels: 8_880_000, directPorts: 16, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 655_360, halfAbove8Bit: true)
        case .clZ6ProG2: return .init(vendor: "Colorlight", name: "Z6 PRO-G2", maxInputW: 8192, maxInputH: 8192, maxPixels: 8_800_000, directPorts: 16, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 655_360, halfAbove8Bit: true,
                                      opticalPorts: 2, portsPerOptical: 8, opticalBackups: 2, converterName: "fiber converter")
        // Artfox (Artfox brochure V30): port counts and totals as published; 650,000 px per port like the Novastar
        // senders they're built on. The V-WiFi240s has its sending card inside and takes HD inputs.
        case .afVWiFi240s: return .init(vendor: "Artfox", name: "V-WiFi240s", maxInputW: 1920, maxInputH: 1200, maxPixels: 2_300_000, directPorts: 4, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .afVP64K: return .init(vendor: "Artfox", name: "VP6-4K", maxInputW: 4096, maxInputH: 2160, maxPixels: 3_900_000, directPorts: 6, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .afVP104K: return .init(vendor: "Artfox", name: "VP10-4K", maxInputW: 4096, maxInputH: 2160, maxPixels: 6_500_000, directPorts: 10, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: true)
        case .custom: return .init(vendor: "Custom", name: "Custom processor", maxInputW: 3840, maxInputH: 2160, maxPixels: 8_294_400, directPorts: 8, trunks: 0, distributorName: "", portsPerDistributor: 0, portPixels: 650_000, halfAbove8Bit: false)
        }
    }
}

extension ProcessorModel {
    /// NovaPro UHD / UHD Jr: 650,000 px per port at 8-bit, 320,000 at 10- and 12-bit (60 Hz).
    static let uhdModes = [PortModeOverride(frameRate: 60, bitDepth: 10, portPixels: 320_000),
                           PortModeOverride(frameRate: 60, bitDepth: 12, portPixels: 320_000)]

    /// Built-in models grouped by vendor for menus.
    public static var byVendor: [(String, [ProcessorModel])] {
        let models = allCases.filter { $0 != .custom }
        return Dictionary(grouping: models, by: { $0.spec.vendor }).sorted { $0.key < $1.key }
            .map { ($0.key, $0.value.sorted { $0.spec.name < $1.spec.name }) }
    }
}

public enum CircuitVoltage: String, Codable, CaseIterable, Identifiable, Sendable {
    case v120 = "120", v208 = "208", v230 = "230", v240 = "240"
    public var id: String { rawValue }
    public var volts: Double { Double(rawValue)! }
    public var label: String {
        switch self {
        case .v120: return "120 V 1Φ"
        case .v208: return "208 V 1Φ (L-L)"
        case .v230: return "230 V 1Φ"
        case .v240: return "240 V 1Φ"
        }
    }
}

/// Common curve-block / hinge angles in degrees. Positive = concave.
public let anglePresets: [Double] = [-15, -10, -7.5, -5, -2.5, 0, 2.5, 5, 7.5, 10, 15, 90, -90]

public let resolutionPresets: [(Int, Int)] = [(1920, 1080), (2048, 1080), (2560, 1440), (3840, 2160), (4096, 2160)]

public let frameRates: [Double] = [23.976, 24, 25, 29.97, 30, 48, 50, 59.94, 60, 72, 90, 100, 119.88, 120, 144, 240]
