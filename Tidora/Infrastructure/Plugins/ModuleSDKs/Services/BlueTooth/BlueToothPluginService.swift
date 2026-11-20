//
//  BlueToothPluginService.swift
//  Tidora
//
//  CoreBluetooth Swift port of BlueToothModule basic APIs + mode method stubs.
//

import CoreBluetooth
import Foundation
import UIKit

final class BlueToothPluginService: NSObject {
    static let shared = BlueToothPluginService()

    enum AuthStatus: Int {
        case notDetermined = 0
        case allowed = 1
        case denied = 2
        case powerOff = 3
    }

    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var connected: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var serviceUUID: CBUUID?

    private var stateCallback: WXModuleKeepAliveCallback?
    private var scanCallback: WXModuleKeepAliveCallback?
    private var peripheralCallback: WXModuleKeepAliveCallback?
    private var writeCallback: WXModuleKeepAliveCallback?
    private var gyroCallback: WXModuleKeepAliveCallback?

    private override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main, options: nil)
    }

    var authorizationStatus: AuthStatus {
        switch central.state {
        case .poweredOn:
            return .allowed
        case .unauthorized:
            return .denied
        case .poweredOff:
            return .powerOff
        default:
            return .notDetermined
        }
    }

    func initBluetooth(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        stateCallback = callback
        if let uuid = options["serviceUUID"] as? String, !uuid.isEmpty {
            serviceUUID = CBUUID(string: uuid)
        }
        callback?(["bluetoothState": authorizationStatus.rawValue], false)
    }

    func openBluetoothSetting() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    func startScan(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        scanCallback = callback
        if let uuid = options["serviceUUID"] as? String, !uuid.isEmpty {
            serviceUUID = CBUUID(string: uuid)
        }
        let services = serviceUUID.map { [$0] }
        central.scanForPeripherals(withServices: services, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() {
        central.stopScan()
    }

    func connect(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        peripheralCallback = callback
        guard let idString = options["identifier"] as? String,
              let uuid = UUID(uuidString: idString),
              let peripheral = peripherals[uuid] else {
            callback?(["state": 1, "error": "peripheral not found"], true)
            return
        }
        central.connect(peripheral, options: nil)
    }

    func cancelConnection() {
        if let connected {
            central.cancelPeripheralConnection(connected)
        }
        connected = nil
        writeCharacteristic = nil
    }

    func isConnected(options: [String: Any]) -> Bool {
        guard let idString = options["identifier"] as? String,
              let uuid = UUID(uuidString: idString) else {
            return false
        }
        return connected?.identifier == uuid && connected?.state == .connected
    }

    func sendData(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        writeCallback = callback
        guard let connected, let writeCharacteristic else {
            callback?(["error": "not connected"], false)
            return
        }
        let payload: Data?
        if let base64 = options["data"] as? String {
            payload = Data(base64Encoded: base64) ?? base64.data(using: .utf8)
        } else if let bytes = options["bytes"] as? [UInt8] {
            payload = Data(bytes)
        } else {
            payload = nil
        }
        guard let payload else {
            callback?(["error": "empty data"], false)
            return
        }
        let type: CBCharacteristicWriteType = writeCharacteristic.properties.contains(.writeWithoutResponse)
            ? .withoutResponse
            : .withResponse
        connected.writeValue(payload, for: writeCharacteristic, type: type)
        if type == .withoutResponse {
            callback?(["ok": 1], false)
        }
    }

    // MARK: - Mode stubs (toy product modes)

    func getPeripheralFuncs(callback: WXModuleKeepAliveCallback?) {
        callback?(["funcs": []], false)
    }

    func startShaking(_ options: [String: Any]) { AppLogger.info("BLE startShaking \(options)") }
    func stopShaking() { AppLogger.info("BLE stopShaking") }
    func shakeUpdateParams(_ options: [String: Any]) { AppLogger.info("BLE shakeUpdateParams \(options)") }

    func getMusicList() -> [[String: Any]] { [] }
    func setMusicPlayList(_ options: [String: Any]) {}
    func musicStartPlay(_ options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        callback?(["code": "0"], false)
    }
    func musicStop() {}
    func musicPause() {}
    func musicContinuePlay() {}
    func musicPlayNext() {}
    func musicPlayPre() {}
    func musicSeek(_ options: [String: Any]) {}
    func musicIsPlaying() -> Bool { false }
    func musicUpdateParams(_ options: [String: Any]) {}

    func startRecording(_ options: [String: Any]) {}
    func stopRecording() {}
    func recordingUpdateParams(_ options: [String: Any]) {}

    func startCustomPresetMode(_ options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        callback?(["code": "0"], false)
    }
    func stopCustomPresetMode() {}
    func stopListModeWaves() {}

    func startGyro(_ options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        gyroCallback = callback
        callback?(["code": "0"], true)
    }
    func stopGyro() {
        gyroCallback = nil
    }
}

extension BlueToothPluginService: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        stateCallback?(["bluetoothState": authorizationStatus.rawValue], false)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        peripherals[peripheral.identifier] = peripheral
        scanCallback?([
            "identifier": peripheral.identifier.uuidString,
            "name": peripheral.name ?? "",
            "advertisementData": advertisementData,
            "rssi": RSSI
        ], true)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connected = peripheral
        peripheral.delegate = self
        peripheral.discoverServices(serviceUUID.map { [$0] })
        peripheralCallback?([
            "state": 0,
            "identifier": peripheral.identifier.uuidString,
            "name": peripheral.name ?? ""
        ], true)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        peripheralCallback?([
            "state": 1,
            "identifier": peripheral.identifier.uuidString,
            "error": error?.localizedDescription ?? "connect failed"
        ], true)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if connected?.identifier == peripheral.identifier {
            connected = nil
            writeCharacteristic = nil
        }
        peripheralCallback?([
            "state": 2,
            "identifier": peripheral.identifier.uuidString,
            "error": error?.localizedDescription ?? ""
        ], true)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        peripheral.services?.forEach { service in
            peripheral.discoverCharacteristics(nil, for: service)
        }
        peripheralCallback?([
            "state": 3,
            "identifier": peripheral.identifier.uuidString
        ], true)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.properties.contains(.write) || characteristic.properties.contains(.writeWithoutResponse) {
                writeCharacteristic = characteristic
            }
            if characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        peripheralCallback?([
            "state": 4,
            "identifier": peripheral.identifier.uuidString,
            "characteristics": (service.characteristics ?? []).map { $0.uuid.uuidString }
        ], true)
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            writeCallback?(["error": error.localizedDescription], false)
        } else {
            writeCallback?(["ok": 1], false)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        let value = characteristic.value?.base64EncodedString() ?? ""
        peripheralCallback?([
            "state": 5,
            "identifier": peripheral.identifier.uuidString,
            "characteristicKey": characteristic.uuid.uuidString,
            "characteristicValue": value
        ], true)
    }
}
