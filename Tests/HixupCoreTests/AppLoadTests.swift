import Foundation
import Testing
@testable import HixupCore

private func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }

private func process(_ pid: Int32, _ name: String, app: String?, cpu: Double) -> ProcessSample {
    ProcessSample(pid: pid, name: name, residentBytes: 100_000_000, cpuPercent: cpu, appName: app)
}

private func snap(_ seconds: TimeInterval, _ processes: [ProcessSample]) -> Snapshot {
    Snapshot(
        timestamp: date(seconds),
        memory: MemorySample(totalBytes: 16_000_000_000, usedBytes: 8_000_000_000, compressedBytes: 0, availablePercent: 50),
        processes: processes, systemCPUPercent: 20
    )
}

private func chrome(_ seconds: TimeInterval, each cpu: Double) -> Snapshot {
    snap(seconds, [
        process(1, "Google Chrome", app: "Google Chrome", cpu: cpu),
        process(2, "Google Chrome Helper (Renderer)", app: "Google Chrome", cpu: cpu),
        process(3, "Google Chrome Helper (GPU)", app: "Google Chrome", cpu: cpu)
    ])
}

private func launchBar(_ seconds: TimeInterval, cpu: Double) -> Snapshot {
    snap(seconds, [process(7, "LaunchBar", app: "LaunchBar", cpu: cpu)])
}

@Suite struct AppNamingTests {
    @Test func theOutermostAppBundleNamesTheApp() {
        let helper = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Versions/A/Helpers/Google Chrome Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer)"
        #expect(ProcessNaming.appName(path: helper) == "Google Chrome")
        #expect(ProcessNaming.appName(path: "/Applications/LaunchBar.app/Contents/MacOS/LaunchBar") == "LaunchBar")
    }

    @Test func processesOutsideAnAppBundleHaveNoAppName() {
        #expect(ProcessNaming.appName(path: "/usr/libexec/mds") == nil)
        #expect(ProcessNaming.appName(path: nil) == nil)
    }

    @Test func olderSamplesWithoutAppNameStillDecode() throws {
        let json = #"{"pid":1,"name":"a","residentBytes":10,"cpuPercent":1}"#
        let sample = try JSONDecoder().decode(ProcessSample.self, from: Data(json.utf8))
        #expect(sample.appName == nil)
        #expect(sample.appKey == "a")
    }
}

@Suite struct AppLoadAnalysisTests {
    @Test func helpersOfOneAppAreSummed() {
        let loads = AppLoadAnalysis.sustained([chrome(990, each: 30), chrome(995, each: 30), chrome(1_000, each: 28)])
        #expect(loads.first?.name == "Google Chrome")
        #expect(loads.first?.processCount == 3)
        #expect(loads.first?.peakPercent == 90)
    }

    @Test func eightyPercentForFifteenSecondsIsSustained() {
        let loads = AppLoadAnalysis.sustained([launchBar(990, cpu: 84), launchBar(995, cpu: 86), launchBar(1_000, cpu: 82)])
        #expect(loads.map(\.name) == ["LaunchBar"])
    }

    @Test func tenSecondsAreNotEnough() {
        let loads = AppLoadAnalysis.sustained([launchBar(990, cpu: 84), launchBar(995, cpu: 86), launchBar(1_000, cpu: 20)])
        #expect(loads.isEmpty)
    }

    @Test func hixupItselfIsIgnored() {
        let own = (0..<3).map { snap(990 + Double($0) * 5, [process(9, "HixupAgent", app: "Hixup", cpu: 95)]) }
        #expect(AppLoadAnalysis.sustained(own).isEmpty)
    }
}

@Suite struct AppLoadDiagnosisTests {
    private func cpuFinding(_ snapshots: [Snapshot]) -> DiagnosisFinding? {
        MarkerDiagnosis(language: .de)
            .findings(marker: Marker(timestamp: date(1_000), note: nil, detail: nil), snapshots: snapshots, settings: .defaults)
            .first { $0.cause == .cpu }
    }

    @Test func anAppAboveEightyPercentIsAMediumCPUFindingBelowTheAlarmThreshold() {
        let finding = cpuFinding([launchBar(990, cpu: 84), launchBar(995, cpu: 86), launchBar(1_000, cpu: 82)])
        #expect(finding?.confidence == .medium)
        #expect(finding?.evidence.contains("LaunchBar") == true)
        #expect(finding?.evidence.contains("86") == true)
    }

    @Test func theAlarmRuleKeepsItsOwnThreshold() {
        #expect(DefaultRules.rules(for: .defaults).first { $0.id == "cpu-sustained" }?.threshold == 200)
    }
}
