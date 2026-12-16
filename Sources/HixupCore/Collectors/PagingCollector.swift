import Darwin
import Foundation

/// Kumulierte Seitenzaehler des Kernels: eingelesene (Pageins) und ausgelagerte Seiten (Pageouts).
public struct RawPagingCounters: Equatable, Sendable {
    public var pageins: UInt64
    public var pageouts: UInt64

    public init(pageins: UInt64, pageouts: UInt64) {
        self.pageins = pageins
        self.pageouts = pageouts
    }
}

public protocol PagingCountersProviding: Sendable {
    func read() throws -> RawPagingCounters
}

/// Liest die Seitenzaehler ueber `host_statistics64` (HOST_VM_INFO64), ohne Sonderrechte.
public struct MachPagingCountersProvider: PagingCountersProviding {
    public init() {}

    public func read() throws -> RawPagingCounters {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { throw CollectorError.systemCallFailed("host_statistics64") }
        return RawPagingCounters(pageins: UInt64(stats.pageins), pageouts: UInt64(stats.pageouts))
    }
}

/// Pageins und Pageouts pro Sekunde aus der Differenz zweier Messungen.
public final class PagingCollector: @unchecked Sendable {
    private let provider: any PagingCountersProviding
    private let lock = NSLock()
    private var baseline: (counters: RawPagingCounters, date: Date)?

    public init(provider: any PagingCountersProviding = MachPagingCountersProvider()) {
        self.provider = provider
    }

    /// - Returns: Raten seit der letzten Messung, `nil` ohne Vergleichswert.
    public func collect(at date: Date) throws -> PagingSample? {
        let current = try provider.read()
        lock.lock()
        defer { lock.unlock() }
        defer { baseline = (current, date) }

        guard let baseline else { return nil }
        let elapsed = date.timeIntervalSince(baseline.date)
        guard elapsed > 0 else { return nil }
        func rate(_ now: UInt64, _ before: UInt64) -> Double { now >= before ? Double(now - before) / elapsed : 0 }
        return PagingSample(
            pageinsPerSecond: rate(current.pageins, baseline.counters.pageins),
            pageoutsPerSecond: rate(current.pageouts, baseline.counters.pageouts)
        )
    }
}
