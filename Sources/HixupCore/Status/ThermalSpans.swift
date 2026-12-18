import Foundation

/// Abschnitte, in denen macOS eine erhoehte thermische Stufe meldet; fuer das Band im Temperaturdiagramm.
public struct ThermalSpan: Equatable, Sendable {
    public let start: Date
    public let end: Date
    /// Hoechste Stufe im Abschnitt.
    public let level: ThermalLevel
}

public enum ThermalSpans {
    /// Ein Abschnitt beginnt beim ersten erhoehten Punkt und endet beim naechsten Punkt, der normal ist oder
    /// keine Temperatur hat; reicht er bis zum Ende, endet er beim letzten erhoehten Punkt.
    public static func elevated(in points: [TrendPoint]) -> [ThermalSpan] {
        var spans: [ThermalSpan] = []
        var open: (start: Date, last: Date, level: ThermalLevel)?
        for point in points {
            if let level = point.thermal?.level, level.isElevated {
                open = open.map { ($0.start, point.timestamp, max($0.level, level)) } ?? (point.timestamp, point.timestamp, level)
            } else if let current = open {
                spans.append(ThermalSpan(start: current.start, end: point.timestamp, level: current.level))
                open = nil
            }
        }
        if let open { spans.append(ThermalSpan(start: open.start, end: open.last, level: open.level)) }
        return spans
    }
}
