import Foundation

public extension BlueToothModule {
    @objc(initBluetooth:callback:)
    func initBluetooth(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.initBluetooth(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc func bluetoothAuthorizationStatus() -> NSNumber {
        NSNumber(value: BlueToothPluginService.shared.authorizationStatus.rawValue)
    }

    @objc func openBluetoothSetting() {
        BlueToothPluginService.shared.openBluetoothSetting()
    }

    @objc(startScanBluetooth:callback:)
    func startScanBluetooth(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.startScan(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc func stopScanBlueTooth() {
        BlueToothPluginService.shared.stopScan()
    }

    @objc(startConnectPeripheral:callback:)
    func startConnectPeripheral(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.connect(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc func cancelPeripheralConnection() {
        BlueToothPluginService.shared.cancelConnection()
    }

    @objc(isPeripheralConnected:)
    func isPeripheralConnected(_ options: NSDictionary?) -> NSNumber {
        NSNumber(value: BlueToothPluginService.shared.isConnected(options: (options as? [String: Any]) ?? [:]))
    }

    @objc(sendData:callback:)
    func sendData(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.sendData(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc(getPeripheralFucs:callback:)
    func getPeripheralFucs(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.getPeripheralFuncs(callback: callback)
    }

    @objc(startShaking:)
    func startShaking(_ options: NSDictionary?) {
        BlueToothPluginService.shared.startShaking((options as? [String: Any]) ?? [:])
    }

    @objc func stopShaking() {
        BlueToothPluginService.shared.stopShaking()
    }

    @objc(shakeUpdateParams:)
    func shakeUpdateParams(_ options: NSDictionary?) {
        BlueToothPluginService.shared.shakeUpdateParams((options as? [String: Any]) ?? [:])
    }

    @objc func getMusicList() -> [[String: Any]] {
        BlueToothPluginService.shared.getMusicList()
    }

    @objc(setMusicPlayList:)
    func setMusicPlayList(_ options: NSDictionary?) {
        BlueToothPluginService.shared.setMusicPlayList((options as? [String: Any]) ?? [:])
    }

    @objc(musicStartPlay:callback:)
    func musicStartPlay(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.musicStartPlay((options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc func musicStop() { BlueToothPluginService.shared.musicStop() }
    @objc func musicPause() { BlueToothPluginService.shared.musicPause() }
    @objc func musicContinuePlay() { BlueToothPluginService.shared.musicContinuePlay() }
    @objc func musicPlayNext() { BlueToothPluginService.shared.musicPlayNext() }
    @objc func musicPlayPre() { BlueToothPluginService.shared.musicPlayPre() }

    @objc(musicSeek:)
    func musicSeek(_ options: NSDictionary?) {
        BlueToothPluginService.shared.musicSeek((options as? [String: Any]) ?? [:])
    }

    @objc func musicIsPlaying() -> NSNumber {
        NSNumber(value: BlueToothPluginService.shared.musicIsPlaying())
    }

    @objc(musicUpdateParams:)
    func musicUpdateParams(_ options: NSDictionary?) {
        BlueToothPluginService.shared.musicUpdateParams((options as? [String: Any]) ?? [:])
    }

    @objc(startRecording:)
    func startRecording(_ options: NSDictionary?) {
        BlueToothPluginService.shared.startRecording((options as? [String: Any]) ?? [:])
    }

    @objc func stopRecording() {
        BlueToothPluginService.shared.stopRecording()
    }

    @objc(recordingUpdateParams:)
    func recordingUpdateParams(_ options: NSDictionary?) {
        BlueToothPluginService.shared.recordingUpdateParams((options as? [String: Any]) ?? [:])
    }

    @objc(startCustomPresetMode:callback:)
    func startCustomPresetMode(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.startCustomPresetMode((options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc func stopCustomPresetMode() {
        BlueToothPluginService.shared.stopCustomPresetMode()
    }

    @objc func stopListModeWaves() {
        BlueToothPluginService.shared.stopListModeWaves()
    }

    @objc(startGyro:callback:)
    func startGyro(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BlueToothPluginService.shared.startGyro((options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc func stopGyro() {
        BlueToothPluginService.shared.stopGyro()
    }
}
