import CoreWLAN
import Foundation
import SystemConfiguration

/// Liest die Tiefenmessung vom System: Speicherdruck und Swap per `sysctl`, Thermik und Energiesparmodus
/// per `ProcessInfo`, Netzwerk per SystemConfiguration und `ping`.
public struct SystemDetailProvider: SystemDetailProviding {
    private let internetHost: String

    public init(internetHost: String = "1.1.1.1") {
        self.internetHost = internetHost
    }

    public func memoryPressure() -> MemoryPressureLevel {
        var level: Int32 = 1
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return .normal }
        return MemoryPressureLevel(kernelLevel: level)
    }

    public func swapUsage() -> (used: UInt64, total: UInt64) {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return (0, 0) }
        return (usage.xsu_used, usage.xsu_total)
    }

    public func thermalLevel() -> ThermalLevel {
        ThermalLevel(ProcessInfo.processInfo.thermalState)
    }

    public func lowPowerMode() -> Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    public func network() async -> NetworkDetail {
        let route = Self.primaryRoute()
        let wifiClient = CWWiFiClient.shared().interface()
        let kind = NetworkKind.classify(interface: route.interface, wifiInterface: wifiClient?.interfaceName)
        let physical: (interface: String?, router: String?) = kind == .vpn ? Self.physicalRoute() : route
        let localRouter = physical.router

        async let gateway = route.router.map { host in Self.ping(host) }?.value
        async let internet = route.interface == nil ? nil : Self.ping(internetHost).value
        // Ohne VPN ist der Router der primaeren Route schon das lokale Gateway; nicht doppelt pingen.
        async let local: LatencyProbe? = kind == .vpn ? localRouter.map { host in Self.ping(host) }?.value : nil

        let wifi = physical.interface != nil && physical.interface == wifiClient?.interfaceName ? Self.wifiDetail(wifiClient) : nil
        return NetworkDetail(
            interface: route.interface, kind: kind, gateway: await gateway, internet: await internet,
            physicalInterface: physical.interface,
            localGateway: await local.map { LatencyProbe(host: physical.interface ?? "", averageMs: $0.averageMs, maxMs: $0.maxMs, packetLossPercent: $0.packetLossPercent) },
            hotspot: NetworkClassifier.isIPhoneHotspot(router: localRouter),
            wifi: wifi
        )
    }

    /// Funkwerte ohne SSID/BSSID; Kanal und Pegel liefert CoreWLAN ohne Ortungsfreigabe.
    private static func wifiDetail(_ interface: CWInterface?) -> WiFiDetail? {
        guard let interface, let channel = interface.wlanChannel() else { return nil }
        let band: WiFiBand = switch channel.channelBand {
        case .band2GHz: .ghz2_4
        case .band5GHz: .ghz5
        case .band6GHz: .ghz6
        default: WiFiBand(channel: channel.channelNumber)
        }
        return WiFiDetail(
            band: band, channel: channel.channelNumber, rssi: interface.rssiValue(),
            noise: interface.noiseMeasurement(), transmitRateMbps: interface.transmitRate()
        )
    }

    /// Erste physische Schnittstelle (en*) mit Router, unabhaengig von der VPN-Route.
    private static func physicalRoute() -> (interface: String?, router: String?) {
        guard let store = SCDynamicStoreCreate(nil, "hixup" as CFString, nil, nil),
              let keys = SCDynamicStoreCopyKeyList(store, "State:/Network/Service/[^/]+/IPv4" as CFString) as? [CFString]
        else { return (nil, nil) }
        let services = keys.compactMap { SCDynamicStoreCopyValue(store, $0) as? [String: Any] }
        let candidates = services.compactMap { service -> (String, String)? in
            guard let name = service["InterfaceName"] as? String, NetworkClassifier.isPhysical(name),
                  let router = service["Router"] as? String else { return nil }
            return (name, router)
        }.sorted { $0.0 < $1.0 }
        return (candidates.first?.0, candidates.first?.1)
    }

    public func diagnosticReports(marker: Date, collectedAt: Date) -> [DiagnosticReport]? {
        let files = DiagnosticReport.directories.flatMap { directory -> [(name: String, modified: Date)] in
            let urls = (try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]
            )) ?? []
            return urls.compactMap { url in
                (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
                    .map { (url.lastPathComponent, $0) }
            }
        }
        return DiagnosticReport.inWindow(files: files, marker: marker, collectedAt: collectedAt)
    }

    public func bluetooth() -> BluetoothDetail? {
        BluetoothProvider.read()
    }

    /// Top 5 nach Footprint ueber alle Benutzer; `top` braucht dafuer keine Sonderrechte (~0,7 s).
    public func topMemory() async -> [MemoryConsumer]? {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/top")
            process.arguments = TopMemoryParser.arguments
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            do { try process.run() } catch { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let consumers = TopMemoryParser.parse(String(decoding: data, as: UTF8.self)) { pid in
                Self.executablePath(pid: pid).map { ProcessNaming.displayName(path: $0, fallback: "", pid: pid) }
            }
            return consumers.isEmpty ? nil : consumers
        }.value
    }

    private static func executablePath(pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4_096)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }

    private static func primaryRoute() -> (interface: String?, router: String?) {
        guard let store = SCDynamicStoreCreate(nil, "hixup" as CFString, nil, nil),
              let global = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any]
        else { return (nil, nil) }
        return (global["PrimaryInterface"] as? String, global["Router"] as? String)
    }

    /// Drei kurze Pings mit Gesamtlimit von vier Sekunden.
    private static func ping(_ host: String) -> Task<LatencyProbe, Never> {
        Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/sbin/ping")
            process.arguments = ["-c", "3", "-i", "0.3", "-t", "4", "-q", host]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            do { try process.run() } catch {
                return LatencyProbe(host: host, averageMs: nil, maxMs: nil, packetLossPercent: 100)
            }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return LatencyProbe.parse(pingOutput: String(decoding: data, as: UTF8.self), host: host)
        }
    }
}
