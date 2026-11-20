//
//  UniNativePluginRegistry.swift
//  Tidora
//
//  Registers Weex/Uni native modules and components with reference-compatible names
//  so server-delivered WGTs can call uni.requireNativePlugin.
//

import Foundation

enum UniNativePluginRegistry {
    private static var didRegister = false

    static func registerAll() {
        guard !didRegister else { return }
        didRegister = true

        // Agora RTC — names must match reference sheepCore registration.
        WXSDKEngine.registerModule("Agora-RTC-EngineModule", with: NSClassFromString("AgoraRtcEngineModule"))
        WXSDKEngine.registerModule("Agora-RTC-ChannelModule", with: NSClassFromString("AgoraRtcChannelModule"))
        WXSDKEngine.registerComponent("Agora-RTC-SurfaceView", with: NSClassFromString("AgoraRtcSurfaceView"))
        WXSDKEngine.registerComponent("Agora-RTC-TextureView", with: NSClassFromString("AgoraRtcTextureView"))

        // Native plugin modules (Swift services behind thin Uni bridges).
        // Classes are registered as they are ported; missing classes are skipped safely.
        registerModule("ImageBrowserModule", className: "KFImageBrowserModule")
        registerModule("ToolModule", className: "KFToolModule")
        registerModule("HWUniNativePlugin-ToolModule", className: "KFLegacyToolModule")
        registerModule("AudioModule", className: "KFAudioModule")
        registerModule("DBModule", className: "KFDBModule")
        registerModule("MqttModule", className: "KFMqttModule")
        registerModule("IAPModule", className: "KFIAPModule")
        registerModule("UploadModule", className: "KFUploadModule")
        registerModule("APPLetModule", className: "KFAPPLetModule")
        registerModule("AdjustModule", className: "KFAdjustModule")
        registerModule("BuglyModule", className: "BuglyModule")
        registerModule("TFLiteModule", className: "KFTFLiteModule")
        registerModule("LogModule", className: "KFLogModule")
        registerModule("InterfaceAgentModule", className: "KFInterfaceAgentModule")
        registerModule("AmplifyLivenessModule", className: "KFAmplifyLivenessModule")
        registerModule("BlueToothModule", className: "BlueToothModule")

        registerComponent("nav-anim-lottie", className: "KFLottieComponent")
        registerComponent("nav-anim-svga", className: "KFSvgaComment")
        registerComponent("nav-video-player", className: "KFVideoPlayerComponent")
        registerComponent("nav-system-album", className: "KFAlbumComponent")
        registerComponent("nav-video-read-after", className: "NTVideoReadAfterComponent")
        registerComponent("nav-video-record-play", className: "NTVideoRecordAndPlayComponent")
        registerComponent("overlay-view", className: "KFOverlayViewComponent")
        registerComponent("overlay-slot", className: "KFOverlaySlotComponent")

        AppLogger.info("UniNativePluginRegistry: Agora and available native plugins registered")
    }

    private static func registerModule(_ name: String, className: String) {
        guard let cls = NSClassFromString(className) else { return }
        WXSDKEngine.registerModule(name, with: cls)
    }

    private static func registerComponent(_ name: String, className: String) {
        guard let cls = NSClassFromString(className) else { return }
        WXSDKEngine.registerComponent(name, with: cls)
    }
}
