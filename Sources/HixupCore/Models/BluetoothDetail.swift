import Foundation

/// Rohdaten eines HID-Geraets aus IOKit.
public struct HIDDeviceInfo: Equatable, Sendable {
    public let transport: String
    public let usagePage: Int
    public let usage: Int
    public let locationID: Int

    public init(transport: String, usagePage: Int, usage: Int, locationID: Int) {
        self.transport = transport
        self.usagePage = usagePage
        self.usage = usage
        self.locationID = locationID
    }
}

/// Rohdaten eines Audiogeraets aus CoreAudio; `inputSampleRate` ist `nil` ohne Eingang.
public struct AudioDeviceInfo: Equatable, Sendable {
    /// Geraete-UID; ein Headset erscheint oft als "<Adresse>:input" und "<Adresse>:output".
    public let uid: String
    public let isBluetooth: Bool
    public let inputSampleRate: Double?
    /// Irgendein Programm nutzt das Geraet gerade.
    public let isRunning: Bool

    public init(uid: String, isBluetooth: Bool, inputSampleRate: Double?, isRunning: Bool) {
        self.uid = uid
        self.isBluetooth = isBluetooth
        self.inputSampleRate = inputSampleRate
        self.isRunning = isRunning
    }

    /// Physisches Geraet: UID ohne ":input"/":output".
    var physicalID: String { uid.split(separator: ":").first.map(String.init) ?? uid }
}

/// Verbundene Bluetooth-Geraete nach Typ, nur Zaehler und keine Namen.
public struct BluetoothDetail: Codable, Equatable, Sendable {
    public let keyboards: Int
    public let pointers: Int
    public let headsets: Int
    /// Ein Bluetooth-Headset nimmt gerade mit hoechstens 16 kHz auf (Telefonie-Profil, belegt den Funk stark).
    public let headsetTelephony: Bool

    public init(keyboards: Int, pointers: Int, headsets: Int, headsetTelephony: Bool) {
        self.keyboards = keyboards
        self.pointers = pointers
        self.headsets = headsets
        self.headsetTelephony = headsetTelephony
    }

    public var inputDevices: Int { keyboards + pointers }

    /// Hoechste Abtastrate, bei der ein Bluetooth-Eingang als Telefonie gilt.
    static let telephonySampleRate = 16_000.0

    /// Zaehlt Tastaturen (Generic Desktop 6/7) und Zeigegeraete (1/2) je physischem Geraet
    /// (Location-ID) sowie Bluetooth-Audiogeraete je physischem Geraet. Telefonie gilt nur, wenn der
    /// Eingang laeuft: Headsets melden 16 kHz am Eingang auch im Leerlauf.
    public static func summarize(hid: [HIDDeviceInfo], audio: [AudioDeviceInfo]) -> BluetoothDetail {
        let bluetooth = hid.filter { $0.transport.hasPrefix("Bluetooth") && $0.usagePage == 1 }
        func devices(_ usages: Set<Int>) -> Int { Set(bluetooth.filter { usages.contains($0.usage) }.map(\.locationID)).count }
        let headsets = audio.filter(\.isBluetooth)
        return BluetoothDetail(
            keyboards: devices([6, 7]),
            pointers: devices([1, 2]),
            headsets: Set(headsets.map(\.physicalID)).count,
            headsetTelephony: headsets.contains { $0.isRunning && ($0.inputSampleRate ?? .infinity) <= telephonySampleRate }
        )
    }
}
