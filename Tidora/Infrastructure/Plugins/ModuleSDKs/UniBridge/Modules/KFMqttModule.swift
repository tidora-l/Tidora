import Foundation

public extension KFMqttModule {
    @objc(connect:callback:)
    func connect(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.connect(options: options, callback: callback)
    }

    @objc(fuc_connect:callback:)
    func fuc_connect(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        connect(options, callback: callback)
    }

    @objc(disConnect:callback:)
    func disConnect(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.disconnect()
    }

    @objc(fuc_disConnect:callback:)
    func fuc_disConnect(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        disConnect(options, callback: callback)
    }

    @objc func checkStatusSync() -> NSNumber {
        NSNumber(value: MQTTPluginService.shared.checkStatusSync())
    }

    @objc(subscribeToTopic:callback:)
    func subscribeToTopic(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.subscribe(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc(fuc_subscribeToTopic:callback:)
    func fuc_subscribeToTopic(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        subscribeToTopic(options, callback: callback)
    }

    @objc(unsubscribeTopic:callback:)
    func unsubscribeTopic(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.unsubscribe(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc(fuc_unsubscribeTopic:callback:)
    func fuc_unsubscribeTopic(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        unsubscribeTopic(options, callback: callback)
    }

    @objc(sendMsg:callback:)
    func sendMsg(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.sendMsg(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc(syncMessage:callback:)
    func syncMessage(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.syncMessage(options: options, variant: .standard, callback: callback)
    }

    @objc(syncMessageCh:callback:)
    func syncMessageCh(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.syncMessage(options: options, variant: .ch, callback: callback)
    }

    @objc(syncClubMember:callback:)
    func syncClubMember(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.syncClubMember(options: options, callback: callback)
    }

    @objc(setAppBadgeNumber:)
    func setAppBadgeNumber(_ options: NSDictionary?) {
        MQTTPluginService.shared.setAppBadgeNumber((options as? [String: Any]) ?? [:])
    }

    @objc(requestAPNSToken:callback:)
    func requestAPNSToken(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.requestAPNSToken(callback: callback)
    }

    @objc(registerRemoteAPNS:callback:)
    func registerRemoteAPNS(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.registerRemoteAPNS(callback: callback)
    }

    @objc(getRemoteAPNSInfo:callback:)
    func getRemoteAPNSInfo(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.getRemoteAPNSInfo(callback: callback)
    }

    @objc(deleteRemoteAPNSInfo:callback:)
    func deleteRemoteAPNSInfo(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        MQTTPluginService.shared.deleteRemoteAPNSInfo(callback: callback)
    }
}
