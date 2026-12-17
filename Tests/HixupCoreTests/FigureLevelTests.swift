import Foundation
import Testing
@testable import HixupCore

private func violation(_ ruleID: String, sustained: Bool = true) -> ActiveViolation {
    ActiveViolation(
        ruleID: ruleID, title: "", severity: .warning, metric: .systemCPUPercent, value: 0, threshold: 0,
        comparison: .above, detail: nil, since: Date(), duration: 0, minimumDuration: 0, isSustained: sustained
    )
}

private func alert(_ severity: Severity) -> Alert {
    Alert(ruleID: "x", title: "", severity: severity, value: 0, threshold: 0, detail: nil, timestamp: Date())
}

@Suite struct FigureLevelTests {
    @Test func freeMemory() {
        #expect(FigureLevel.freeMemory(percent: 40, threshold: 15, violations: []) == .normal)
        #expect(FigureLevel.freeMemory(percent: 10, threshold: 15, violations: []) == .warning)
        #expect(FigureLevel.freeMemory(percent: 40, threshold: 15, violations: [violation("memory-pressure-warning")]) == .warning)
        #expect(FigureLevel.freeMemory(percent: 10, threshold: 15, violations: [violation("memory-pressure-critical")]) == .critical)
        #expect(FigureLevel.freeMemory(percent: 10, threshold: 15, violations: [violation("memory-low")]) == .critical)
        #expect(FigureLevel.freeMemory(percent: 10, threshold: 15, violations: [violation("memory-low", sustained: false)]) == .warning)
    }

    @Test func systemCPU() {
        #expect(FigureLevel.systemCPU(percent: 40, threshold: 90, violations: []) == .normal)
        #expect(FigureLevel.systemCPU(percent: 95, threshold: 90, violations: []) == .warning)
        #expect(FigureLevel.systemCPU(percent: 95, threshold: 90, violations: [violation("cpu-system-high")]) == .critical)
        #expect(FigureLevel.systemCPU(percent: 95, threshold: 90, violations: [violation("cpu-system-high", sustained: false)]) == .warning)
    }

    @Test func alertsInRange() {
        #expect(FigureLevel.alerts([]) == .normal)
        #expect(FigureLevel.alerts([alert(.warning)]) == .warning)
        #expect(FigureLevel.alerts([alert(.warning), alert(.critical)]) == .critical)
    }
}
