import Foundation
import simd

/// Run and circuit colors, shared by the map, drawings, 3D view and labels.
/// Power circuits are offset so the two layers don't share colors.
public enum RunColors {
    public static let hex = ["FF5A5F", "FFB400", "3EC300", "00A8E8", "B07CFF", "FF7AC6", "00D2B4", "FF8C42",
                             "7BDFF2", "C3F73A", "F25F5C", "FFE066", "70C1B3", "9B5DE5", "F15BB5", "00BBF9",
                             "FEE440", "00F5D4", "E76F51", "8ECAE6"]
    public static func hex(_ i: Int, _ kind: WiringKind) -> String { hex[(i + (kind == .power ? 3 : 0)) % hex.count] }
}

/// Estimated cable lengths: an orthogonal route between two points (across the floor, then up), plus slack and
/// a service loop at each end, rounded up to a stock length.
public enum CableLengths {
    public static func stock(_ m: CableMedium, _ u: UnitSystem) -> [Double] {
        switch (m, u) {
        case (.cat, .imperial), (.backfeed, .imperial): return [3, 5, 10, 15, 25, 50, 75, 100, 150, 200, 250, 300]
        case (.fiber, .imperial), (.fiberBackup, .imperial), (.trunk, .imperial): return [50, 100, 150, 250, 300, 500, 1000]
        case (.power, .imperial): return [5, 10, 15, 25, 50, 75, 100]
        case (.socapex, .imperial): return [25, 50, 75, 100, 150, 200]
        case (.cat, .metric), (.backfeed, .metric): return [1, 2, 3, 5, 10, 15, 20, 30, 50, 75, 100]
        case (.fiber, .metric), (.fiberBackup, .metric), (.trunk, .metric): return [15, 30, 50, 75, 100, 150, 300]
        case (.power, .metric): return [2, 3, 5, 10, 15, 20, 30]
        case (.socapex, .metric): return [10, 15, 20, 30, 50]
        }
    }

    public static func stock(_ m: CableMedium, _ s: ProjectSettings) -> [Double] {
        let custom = s.cableStock?[m.rawValue]?.filter { $0 > 0 }.sorted() ?? []
        return custom.isEmpty ? stock(m, s.units) : custom
    }

    /// Meters per display unit.
    public static func unit(_ u: UnitSystem) -> Double { u == .metric ? 1 : 0.3048 }

    public static func route(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        abs(a.x - b.x) + abs(a.z - b.z) + abs(a.y - b.y)
    }

    /// The orthogonal route `route` measures: across (X), along (Z), then up or down to the target.
    public static func path(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> [SIMD3<Double>] {
        [a, SIMD3(b.x, a.y, a.z), SIMD3(b.x, a.y, b.z), b]
    }

    /// Raw estimate in meters (route + slack + loops).
    public static func estimate(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ s: ProjectSettings) -> Double {
        route(a, b) * (1 + s.slackPercent / 100) + 2 * s.serviceLoop
    }

    /// Rounds meters up to the next stock length; past the longest, up to the next 5 (ft or m). Returns meters.
    public static func roundUp(_ meters: Double, _ m: CableMedium, _ s: ProjectSettings) -> Double {
        let u = unit(s.units), v = meters / u
        if let len = stock(m, s).first(where: { $0 + 1e-9 >= v }) { return len * u }
        return (v / 5).rounded(.up) * 5 * u
    }

    /// "25′" or "10 m".
    public static func text(_ meters: Double, _ u: UnitSystem) -> String {
        let v = meters / unit(u)
        let n = abs(v - v.rounded()) < 0.05 ? String(Int(v.rounded())) : String(format: "%.1f", v)
        return u == .metric ? "\(n) m" : "\(n)′"
    }

    /// Reads "25", "25'", "25 ft", "7.5m" in the project's units (or the unit typed). Returns meters.
    public static func parse(_ s: String, _ u: UnitSystem) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).lowercased()
        guard !t.isEmpty else { return nil }
        var unitM = unit(u), num = t
        for (suffix, m) in [("ft", 0.3048), ("'", 0.3048), ("′", 0.3048), ("m", 1.0)] where t.hasSuffix(suffix) {
            unitM = m; num = String(t.dropLast(suffix.count)).trimmingCharacters(in: .whitespaces); break
        }
        guard let v = Double(num), v > 0 else { return nil }
        return v * unitM
    }
}
