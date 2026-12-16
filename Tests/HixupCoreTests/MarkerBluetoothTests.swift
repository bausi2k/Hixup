import Foundation
import Testing
@testable import HixupCore

private func hid(_ transport: String, page: Int = 1, usage: Int, location: Int) -> HIDDeviceInfo {
    HIDDeviceInfo(transport: transport, usagePage: page, usage: usage, locationID: location)
}

private func diagnosis(wifi: WiFiBand?, hotspot: Bool, bluetooth: BluetoothDetail?) -> DiagnosisFinding? {
    let network = NetworkDetail(
        interface: "en0", kind: .wifi, gateway: nil, internet: nil, physicalInterface: "en0", localGateway: nil, hotspot: hotspot,
        wifi: wifi.map { WiFiDetail(band: $0, channel: $0 == .ghz2_4 ? 6 : 44, rssi: -60, noise: -90, transmitRateMbps: 144) }
    )
    let detail = SystemDetail(
        memoryPressure: .normal, swapUsedBytes: 0, swapTotalBytes: 0, thermal: .nominal, lowPowerMode: false,
        network: network, bluetooth: bluetooth
    )
    return MarkerDiagnosis(language: .de)
        .findings(marker: Marker(timestamp: Date(timeIntervalSince1970: 1_000), note: nil, detail: detail), snapshots: [], settings: .defaults)
        .first { $0.cause == .radio }
}

@Suite struct BluetoothSummaryTests {
    @Test func countsBluetoothKeyboardsMiceAndHeadsetsOncePerDevice() {
        let devices = [
            hid("Bluetooth", usage: 6, location: 1),
            hid("Bluetooth", page: 65_280, usage: 75, location: 1),
            hid("Bluetooth Low Energy", usage: 2, location: 2),
            hid("Bluetooth Low Energy", usage: 2, location: 2),
            hid("USB", usage: 6, location: 3)
        ]
        let audio = [
            AudioDeviceInfo(uid: "4B-FE-89:input", isBluetooth: true, inputSampleRate: 16_000, isRunning: true),
            AudioDeviceInfo(uid: "4B-FE-89:output", isBluetooth: true, inputSampleRate: nil, isRunning: true),
            AudioDeviceInfo(uid: "BuiltInMic", isBluetooth: false, inputSampleRate: 48_000, isRunning: false)
        ]
        let summary = BluetoothDetail.summarize(hid: devices, audio: audio)
        #expect(summary == BluetoothDetail(keyboards: 1, pointers: 1, headsets: 1, headsetTelephony: true))
        #expect(summary.inputDevices == 2)
    }

    @Test func anIdleHeadsetIsNoTelephonyEvenAtSixteenKilohertz() {
        let idle = [
            AudioDeviceInfo(uid: "AA:input", isBluetooth: true, inputSampleRate: 16_000, isRunning: false),
            AudioDeviceInfo(uid: "BB", isBluetooth: true, inputSampleRate: 48_000, isRunning: true)
        ]
        let summary = BluetoothDetail.summarize(hid: [], audio: idle)
        #expect(summary.headsets == 2)
        #expect(!summary.headsetTelephony)
    }
}

@Suite struct RadioConflictTests {
    private let twoInputs = BluetoothDetail(keyboards: 1, pointers: 1, headsets: 0, headsetTelephony: false)

    @Test func twoBluetoothInputsOnTwoPointFourGHzAreMedium() {
        let finding = diagnosis(wifi: .ghz2_4, hotspot: false, bluetooth: twoInputs)
        #expect(finding?.confidence == .medium)
        #expect(finding?.evidence.contains("5-GHz") == true)
    }

    @Test func anIPhoneHotspotCountsLikeTwoPointFourGHz() {
        #expect(diagnosis(wifi: .ghz5, hotspot: true, bluetooth: twoInputs)?.confidence == .medium)
    }

    @Test func aHeadsetInTelephonyModeRaisesItToHigh() {
        let withHeadset = BluetoothDetail(keyboards: 1, pointers: 1, headsets: 1, headsetTelephony: true)
        #expect(diagnosis(wifi: .ghz2_4, hotspot: false, bluetooth: withHeadset)?.confidence == .high)
    }

    @Test func fiveGHzWithoutHotspotOrASingleDeviceIsNoConflict() {
        #expect(diagnosis(wifi: .ghz5, hotspot: false, bluetooth: twoInputs) == nil)
        #expect(diagnosis(wifi: .ghz2_4, hotspot: false, bluetooth: BluetoothDetail(keyboards: 1, pointers: 0, headsets: 0, headsetTelephony: false)) == nil)
    }

    @Test func theReportListsDeviceCountsWithoutNames() {
        let detail = SystemDetail(
            memoryPressure: .normal, swapUsedBytes: 0, swapTotalBytes: 0, thermal: .nominal, lowPowerMode: false,
            network: NetworkDetail(interface: "en0", kind: .wifi, gateway: nil, internet: nil),
            bluetooth: BluetoothDetail(keyboards: 1, pointers: 1, headsets: 1, headsetTelephony: true)
        )
        let lines = MarkerReportBuilder(language: .de).detailSummary(detail)
        #expect(lines.contains { $0.contains("Bluetooth") && $0.contains("Tastatur 1") && $0.contains("Telefonie-Modus") })
    }
}
