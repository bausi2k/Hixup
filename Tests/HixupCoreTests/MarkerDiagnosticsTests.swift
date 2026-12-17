import Foundation
import Testing
@testable import HixupCore

private func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

private func detail(reports: [DiagnosticReport]? = nil, cost: MeasurementCost? = nil) -> SystemDetail {
    SystemDetail(
        memoryPressure: .normal, swapUsedBytes: 0, swapTotalBytes: 0, thermal: .nominal, lowPowerMode: false,
        network: NetworkDetail(interface: "en0", kind: .ethernet, gateway: nil, internet: nil),
        diagnosticReports: reports, measurementCost: cost
    )
}

@Suite struct DiagnosticReportNameTests {
    @Test func appAndKindComeFromTheFileName() {
        let modified = date(1_000)
        #expect(DiagnosticReport.parse(fileName: "Citrix Viewer_2026-12-16-122438_MBPM4KG-2.hang", modified: modified)
            == DiagnosticReport(app: "Citrix Viewer", kind: .hang, date: modified))
        #expect(DiagnosticReport.parse(fileName: "Synology Drive Finder Extension-2026-12-16-101010.ips", modified: modified)?.kind == .crash)
        #expect(DiagnosticReport.parse(fileName: "JetsamEvent-2026-12-17-054331.ips", modified: modified)?.kind == .jetsam)
        #expect(DiagnosticReport.parse(fileName: "mds_stores_2026-12-16-120000_MBPM4KG-2.cpu_resource.diag", modified: modified)
            == DiagnosticReport(app: "mds_stores", kind: .cpu, date: modified))
        #expect(DiagnosticReport.parse(fileName: "disk writes_2026-12-17-054429_MBPM4KG-2.diag", modified: modified)?.kind == .diskWrites)
        #expect(DiagnosticReport.parse(fileName: "Claude Helper_2026-12-16-111112_MBPM4KG-2.diag", modified: modified)?.kind == .resource)
    }

    @Test func telemetryAndUnknownFilesAreIgnored() {
        let modified = date(1_000)
        for name in [
            "Analytics-2026-12-17-012603.core_analytics",
            "proactive_event_tracker-com_apple_Trial-com_apple_triald_2026-12-17-054453_MBPM4KG-2.diag",
            "SFA-networking.json_2026-12-17-054420_MBPM4KG-2.diag",
            "Retired", "notes.txt"
        ] {
            #expect(DiagnosticReport.parse(fileName: name, modified: modified) == nil)
        }
    }

    @Test func onlyReportsInTheLookbackWindowAreKept() {
        let marker = date(10_000)
        let files = [
            ("Old_2026-12-16-100000_host.hang", date(10_000 - 400)),
            ("Recent_2026-12-16-100000_host.hang", date(10_000 - 60)),
            ("Late_2026-12-16-100000_host.spin", date(10_000 + 5))
        ]
        let reports = DiagnosticReport.inWindow(files: files, marker: marker, collectedAt: date(10_000 + 10))
        #expect(reports.map(\.app) == ["Late", "Recent"])
    }
}

@Suite struct DiagnosticFindingTests {
    @Test func aHangReportOfAnAppIsAMediumFinding() {
        let reports = [DiagnosticReport(app: "Citrix Viewer", kind: .hang, date: date(990))]
        let finding = MarkerDiagnosis(language: .de)
            .findings(marker: Marker(timestamp: date(1_000), note: nil, detail: detail(reports: reports)), snapshots: [], settings: .defaults)
            .first { $0.cause == .appReport }
        #expect(finding?.confidence == .medium)
        #expect(finding?.evidence.contains("Citrix Viewer") == true)
    }

    @Test func resourceReportsAloneAreNoFinding() {
        let reports = [DiagnosticReport(app: "mds_stores", kind: .cpu, date: date(990))]
        let findings = MarkerDiagnosis(language: .de)
            .findings(marker: Marker(timestamp: date(1_000), note: nil, detail: detail(reports: reports)), snapshots: [], settings: .defaults)
        #expect(!findings.contains { $0.cause == .appReport })
    }
}

@Suite struct DiagnosticReportBlockTests {
    @Test func theReportListsReportsAndHixupsOwnCost() {
        let lines = MarkerReportBuilder(language: .de, timeZone: TimeZone(identifier: "UTC")!).detailSummary(detail(
            reports: [DiagnosticReport(app: "Citrix Viewer", kind: .hang, date: date(44_678))],
            cost: MeasurementCost(durationSeconds: 1.24, cpuSeconds: 0.31)
        ))
        #expect(lines.contains { $0.contains("Citrix Viewer") && $0.contains("Hänger") && $0.contains("12:24:38") })
        #expect(lines.contains { $0.contains("Eigenlast") && $0.contains("1,2 s") && $0.contains("0,3 s") })
    }
}

@Suite struct ReportAnonymizerTests {
    @Test func userAndHostNamesAreReplaced() {
        let text = "Pfad /Users/kgruber/Library, Rechner MBPM4KG-2, Notiz von Klaus Gruber"
        let result = ReportAnonymizer(userNames: ["kgruber", "Klaus Gruber"], hostNames: ["MBPM4KG-2"]).anonymize(text)
        #expect(result == "Pfad /Users/‹Benutzer›/Library, Rechner ‹Mac›, Notiz von ‹Benutzer›")
    }

    @Test func emptyNamesChangeNothing() {
        #expect(ReportAnonymizer(userNames: [""], hostNames: []).anonymize("abc") == "abc")
    }
}

@Suite struct MeasurementCostTests {
    @Test func theCollectorRecordsDurationAndCPUOfTheMeasurement() async {
        let detail = await SystemDetailCollector(provider: SilentProvider()).collect()
        #expect(detail.measurementCost != nil)
        #expect((detail.measurementCost?.durationSeconds ?? -1) >= 0)
    }
}

private struct SilentProvider: SystemDetailProviding {
    func memoryPressure() -> MemoryPressureLevel { .normal }
    func swapUsage() -> (used: UInt64, total: UInt64) { (0, 0) }
    func thermalLevel() -> ThermalLevel { .nominal }
    func lowPowerMode() -> Bool { false }
    func network() async -> NetworkDetail { NetworkDetail(interface: nil, kind: .none, gateway: nil, internet: nil) }
}
