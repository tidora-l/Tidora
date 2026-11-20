//
//  MQTTConnectionManager.swift
//  Tidora
//
//  Swift port of KFMqttManager on top of the MQTTClient pod: one persistent session,
//  auto reconnect on network changes, events forwarded to MqttModule.connect.
//

import Foundation
import Network
#if canImport(MQTTClient)
import MQTTClient
#endif

final class MQTTConnectionManager: NSObject {
    static let shared = MQTTConnectionManager()

    enum Status: Int {
        case disconnected = 0
        case connecting
        case connected
        case reconnecting
    }

    private enum Event: Int {
        case connected = 100
        case reconnected = 101
        case closed = 102
    }

    private(set) var status: Status = .disconnected
    var callback: (([String: Any]?) -> Void)?

    private var uniClosed = false
    private var lastNetworkState = 1
    private let pathMonitor = NWPathMonitor()
#if canImport(MQTTClient)
    private var session: MQTTSession?
#endif

    private override init() {
        super.init()
        observeNetworkStatus()
    }

    func connect(_ config: [String: Any]) {
        onMain { self.performConnect(config) }
    }

    func disconnect() {
        onMain { self.performDisconnect() }
    }

    func subscribe(_ options: [String: Any], handler: @escaping (Error?) -> Void) {
        guard let topic = validatedTopic(options, domain: "mqtt.subscribe", action: "subscribe", handler: handler) else { return }
#if canImport(MQTTClient)
        session?.subscribe(toTopic: topic, at: qos(options), subscribeHandler: { error, _ in
            handler(error)
        })
#endif
    }

    func unsubscribe(_ options: [String: Any], handler: @escaping (Error?) -> Void) {
        guard let topic = validatedTopic(options, domain: "mqtt.unsubscribe", action: "unsubscribe", handler: handler) else { return }
#if canImport(MQTTClient)
        session?.unsubscribeTopic(topic, unsubscribeHandler: { error in
            handler(error)
        })
#endif
    }

    func send(_ options: [String: Any], handler: @escaping (Error?) -> Void) {
        guard let topic = validatedTopic(options, domain: "mqtt.send.msg", action: "send msg", handler: handler) else { return }
#if canImport(MQTTClient)
        let data = (options["msg"] as? String)?.data(using: .utf8) ?? Data()
        session?.publishData(data, onTopic: topic, retain: false, qos: qos(options), publishHandler: { error in
            handler(error)
        })
#endif
    }

    // MARK: - Connection

    private func performConnect(_ config: [String: Any]) {
        AppLogger.info("MQTTConnectionManager connect status=\(status.rawValue)", category: .network)
        if status == .connecting || status == .reconnecting {
            return
        }
#if canImport(MQTTClient)
        if let host = config["mqtt_host"] as? String, intValue(config["mqtt_port_tcp"]) > 0 {
            let transport = MQTTCFSocketTransport()
            transport.host = host
            transport.port = UInt32(intValue(config["mqtt_port_tcp"]))
            let newSession: MQTTSession = MQTTSession()
            newSession.persistence.persistent = true
            newSession.transport = transport
            newSession.delegate = self
            newSession.cleanSessionFlag = false
            newSession.clientId = config["client_id"].map { "\($0)" } ?? ""
            newSession.userName = config["username"].map { "\($0)" } ?? "(null)"
            newSession.password = config["password"].map { "\($0)" } ?? ""
            newSession.keepAliveInterval = 60
            session = newSession
        }
        guard let session else {
            AppLogger.error("MQTTConnectionManager connect without mqtt_host/mqtt_port_tcp and no session", category: .network)
            return
        }
        if session.status == .connected || session.status == .connecting {
            return
        }
        status = .connecting
        uniClosed = false
        session.connectAndWaitTimeout(1)
#else
        AppLogger.error("MQTTConnectionManager: MQTTClient pod is not installed", category: .network)
#endif
    }

    private func performDisconnect() {
        NSObject.cancelPreviousPerformRequests(withTarget: self)
#if canImport(MQTTClient)
        guard let session, session.status == .connected else {
            AppLogger.error("MQTTConnectionManager disconnect while not connected", category: .network)
            return
        }
        uniClosed = true
        session.close(disconnectHandler: nil)
#endif
    }

    private func reconnect() {
#if canImport(MQTTClient)
        guard let session, session.status != .connected else { return }
        status = .reconnecting
        session.connect()
#endif
    }

    // MARK: - Network

    private func observeNetworkStatus() {
        lastNetworkState = 1
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let state: Int
            if path.status != .satisfied {
                state = 0
            } else if path.usesInterfaceType(.cellular) {
                state = 1
            } else {
                state = 2
            }
            DispatchQueue.main.async {
                self?.networkChanged(to: state)
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "tidora.plugin.mqtt.path"))
    }

    private func networkChanged(to state: Int) {
        guard state != lastNetworkState else { return }
        lastNetworkState = state
        if state > 0, status == .disconnected, !uniClosed {
            reconnect()
        }
    }

    // MARK: - Helpers

    private func validatedTopic(_ options: [String: Any], domain: String, action: String, handler: (Error?) -> Void) -> String? {
        guard status == .connected else {
            handler(Self.error(domain, "\(action) while mqtt is not connected!"))
            return nil
        }
        let topic = options["topic"] as? String ?? ""
        if topic.contains("undefined") {
            handler(Self.error(domain, "\(action) while topic contain undefined!"))
            return nil
        }
        if topic.isEmpty {
            handler(Self.error(domain, "\(action) while topic is empty!"))
            return nil
        }
        return topic
    }

    private static func error(_ domain: String, _ message: String) -> NSError {
        NSError(domain: domain, code: -1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func intValue(_ value: Any?) -> Int {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return (string as NSString).integerValue }
        return 0
    }

#if canImport(MQTTClient)
    private func qos(_ options: [String: Any]) -> MQTTQosLevel {
        MQTTQosLevel(rawValue: UInt8(clamping: intValue(options["level"]))) ?? .atMostOnce
    }
#endif

    private func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }
}

#if canImport(MQTTClient)
extension MQTTConnectionManager: MQTTSessionDelegate {
    @objc(connected:)
    func connected(_ session: MQTTSession) {
        AppLogger.info("MQTTConnectionManager connected", category: .network)
        let event: Event = status == .reconnecting ? .reconnected : .connected
        callback?(["type": event.rawValue, "data": [String: Any]()])
        status = .connected
    }

    @objc(connectionClosed:)
    func connectionClosed(_ session: MQTTSession) {
        AppLogger.info("MQTTConnectionManager closed", category: .network)
        status = .disconnected
        if !uniClosed {
            callback?(["type": Event.closed.rawValue, "data": [String: Any]()])
        }
    }

    @objc(connectionError:error:)
    func connectionError(_ session: MQTTSession, error: Error?) {
        AppLogger.error("MQTTConnectionManager error: \(String(describing: error))", category: .network)
    }

    @objc(newMessageWithFeedback:data:onTopic:qos:retained:mid:)
    func newMessage(withFeedback session: MQTTSession, data: Data, onTopic topic: String, qos: MQTTQosLevel, retained: Bool, mid: UInt32) -> Bool {
        if !topic.contains("toy") {
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            callback?(json)
        }
        return true
    }
}
#endif
