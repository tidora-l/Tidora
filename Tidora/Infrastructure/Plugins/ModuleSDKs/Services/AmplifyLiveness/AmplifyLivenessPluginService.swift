//
//  AmplifyLivenessPluginService.swift
//  Tidora
//
//  Swift port of AmplifyLivenessManager / LivenessFaceManager: presents AWS Face Liveness
//  with temporary credentials from JS and replies { code, session_id }.
//

import SwiftUI
import UIKit
#if canImport(FaceLiveness)
import Amplify
import AWSCognitoAuthPlugin
import AWSPluginsCore
import FaceLiveness
#endif

@MainActor
final class AmplifyLivenessPluginService {
    static let shared = AmplifyLivenessPluginService()

    private static let requiredKeys = ["session_id", "access_key_id", "secret_access_key", "session_token", "region"]
    private var hostView: UIView?

    private init() {
#if canImport(FaceLiveness)
        do {
            try Amplify.add(plugin: AWSCognitoAuthPlugin())
            try Amplify.configure()
        } catch {
            AppLogger.error("AmplifyLivenessPluginService configure failed: \(error)", category: .general)
        }
#endif
    }

    func showAmplifyLiveness(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        guard !options.isEmpty else {
            callback?(["code": 0, "message": "options is nil"], false)
            return
        }
        let values = Self.requiredKeys.compactMap { options[$0] as? String }
        guard values.count == Self.requiredKeys.count else {
            callback?(["code": 0, "message": "missing parameters"], false)
            return
        }
#if canImport(FaceLiveness)
        present(options: options) { result in
            callback?(result, false)
        }
#else
        AppLogger.error("AmplifyLivenessPluginService: FaceLiveness SDK is not linked", category: .general)
        callback?(["code": 0, "message": "FaceLiveness SDK is not linked", "session_id": options["session_id"] ?? ""], false)
#endif
    }

#if canImport(FaceLiveness)
    private func present(options: [String: Any], completion: @escaping ([String: Any]) -> Void) {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else {
            completion(["code": 0, "message": "no key window"])
            return
        }
        let view = AmplifyFaceView(options: options) { [weak self] result in
            completion(result)
            self?.hostView?.removeFromSuperview()
            self?.hostView = nil
        }
        let host = UIHostingController(rootView: view)
        host.view.frame = window.bounds
        window.addSubview(host.view)
        hostView = host.view
    }
#endif
}

#if canImport(FaceLiveness)
private struct LivenessCredentialsProvider: AWSCredentialsProvider {
    let credentials: LivenessTemporaryCredentials

    func fetchAWSCredentials() async throws -> AWSCredentials {
        credentials
    }
}

private struct LivenessTemporaryCredentials: AWSTemporaryCredentials {
    var sessionToken: String
    var expiration: Date
    var accessKeyId: String
    var secretAccessKey: String
}

private struct AmplifyFaceView: View {
    let options: [String: Any]
    let onResult: ([String: Any]) -> Void
    @State private var isPresented = true

    private func string(_ key: String) -> String {
        options[key] as? String ?? ""
    }

    var body: some View {
        let provider = LivenessCredentialsProvider(credentials: LivenessTemporaryCredentials(
            sessionToken: string("session_token"),
            expiration: .distantFuture,
            accessKeyId: string("access_key_id"),
            secretAccessKey: string("secret_access_key")
        ))
        FaceLivenessDetectorView(
            sessionID: string("session_id"),
            credentialsProvider: provider,
            region: string("region"),
            isPresented: $isPresented,
            onCompletion: { result in
                var code = 0
                if case .success = result { code = 1 }
                if case .failure(.userCancelled) = result { isPresented = false }
                onResult(["code": code, "session_id": string("session_id")])
            }
        )
        .id(isPresented)
    }
}
#endif
