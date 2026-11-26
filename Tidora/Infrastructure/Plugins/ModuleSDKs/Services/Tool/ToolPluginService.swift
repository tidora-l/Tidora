//
//  ToolPluginService.swift
//  Tidora
//
//  Swift port of high-frequency KFToolModule utilities (device / network / clipboard / disk).
//  Additional Tool APIs will be added incrementally.
//

import CoreLocation
import CoreTelephony
import Foundation
import Kingfisher
import Network
import UIKit

final class ToolPluginService {
    static let shared = ToolPluginService()

    private let locationProvider = ToolLocationProvider()
    private var screenshotCallback: WXModuleKeepAliveCallback?
    private var screenshotObservers: [NSObjectProtocol] = []
    private let pageShield = PageScreenShieldHub()

    private init() {}

    func deviceID() -> String {
        AppletInitUtil.deviceID()
    }

    func appInfo() -> [String: Any] {
        var appName = NativePluginConfig.appName
        if appName.isEmpty {
            let info = Bundle.main.infoDictionary ?? [:]
            appName = (info["CFBundleDisplayName"] as? String) ?? (info["CFBundleName"] as? String) ?? ""
        }
        return [
            "name": appName,
            "logo": NativePluginConfig.appLogo
        ]
    }

    func vpnConnected() -> Bool {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any],
              let scopes = settings["__SCOPED__"] as? [String: Any] else {
            return false
        }
        for key in scopes.keys {
            if key.contains("tap") || key.contains("tun") || key.contains("ppp") || key.contains("ipsec") {
                return true
            }
        }
        return false
    }

    func proxyOpened() -> Bool {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any] else {
            return false
        }
        if let httpEnable = settings["HTTPEnable"] as? NSNumber, httpEnable.boolValue {
            return true
        }
        if let httpsEnable = settings["HTTPSEnable"] as? NSNumber, httpsEnable.boolValue {
            return true
        }
        return false
    }

    func carrierInfo() -> String {
        let networkInfo = CTTelephonyNetworkInfo()
        guard let providers = networkInfo.serviceSubscriberCellularProviders, !providers.isEmpty else {
            return ""
        }
        return providers.values.map { carrier in
            [
                carrier.carrierName,
                carrier.isoCountryCode,
                carrier.mobileNetworkCode,
                carrier.mobileCountryCode
            ].map { $0 ?? "(null)" }.joined(separator: "|")
        }.joined(separator: ",")
    }

    func diskInfo() -> [String: Any] {
        let home = NSHomeDirectory() as NSString
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: home as String),
              let free = attrs[.systemFreeSize] as? NSNumber,
              let total = attrs[.systemSize] as? NSNumber else {
            return ["free": 0, "total": 0]
        }
        return [
            "free": free.int64Value,
            "total": total.int64Value
        ]
    }

    func clipboardData() -> String {
        UIPasteboard.general.string ?? ""
    }

    func batteryInfo() -> [String: Any] {
        UIDevice.current.isBatteryMonitoringEnabled = true
        return [
            "level": UIDevice.current.batteryLevel,
            "state": UIDevice.current.batteryState.rawValue
        ]
    }

    func agoraVersion() -> Int {
        422
    }

    func thermalStatus() -> Int {
        ProcessInfo.processInfo.thermalState.rawValue
    }

    func deleteFile(options: NSDictionary?, callback: WXModuleCallback?) {
        guard let path = options?["path"] as? String, !path.isEmpty else {
            callback?(["status": 0])
            return
        }
        let manager = FileManager.default
        var removed = false
        if manager.fileExists(atPath: path) {
            do {
                try manager.removeItem(atPath: path)
                removed = true
            } catch {
                AppLogger.error("ToolModule.deleteFile failed path=\(path) error=\(error)", category: .general)
            }
        }
        callback?(["status": removed ? 1 : 0])
    }

    func imageCached(url: String) -> Bool {
        ImageCache.default.isCached(forKey: url)
    }

    func imageCacheByUrl(url: String) {
        guard !imageCached(url: url), let target = URL(string: url) else { return }
        KingfisherManager.shared.retrieveImage(with: target) { result in
            if case .failure(let error) = result {
                AppLogger.info("ToolModule.imageCacheByUrl url=\(url) error=\(error)", category: .general)
            }
        }
    }

    /// Same contract as Uni fallback `uni.setKeepScreenOn({ keepScreenOn })` / PDR `setWakelock`.
    /// Also sync IJKMediaModule.appIdleTimerDisabled: UniMP IJK rewrites idleTimerDisabled from
    /// (appFlag || mediaFlag) on play/stop, so writing UIApplication alone gets overwritten.
    func setKeepScreen(_ enabled: Bool) {
        let apply = {
            if let module = Self.ijkMediaModule() {
                module.setValue(enabled, forKey: "appIdleTimerDisabled")
            }
            UIApplication.shared.isIdleTimerDisabled = enabled
            AppLogger.info(
                "ToolModule.setKeepScreen keepScreenOn=\(enabled) idleTimerDisabled=\(UIApplication.shared.isIdleTimerDisabled)",
                category: .general
            )
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }

    private static func ijkMediaModule() -> NSObject? {
        guard let cls = NSClassFromString("IJKMediaModule") as? NSObject.Type else { return nil }
        let selector = NSSelectorFromString("sharedModule")
        guard cls.responds(to: selector) else { return nil }
        return cls.perform(selector)?.takeUnretainedValue() as? NSObject
    }

    func locationAuthorizationStatusSync() -> Int {
        locationProvider.isAuthorized ? 1 : 0
    }

    func requestLocationAuthorization(callback: WXModuleKeepAliveCallback?) {
        locationProvider.requestAuthorization { granted in
            callback?(granted ? 1 : 0, false)
        }
    }

    func getCurrentLocation(callback: WXModuleKeepAliveCallback?) {
        locationProvider.requestLocation { (result: Result<CLLocation, Error>) in
            switch result {
            case let .success(location):
                Self.reverseGeocode(location, callback: callback)
            case let .failure(error):
                let payload: [String: Any] = Self.locationFailurePayload(error)
                callback?(payload, false)
            }
        }
    }

    private static func reverseGeocode(_ location: CLLocation, callback: WXModuleKeepAliveCallback?) {
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { (placemarks: [CLPlacemark]?, _: Error?) in
            let placemark: CLPlacemark? = placemarks?.first
            let payload: [String: Any] = locationSuccessPayload(location: location, placemark: placemark)
            callback?(payload, false)
        }
    }

    private static func locationSuccessPayload(location: CLLocation, placemark: CLPlacemark?) -> [String: Any] {
        let coordinate: CLLocationCoordinate2D = location.coordinate
        let longitude: String = String(coordinate.longitude)
        let latitude: String = String(coordinate.latitude)
        let country: String = placemark?.country ?? ""
        let countryCode: String = placemark?.isoCountryCode ?? ""
        let feature: String = placemark?.name ?? ""
        let address: String = placemark?.thoroughfare ?? ""
        let addressTwo: String = placemark?.subThoroughfare ?? ""
        let prov: String = placemark?.locality ?? ""
        let city: String = placemark?.subLocality ?? ""
        let area: String = placemark?.administrativeArea ?? ""

        var payload: [String: Any] = [:]
        payload["longitude"] = longitude
        payload["latitude"] = latitude
        payload["country"] = country
        payload["countryCode"] = countryCode
        payload["feature"] = feature
        payload["address"] = address
        payload["addressTwo"] = addressTwo
        payload["prov"] = prov
        payload["city"] = city
        payload["area"] = area
        return payload
    }

    private static func locationFailurePayload(_ error: Error) -> [String: Any] {
        let message: String = error.localizedDescription
        var payload: [String: Any] = [:]
        payload["code"] = "2"
        payload["message"] = message
        return payload
    }

    func startScreenShotMonitor(callback: WXModuleKeepAliveCallback?) {
        let start: () -> Void = { [weak self] in
            guard let self else { return }
            self.stopScreenShotMonitor()
            self.screenshotCallback = callback
            AppLogger.info("ToolModule.startScreenShotMonitor", category: .general)
            if UIScreen.main.isCaptured {
                self.emitScreenCaptureEvent(type: 2)
            }
            let center = NotificationCenter.default
            self.screenshotObservers.append(
                center.addObserver(
                    forName: UIApplication.userDidTakeScreenshotNotification,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    self?.emitScreenCaptureEvent(type: 1)
                }
            )
            self.screenshotObservers.append(
                center.addObserver(
                    forName: UIScreen.capturedDidChangeNotification,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    self?.emitScreenCaptureEvent(type: 2)
                }
            )
        }
        if Thread.isMainThread {
            start()
        } else {
            DispatchQueue.main.async {
                start()
            }
        }
    }

    func stopScreenShotMonitor() {
        let stop: () -> Void = { [weak self] in
            guard let self else { return }
            let center = NotificationCenter.default
            self.screenshotObservers.forEach(center.removeObserver)
            self.screenshotObservers.removeAll()
            self.screenshotCallback = nil
            AppLogger.info("ToolModule.stopScreenShotMonitor", category: .general)
        }
        if Thread.isMainThread {
            stop()
        } else {
            DispatchQueue.main.async {
                stop()
            }
        }
    }

    func addScreenShield(options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        DispatchQueue.main.async {
            let reply: (Bool) -> Void = { ok in
                AppLogger.info("ToolModule.addScreenShield => \(ok)", category: .general)
                callback?(NSNumber(value: ok), false)
            }
            guard let options = options as? [String: Any] else {
                reply(false)
                return
            }

            // Always arm overlay shield when a floating overlay is attached (call / Income float).
            let overlayTarget = KFOverlayViewComponent.activeOverlayShieldTarget()
            let overlayInstalled = KFOverlayViewComponent.installActiveOverlayScreenShield()

            let route = ((options["route"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if route.isEmpty {
                // No route: overlay-only / arm-for-later (aligned with reference empty-route path).
                reply(overlayInstalled || overlayTarget != nil)
                return
            }

            // Route provided (plugin-lab / privacy pages): wrap the page even if a small
            // overlay-view already claimed shield ownership. Otherwise Income float would
            // swallow addScreenShield and the page itself would stay unprotected.
            let host = self.pageShield.resolveHost(forRoute: route)
            let wrapped = self.pageShield.wrap(host)
            reply(wrapped || overlayInstalled || overlayTarget != nil)
        }
    }

    func removeScreenShield(options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        DispatchQueue.main.async {
            var removed = false
            KFOverlayViewComponent.clearActiveOverlayScreenShieldRequest()
            removed = KFOverlayViewComponent.forceUnwrapActiveOverlayScreenShield() || removed
            removed = self.pageShield.unwrapEverywhere() || removed

            if let options = options as? [String: Any] {
                let route = ((options["route"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !route.isEmpty {
                    let host = self.pageShield.resolveHost(forRoute: route)
                    removed = self.pageShield.unwrap(host) || removed
                }
            }
            AppLogger.info("ToolModule.removeScreenShield => \(removed)", category: .general)
            callback?(NSNumber(value: removed), false)
        }
    }

    private func emitScreenCaptureEvent(type: Int) {
        let payload: [String: Any] = [
            "type": NSNumber(value: type),
            "isCaptured": NSNumber(value: UIScreen.main.isCaptured)
        ]
        AppLogger.info("ToolModule.screenEvent \(payload)", category: .general)
        if Thread.isMainThread {
            screenshotCallback?(payload, true)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.screenshotCallback?(payload, true)
            }
        }
    }
}

private final class ToolLocationProvider: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var authorizationCompletion: ((Bool) -> Void)?
    private var locationCompletion: ((Result<CLLocation, Error>) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    var isAuthorized: Bool {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return true
        default:
            return false
        }
    }

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        authorizationCompletion = completion
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            finishAuthorization(true)
        case .denied, .restricted:
            finishAuthorization(false)
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        @unknown default:
            finishAuthorization(false)
        }
    }

    func requestLocation(completion: @escaping (Result<CLLocation, Error>) -> Void) {
        locationCompletion = completion
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            finishLocation(.failure(ToolLocationError.denied))
        @unknown default:
            finishLocation(.failure(ToolLocationError.unavailable))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            finishAuthorization(true)
            if locationCompletion != nil {
                manager.requestLocation()
            }
        case .denied, .restricted:
            finishAuthorization(false)
            finishLocation(.failure(ToolLocationError.denied))
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            finishLocation(.failure(ToolLocationError.unavailable))
            return
        }
        finishLocation(.success(location))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finishLocation(.failure(error))
    }

    private func finishAuthorization(_ granted: Bool) {
        authorizationCompletion?(granted)
        authorizationCompletion = nil
    }

    private func finishLocation(_ result: Result<CLLocation, Error>) {
        locationCompletion?(result)
        locationCompletion = nil
    }
}

private enum ToolLocationError: LocalizedError {
    case denied
    case unavailable

    var errorDescription: String? {
        switch self {
        case .denied:
            return "Location permission was denied."
        case .unavailable:
            return "Current location is unavailable."
        }
    }
}

/// Route-scoped secure wrap for Uni pages (overlay path is handled by KFOverlayViewComponent).
private final class PageScreenShieldHub {
    private let containerTag = 910_208
    private let plateTag = 910_209

    func resolveHost(forRoute route: String) -> UIView? {
        if let matched = hostView(forRoute: route) {
            return matched
        }
        // Acceptance pages often pass $page.path that does not match frame href exactly.
        // Fall back to the active UniMP root so shield still applies.
        if let uniView = Self.uniRootView(),
           uniView.bounds.width > 1,
           uniView.bounds.height > 1 {
            return uniView
        }
        return preferredRootView()
    }

    func hostView(forRoute route: String) -> UIView? {
        guard !route.isEmpty, let root = preferredRootView() else { return nil }
        let needle = route.hasPrefix("/") ? String(route.dropFirst()) : route
        return findFrame(matching: needle, under: root)
            ?? findFrame(matching: route, under: root)
    }

    @discardableResult
    func wrap(_ host: UIView?) -> Bool {
        guard let host else { return false }
        if host.subviews.contains(where: { $0 is OverlaySecureField }) {
            return true
        }

        host.layoutIfNeeded()
        let shield = OverlaySecureField(frame: host.bounds)
        shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        shield.backgroundColor = .white
        shield.isUserInteractionEnabled = true
        // Force UITextField to create its secure container before we adopt children.
        shield.setNeedsLayout()
        shield.layoutIfNeeded()

        let canvas: UIView
        if let existing = shield.subviews.first {
            existing.tag = containerTag
            existing.isUserInteractionEnabled = true
            existing.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            canvas = existing
        } else {
            let tray = UIView(frame: shield.bounds)
            tray.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            tray.tag = containerTag
            tray.isUserInteractionEnabled = true
            shield.addSubview(tray)
            canvas = tray
        }

        let children = Array(host.subviews)
        for child in children {
            canvas.addSubview(child)
        }

        // White plate outside the secure canvas so system screenshots stay white.
        let plate = UIImageView(image: Self.solidWhiteTile())
        plate.frame = shield.bounds
        plate.contentMode = .scaleToFill
        plate.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        plate.isUserInteractionEnabled = false
        plate.tag = plateTag
        shield.insertSubview(plate, at: 0)

        if let badge = UIImage(named: "screen_shield") {
            let side = max(64, shield.bounds.width - 64)
            let mark = UIImageView(image: badge)
            mark.contentMode = .scaleAspectFit
            mark.frame = CGRect(
                x: 32,
                y: (shield.bounds.height - side) / 2,
                width: side,
                height: side
            )
            mark.autoresizingMask = [
                .flexibleLeftMargin, .flexibleRightMargin,
                .flexibleTopMargin, .flexibleBottomMargin
            ]
            shield.insertSubview(mark, at: 0)
        }

        host.insertSubview(shield, at: 0)
        return true
    }

    @discardableResult
    func unwrap(_ host: UIView?) -> Bool {
        guard let host else { return false }
        guard let shield = host.subviews.first(where: { $0 is OverlaySecureField }) as? OverlaySecureField else {
            return false
        }
        let tray = shield.viewWithTag(containerTag)
            ?? shield.subviews.first(where: { $0.tag == containerTag })
            ?? shield.subviews.first
        let nested = tray?.subviews ?? []
        for child in nested {
            let name = String(describing: type(of: child))
            if name.contains("UIText") { continue }
            host.addSubview(child)
        }
        shield.removeFromSuperview()
        return true
    }

    @discardableResult
    func unwrapEverywhere() -> Bool {
        var removed = false
        for window in visibleWindows() {
            removed = unwrapTree(window) || removed
        }
        if let uniView = Self.uniRootView() {
            removed = unwrap(uniView) || removed
            removed = unwrapTree(uniView) || removed
        }
        return removed
    }

    private func unwrapTree(_ root: UIView) -> Bool {
        var removed = false
        for child in Array(root.subviews) {
            if child is OverlaySecureField {
                removed = unwrap(root) || removed
            } else {
                removed = unwrapTree(child) || removed
            }
        }
        return removed
    }

    private func preferredRootView() -> UIView? {
        if let uniView = Self.uniRootView(), uniView.window != nil {
            return uniView
        }
        guard let window = preferredWindow() else { return nil }
        if let presented = window.rootViewController?.presentedViewController {
            return presented.view
        }
        return window.rootViewController?.view ?? window
    }

    private func preferredWindow() -> UIWindow? {
        let windows = visibleWindows()
        if let uniWindow = Self.uniRootView()?.window {
            return uniWindow
        }
        return windows.first(where: \.isKeyWindow)
            ?? windows.first(where: { !$0.isHidden && $0.alpha > 0.01 })
            ?? windows.first
    }

    private func visibleWindows() -> [UIWindow] {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
    }

    private static func uniRootView() -> UIView? {
        DCUniMPSDKEngine.getUniMPViewController().view as UIView?
    }

    private func findFrame(matching route: String, under root: UIView) -> UIView? {
        guard !route.isEmpty else { return nil }
        var queue: [UIView] = [root]
        let frameClass: AnyClass? = NSClassFromString("PDRCoreAppFrame")
        while !queue.isEmpty {
            let node = queue.removeFirst()
            if let frameClass, node.isKind(of: frameClass),
               node.responds(to: NSSelectorFromString("currenLocationHref")),
               let href = node.value(forKey: "currenLocationHref") as? String,
               href.localizedCaseInsensitiveContains(route) {
                return node
            }
            queue.append(contentsOf: node.subviews)
        }
        return nil
    }

    private static func solidWhiteTile() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2))
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
    }
}
