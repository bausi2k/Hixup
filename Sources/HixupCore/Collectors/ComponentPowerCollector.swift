import Foundation

/// Liefert die fortlaufenden Energiezaehler; `nil`, wenn die Quelle fehlt.
public protocol EnergyCountersProviding: Sendable {
    func read() -> [EnergyCounter]?
}

/// Leistung von CPU, GPU, Neural Engine und Arbeitsspeicher aus der Differenz zweier Messungen.
public final class ComponentPowerCollector: @unchecked Sendable {
    /// Kanalnamen der Gruppe "Energy Model", die die Summe eines Teils enthalten.
    private enum Channel {
        static let cpu = "CPU Energy"
        static let gpu = "GPU Energy"
        static let neuralEngine = "ANE"
        static let memory = "DRAM"
        static let all: Set<String> = [cpu, gpu, neuralEngine, memory]
    }

    private let provider: any EnergyCountersProviding
    private let span: TimeInterval
    private let lock = NSLock()
    private var history: [(joules: [String: Double], date: Date)] = []

    /// - Parameter span: Mindestabstand zum Vergleichswert. Die Zaehler fuer CPU und RAM springen nur etwa
    ///   alle 2 s; fuer die Live-Anzeige glaettet ein Fenster von einigen Sekunden diese Schuebe. `0` heisst:
    ///   Vergleich mit der vorigen Messung (Dienst, 5 s Abstand).
    public init(provider: any EnergyCountersProviding = IOReportEnergyProvider(), span: TimeInterval = 0) {
        self.provider = provider
        self.span = span
    }

    /// - Returns: Leistung seit dem Vergleichswert; `nil` ohne Vergleichswert, ohne CPU-Kanal oder nach
    ///   einem Zuruecksetzen der Zaehler.
    public func collect(at date: Date) -> ComponentPower? {
        let current = provider.read().map(Self.joulesByChannel)
        lock.lock()
        defer { lock.unlock() }
        let previous = history.last { date.timeIntervalSince($0.date) >= span }
        if let current {
            history.append((current, date))
            history.removeAll { date.timeIntervalSince($0.date) > span + 10 }
            if let previous { history.removeAll { $0.date < previous.date } }
        } else {
            history.removeAll()
        }

        guard let current, let previous else { return nil }
        let seconds = date.timeIntervalSince(previous.date)
        guard seconds > 0, current[Channel.cpu] != nil else { return nil }
        var watts: [String: Double] = [:]
        for (name, joules) in current {
            let delta = joules - (previous.joules[name] ?? joules)
            guard delta >= 0 else {
                history = [(current, date)]
                return nil
            }
            watts[name] = delta / seconds
        }
        return ComponentPower(
            cpuWatts: watts[Channel.cpu] ?? 0,
            gpuWatts: watts[Channel.gpu] ?? 0,
            neuralEngineWatts: watts[Channel.neuralEngine] ?? 0,
            memoryWatts: watts[Channel.memory] ?? 0
        )
    }

    private static func joulesByChannel(_ counters: [EnergyCounter]) -> [String: Double] {
        var result: [String: Double] = [:]
        for counter in counters where Channel.all.contains(counter.name) {
            if let joules = counter.joules { result[counter.name, default: 0] += joules }
        }
        return result
    }
}

/// Liest die Gruppe "Energy Model" ueber `libIOReport`. Die Bibliothek ist nicht oeffentlich dokumentiert,
/// laeuft aber ohne Root; sie wird zur Laufzeit geladen, damit Hixup ohne sie weiter funktioniert.
public final class IOReportEnergyProvider: EnergyCountersProviding, @unchecked Sendable {
    private typealias CopyChannels = @convention(c) (CFString?, CFString?, UInt64, UInt64, UInt64) -> Unmanaged<CFMutableDictionary>?
    private typealias CreateSubscription = @convention(c) (
        UnsafeMutableRawPointer?, CFMutableDictionary, UnsafeMutablePointer<Unmanaged<CFMutableDictionary>?>, UInt64, CFTypeRef?
    ) -> OpaquePointer?
    private typealias CreateSamples = @convention(c) (OpaquePointer?, CFMutableDictionary, CFTypeRef?) -> Unmanaged<CFDictionary>?
    private typealias ChannelString = @convention(c) (CFDictionary) -> Unmanaged<CFString>?
    private typealias IntegerValue = @convention(c) (CFDictionary, Int32) -> Int64

    private struct Functions {
        let createSamples: CreateSamples
        let name: ChannelString
        let unit: ChannelString
        let value: IntegerValue
        let subscription: OpaquePointer
        let channels: CFMutableDictionary
    }

    private let functions: Functions?
    private let lock = NSLock()

    public init() {
        functions = Self.load()
    }

    public func read() -> [EnergyCounter]? {
        guard let functions else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard let samples = functions.createSamples(functions.subscription, functions.channels, nil)?.takeRetainedValue(),
              let channels = (samples as NSDictionary)["IOReportChannels"] as? [CFDictionary]
        else { return nil }
        return channels.compactMap { channel in
            guard let name = functions.name(channel)?.takeUnretainedValue() as String? else { return nil }
            let unit = functions.unit(channel)?.takeUnretainedValue() as String? ?? ""
            return EnergyCounter(name: name, unit: unit.trimmingCharacters(in: .whitespaces), value: functions.value(channel, 0))
        }
    }

    private static func load() -> Functions? {
        guard let handle = dlopen("/usr/lib/libIOReport.dylib", RTLD_NOW) else { return nil }
        func symbol<T>(_ name: String, as type: T.Type) -> T? {
            dlsym(handle, name).map { unsafeBitCast($0, to: type) }
        }
        guard let copyChannels = symbol("IOReportCopyChannelsInGroup", as: CopyChannels.self),
              let createSubscription = symbol("IOReportCreateSubscription", as: CreateSubscription.self),
              let createSamples = symbol("IOReportCreateSamples", as: CreateSamples.self),
              let name = symbol("IOReportChannelGetChannelName", as: ChannelString.self),
              let unit = symbol("IOReportChannelGetUnitLabel", as: ChannelString.self),
              let value = symbol("IOReportSimpleGetIntegerValue", as: IntegerValue.self),
              let requested = copyChannels("Energy Model" as CFString, nil, 0, 0, 0)?.takeRetainedValue()
        else { return nil }
        var subscribed: Unmanaged<CFMutableDictionary>?
        guard let subscription = createSubscription(nil, requested, &subscribed, 0, nil),
              let channels = subscribed?.takeRetainedValue()
        else { return nil }
        return Functions(createSamples: createSamples, name: name, unit: unit, value: value, subscription: subscription, channels: channels)
    }
}
