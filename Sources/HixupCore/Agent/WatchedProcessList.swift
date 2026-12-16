import Foundation

/// Die Prozesse, die Hixup unabhaengig von ihrer Last immer erfasst. Namen muessen exakt dem
/// Prozessnamen entsprechen, den Hixup misst; deshalb kommen sie bevorzugt aus der Liste laufender Prozesse.
public struct WatchedProcessList: Equatable, Sendable {
    public private(set) var names: [String]

    public init(names: [String]) {
        self.names = []
        names.forEach { add($0) }
    }

    /// Fuegt einen Namen hinzu; leere Namen und Duplikate werden ignoriert.
    @discardableResult
    public mutating func add(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !names.contains(trimmed) else { return false }
        names.append(trimmed)
        return true
    }

    public mutating func remove(_ selection: Set<String>) {
        names.removeAll { selection.contains($0) }
    }

    /// Laufende Prozesse, die noch nicht beobachtet werden: eindeutig, alphabetisch, optional gefiltert.
    public func candidates(running: [String], query: String = "") -> [String] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return Set(running)
            .filter { !names.contains($0) && (needle.isEmpty || $0.localizedCaseInsensitiveContains(needle)) }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}
