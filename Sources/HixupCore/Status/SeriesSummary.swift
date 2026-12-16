import Foundation

/// Kennzahlen eines Verlaufs fuer die Leiste unter einem Diagramm: Minimum, Mittel, Maximum und
/// wie lange der Wert jenseits der Alarmschwelle lag.
public struct SeriesSummary: Equatable, Sendable {
    public enum Threshold: Equatable, Sendable {
        case above(Double)
        case below(Double)

        func isBeyond(_ value: Double) -> Bool {
            switch self {
            case .above(let limit): value > limit
            case .below(let limit): value < limit
            }
        }
    }

    public let minimum: Double
    public let mean: Double
    public let maximum: Double
    /// `nil` ohne Schwelle.
    public let secondsBeyondThreshold: TimeInterval?

    /// Jeder Punkt gilt bis zum naechsten; Luecken (z. B. Dienst aus) zaehlen hoechstens `maximumGap`.
    public init?(points: [(Date, Double)], threshold: Threshold? = nil, maximumGap: TimeInterval = 300) {
        let values = points.map(\.1)
        guard let minimum = values.min(), let maximum = values.max() else { return nil }
        self.minimum = minimum
        self.maximum = maximum
        mean = values.reduce(0, +) / Double(values.count)
        secondsBeyondThreshold = threshold.map { threshold in
            zip(points, points.dropFirst()).reduce(0) { total, pair in
                guard threshold.isBeyond(pair.0.1) else { return total }
                return total + min(pair.1.0.timeIntervalSince(pair.0.0), maximumGap)
            }
        }
    }
}
