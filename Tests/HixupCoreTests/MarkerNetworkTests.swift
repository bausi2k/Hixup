import Foundation
import Testing
@testable import HixupCore

private func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }
private func probe(_ host: String, _ ms: Double?, loss: Double = 0) -> LatencyProbe {
    LatencyProbe(host: host, averageMs: ms, maxMs: ms.map { $0 * 1.5 }, packetLossPercent: loss)
}

private func network(
    kind: NetworkKind = .vpn, tunnel: LatencyProbe? = probe("tunnel", 71), local: LatencyProbe? = probe("en0", 7),
    hotspot: Bool? = false, wifi: WiFiDetail? = nil
) -> NetworkDetail {
    NetworkDetail(
        interface: kind == .vpn ? "utun6" : "en0", kind: kind, gateway: tunnel, internet: probe("1.1.1.1", 20),
        physicalInterface: "en0", localGateway: local, hotspot: hotspot, wifi: wifi
    )
}

private func detail(_ network: NetworkDetail) -> SystemDetail {
    SystemDetail(memoryPressure: .normal, swapUsedBytes: 0, swapTotalBytes: 0, thermal: .nominal, lowPowerMode: false, network: network)
}

private func findings(_ network: NetworkDetail, vpnBaselineMs: Double? = nil) -> [DiagnosisFinding] {
    MarkerDiagnosis(language: .de).findings(
        marker: Marker(timestamp: date(1_000), note: nil, detail: detail(network)), snapshots: [],
        settings: .defaults, vpnBaselineMs: vpnBaselineMs
    )
}

@Suite struct HotspotDetectionTests {
    @Test func theIPhoneHotspotSubnetIsRecognised() {
        #expect(NetworkClassifier.isIPhoneHotspot(router: "172.20.10.1"))
        #expect(NetworkClassifier.isIPhoneHotspot(router: "172.20.10.14"))
    }

    @Test func otherRoutersAreNoHotspot() {
        #expect(!NetworkClassifier.isIPhoneHotspot(router: "172.20.10.16"))
        #expect(!NetworkClassifier.isIPhoneHotspot(router: "192.168.1.1"))
        #expect(!NetworkClassifier.isIPhoneHotspot(router: nil))
    }

    @Test func wifiChannelsMapToTheirBand() {
        #expect(WiFiBand(channel: 6) == .ghz2_4)
        #expect(WiFiBand(channel: 44) == .ghz5)
    }
}

@Suite struct LocalGatewayHeuristicTests {
    @Test func aSlowTunnelWithAFastLocalGatewayIsNoNetworkProblem() {
        #expect(!findings(network()).contains { $0.cause == .network })
    }

    @Test func packetLossAboveOnePercentAtTheLocalGatewayIsAFinding() {
        let finding = findings(network(local: probe("en0", 5, loss: 1.5))).first { $0.cause == .network }
        #expect(finding?.confidence == .medium)
        #expect(finding?.evidence.contains("lokales Gateway") == true)
    }

    @Test func aSlowLocalGatewayIsAFinding() {
        #expect(findings(network(local: probe("en0", 30))).first { $0.cause == .network }?.confidence == .medium)
    }

    @Test func withoutVPNTheRouterIsTheLocalGateway() {
        let plain = NetworkDetail(interface: "en0", kind: .wifi, gateway: probe("router", 35), internet: probe("1.1.1.1", 20))
        #expect(findings(plain).first { $0.cause == .network }?.evidence.contains("lokales Gateway") == true)
    }
}

@Suite struct VPNRouteHeuristicTests {
    private func vpnFinding(_ tunnel: LatencyProbe, baseline: Double? = nil) -> DiagnosisFinding? {
        findings(network(tunnel: tunnel), vpnBaselineMs: baseline).first { $0.cause == .vpn }
    }

    @Test func tunnelPacketLossIsMedium() {
        #expect(vpnFinding(probe("tunnel", 80, loss: 10))?.confidence == .medium)
    }

    @Test func aTunnelTwiceAsSlowAsUsualIsLow() {
        #expect(vpnFinding(probe("tunnel", 150), baseline: 60)?.confidence == .low)
    }

    @Test func aTunnelAtItsUsualSpeedIsNoFinding() {
        #expect(vpnFinding(probe("tunnel", 150), baseline: 100) == nil)
        #expect(vpnFinding(probe("tunnel", 150)) == nil)
    }

    @Test func theBaselineIsTheMeanOfEarlierVPNMarkersInTheLastWeek() {
        func marker(_ seconds: TimeInterval, _ ms: Double, kind: NetworkKind = .vpn) -> Marker {
            Marker(timestamp: date(seconds), note: nil, detail: detail(network(kind: kind, tunnel: probe("tunnel", ms))))
        }
        let day = 86_400.0
        let now = date(10 * day)
        let markers = [marker(9 * day, 60), marker(8 * day, 70), marker(7 * day, 80), marker(9.5 * day, 500, kind: .wifi), marker(day, 900)]
        #expect(VPNBaseline.meanTunnelMs(markers: markers, before: now) == 70)
        #expect(VPNBaseline.meanTunnelMs(markers: Array(markers.prefix(2)), before: now) == nil)
    }
}

@Suite struct NetworkReportTests {
    @Test func theReportShowsRadioHotspotTunnelAndLocalGateway() {
        let wifi = WiFiDetail(band: .ghz2_4, channel: 6, rssi: -62, noise: -90, transmitRateMbps: 144)
        let lines = MarkerReportBuilder(language: .de).detailSummary(detail(network(hotspot: true, wifi: wifi)))
        #expect(lines.contains { $0.contains("2,4 GHz") && $0.contains("Kanal 6") && $0.contains("-62 dBm") })
        #expect(lines.contains { $0.contains("iPhone-Hotspot: ja") })
        #expect(lines.contains { $0.contains("VPN-Tunnel") && $0.contains("nur Info") })
        #expect(lines.contains { $0.contains("Lokales Gateway") && $0.contains("7 ms") })
    }

    @Test func olderNetworkDetailsStillDecode() throws {
        let json = #"{"interface":"en0","kind":"wifi"}"#
        let decoded = try JSONDecoder().decode(NetworkDetail.self, from: Data(json.utf8))
        #expect(decoded.localGateway == nil)
        #expect(decoded.hotspot == nil)
    }
}
