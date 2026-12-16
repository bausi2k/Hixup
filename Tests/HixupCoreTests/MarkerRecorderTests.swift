import Foundation
import Testing
@testable import HixupCore

@Suite struct MarkerRecorderTests {
    @Test func recordsMarkerAtTheCurrentTime() throws {
        let events = try SQLiteEventStore(path: ":memory:")
        let now = Date(timeIntervalSince1970: 500)
        let recorder = MarkerRecorder(events: events, now: { now })

        let marker = try recorder.mark()

        #expect(marker == Marker(timestamp: now, note: nil))
        #expect(try events.markers(from: .distantPast, to: .distantFuture) == [marker])
    }

    @Test func storesTheNote() throws {
        let events = try SQLiteEventStore(path: ":memory:")
        let recorder = MarkerRecorder(events: events, now: { Date(timeIntervalSince1970: 1) })

        try recorder.mark(note: "Citrix ruckelt")

        #expect(try events.markers(from: .distantPast, to: .distantFuture).first?.note == "Citrix ruckelt")
    }
}
