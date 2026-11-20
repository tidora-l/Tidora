import Foundation

public extension KFAudioModule {
    @objc
    func startRing(_ options: NSDictionary?) {
        let path = options?["path"] as? String
        let repeatPlayback = boolValue(options?["repeat"], default: true)
        let speakerOut = boolValue(options?["isOut"], default: false)
        Task { @MainActor in
            AudioPluginService.shared.startRing(path: path, repeat: repeatPlayback, speakerOut: speakerOut)
        }
    }

    @objc
    func stopRing(_ options: NSDictionary?) {
        let isConnectCall = boolValue(options?["isConnectCall"], default: false)
        Task { @MainActor in
            AudioPluginService.shared.stopRing(isConnectCall: isConnectCall)
        }
    }

    @objc
    func playSound(_ options: NSDictionary?) {
        let path = options?["path"] as? String
        Task { @MainActor in
            AudioPluginService.shared.playSound(path: path)
        }
    }

    @objc
    func setAudioSessionActive(_ options: NSDictionary?) {
        let activeRaw = stringValue(options?["active"])
        let active = activeRaw.isEmpty || (Int(activeRaw) ?? 1) > 0
        Task { @MainActor in
            AudioPluginService.shared.setAudioSessionActive(active)
        }
    }

    @objc
    func getRingPath() -> String {
        Bundle.main.url(forResource: "voip_call", withExtension: "mp3", subdirectory: "Sounds")?.path
            ?? Bundle.main.path(forResource: "voip_call", ofType: "mp3")
            ?? ""
    }

    @objc
    func setAudioSession(_ options: NSDictionary?) {
        let category = options?["category"] as? String
        Task { @MainActor in
            AudioPluginService.shared.setAudioSession(category: category)
        }
    }

    private func stringValue(_ value: Any?) -> String {
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }

    private func boolValue(_ value: Any?, default defaultValue: Bool) -> Bool {
        if let bool = value as? Bool { return bool }
        if let number = value as? NSNumber { return number.boolValue }
        if let string = value as? String { return (string as NSString).boolValue }
        return defaultValue
    }
}
