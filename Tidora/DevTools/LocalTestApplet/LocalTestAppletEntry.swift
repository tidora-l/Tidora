//
//  LocalTestAppletEntry.swift
//  Tidora
//
//  Local native-plugin test applet entry (bundled WGT). Remove before release:
//  1. Delete this `DevTools/LocalTestApplet` folder.
//  2. Delete `Resources/UniMP/Apps/__UNI__B7BBF50.wgt`.
//  3. Delete `Info.plist` -> `LocalTestApplet`.
//  4. Delete the `LocalTestAppletButton()` overlay line in `AuthView`.
//

import SwiftUI

enum LocalTestAppletLauncher {
    private static var config: [String: Any]? {
        Bundle.main.object(forInfoDictionaryKey: "LocalTestApplet") as? [String: Any]
    }

    static var appID: String {
        (config?["AppID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    static var wgtResourceName: String {
        (config?["WgtResourceName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    static var isAvailable: Bool {
        !appID.isEmpty && Bundle.main.path(forResource: wgtResourceName, ofType: "wgt") != nil
    }

    /// Reinstalls the bundled WGT on every launch so the latest local package always runs.
    static func open(completion: @escaping (String?) -> Void) {
        guard let wgtPath = Bundle.main.path(forResource: wgtResourceName, ofType: "wgt"), !appID.isEmpty else {
            completion("Local test WGT is missing.")
            return
        }
        do {
            try DCUniMPSDKEngine.installUniMPResource(withAppid: appID, resourceFilePath: wgtPath, password: nil)
        } catch {
            completion("Install failed: \(error.localizedDescription)")
            return
        }

        let configuration = DCUniMPConfiguration()
        configuration.extraData = ["source": "local-test-entry", "kfPremium": 0]
        configuration.enableBackground = false
        UniMiniAppManager.shared.openInstalled(appID: appID, configuration: configuration) { opened in
            completion(opened ? nil : "Unable to open the local test applet.")
        }
    }
}

struct LocalTestAppletButton: View {
    @State private var isOpening = false
    @State private var errorMessage: String?

    var body: some View {
        if LocalTestAppletLauncher.isAvailable {
            Button {
                guard !isOpening else { return }
                isOpening = true
                LocalTestAppletLauncher.open { message in
                    isOpening = false
                    errorMessage = message
                }
            } label: {
                Group {
                    if isOpening {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text("TEST")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.6)
                    }
                }
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Color.orange))
                .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 18)
            .padding(.bottom, 24)
            .accessibilityLabel("Open local test applet")
            .alert(
                "Local Test Applet",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }
}
