import Foundation
import Testing
@testable import HixupCore

@Suite struct AutomaticTerminationTests {
    private final class RecordingController: AutomaticTerminationControlling {
        private(set) var reasons: [String] = []
        func disableAutomaticTermination(_ reason: String) { reasons.append(reason) }
    }

    private static let repositoryRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func infoPlist(_ target: String) throws -> [String: Any] {
        let url = repositoryRoot.appendingPathComponent("Apps/\(target)/Info.plist")
        let data = try Data(contentsOf: url)
        return try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    @Test func keepAliveDisablesAutomaticTerminationOnce() {
        let controller = RecordingController()
        AutomaticTerminationGuard.keepAlive(using: controller)
        #expect(controller.reasons == [AutomaticTerminationGuard.reason])
    }

    @Test(arguments: ["HixupApp", "HixupAgent"])
    func bundlesOptOutOfAutomaticTermination(target: String) throws {
        let plist = try Self.infoPlist(target)
        #expect(plist["NSSupportsAutomaticTermination"] as? Bool == false)
    }
}
