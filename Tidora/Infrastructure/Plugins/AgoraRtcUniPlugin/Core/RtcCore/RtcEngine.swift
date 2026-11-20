//
//  RtcEngine.swift
//  RCTAgora
//
//  Created by LXH on 2020/4/13.
//  Copyright (c) 2020 Syan. All rights reserved.
//

import AgoraRtcKit
import Foundation

protocol RtcEngineExInterface {
    func joinChannelExByToken(_ params: NSDictionary, _ callback: Callback)

    func updateChannelExWithMediaOptions(_ params: NSDictionary, _ callback: Callback)

    func renewTokenEx(_ params: NSDictionary, _ callback: Callback)

    func leaveChannelEx(_ params: NSDictionary, _ callback: Callback)

    func setupRemoteVideoEx(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineInterface:
    RtcEngineUserInfoInterface,
    RtcEngineAudioInterface,
    RtcEngineVideoInterface,
    RtcEngineAudioMixingInterface,
    RtcEngineAudioEffectInterface,
    RtcEngineVoiceChangerInterface,
    RtcEngineVoicePositionInterface,
    RtcEnginePublishStreamInterface,
    RtcEngineMediaRelayInterface,
    RtcEngineAudioRouteInterface,
    RtcEngineEarMonitoringInterface,
    RtcEngineDualStreamInterface,
    RtcEngineFallbackInterface,
    RtcEngineTestInterface,
    RtcEngineMediaMetadataInterface,
    RtcEngineWatermarkInterface,
    RtcEngineEncryptionInterface,
    RtcEngineAudioRecorderInterface,
    RtcEngineInjectStreamInterface,
    RtcEngineCameraInterface,
    RtcEngineStreamMessageInterface,
    RtcEngineExInterface
{
    func create(_ params: NSDictionary, _ callback: Callback)

    func destroy(_ callback: Callback)

    func setChannelProfile(_ params: NSDictionary, _ callback: Callback)

    func setClientRole(_ params: NSDictionary, _ callback: Callback)

    func joinChannel(_ params: NSDictionary, _ callback: Callback)

    func updateChannelWithMediaOptions(_ params: NSDictionary, _ callback: Callback)

    func switchChannel(_ params: NSDictionary, _ callback: Callback)

    func leaveChannel(_ callback: Callback)

    func renewToken(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func enableWebSdkInteroperability(_ params: NSDictionary, _ callback: Callback)

    func getConnectionState(_ callback: Callback)

    func sendCustomReportMessage(_ params: NSDictionary, _ callback: Callback)

    func getCallId(_ callback: Callback)

    func rate(_ params: NSDictionary, _ callback: Callback)

    func complain(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func setLogFile(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func setLogFilter(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func setLogFileSize(_ params: NSDictionary, _ callback: Callback)

    func setParameters(_ params: NSDictionary, _ callback: Callback)

    func getSdkVersion(_ callback: Callback)

    func queryDeviceScore(_ callback: Callback)

    func getErrorDescription(_ params: NSDictionary, _ callback: Callback)

    func getNativeHandle(_ callback: Callback)

    func enableDeepLearningDenoise(_ params: NSDictionary, _ callback: Callback)

    func setCloudProxy(_ params: NSDictionary, _ callback: Callback)

    func uploadLogFile(_ callback: Callback)
    
    func takeSnapshot(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineUserInfoInterface {
    func registerLocalUserAccount(_ params: NSDictionary, _ callback: Callback)

    func joinChannelWithUserAccount(_ params: NSDictionary, _ callback: Callback)

    func getUserInfoByUserAccount(_ params: NSDictionary, _ callback: Callback)

    func getUserInfoByUid(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineAudioInterface {
    func enableAudio(_ callback: Callback)

    func disableAudio(_ callback: Callback)

    func setAudioProfile(_ params: NSDictionary, _ callback: Callback)

    func adjustRecordingSignalVolume(_ params: NSDictionary, _ callback: Callback)

    func adjustUserPlaybackSignalVolume(_ params: NSDictionary, _ callback: Callback)

    func adjustPlaybackSignalVolume(_ params: NSDictionary, _ callback: Callback)

    func enableLocalAudio(_ params: NSDictionary, _ callback: Callback)

    func muteLocalAudioStream(_ params: NSDictionary, _ callback: Callback)

    func muteRemoteAudioStream(_ params: NSDictionary, _ callback: Callback)

    func muteAllRemoteAudioStreams(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func setDefaultMuteAllRemoteAudioStreams(_ params: NSDictionary, _ callback: Callback)

    func enableAudioVolumeIndication(_ params: NSDictionary, _ callback: Callback)

    func startRhythmPlayer(_ params: NSDictionary, _ callback: Callback)

    func stopRhythmPlayer(_ callback: Callback)

    func configRhythmPlayer(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineVideoInterface {
    func enableVideo(_ callback: Callback)

    func disableVideo(_ callback: Callback)

    func setVideoEncoderConfiguration(_ params: NSDictionary, _ callback: Callback)

    func startPreview(_ callback: Callback)

    func stopPreview(_ callback: Callback)

    func enableLocalVideo(_ params: NSDictionary, _ callback: Callback)

    func muteLocalVideoStream(_ params: NSDictionary, _ callback: Callback)

    func muteRemoteVideoStream(_ params: NSDictionary, _ callback: Callback)

    func muteAllRemoteVideoStreams(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func setDefaultMuteAllRemoteVideoStreams(_ params: NSDictionary, _ callback: Callback)

    func setBeautyEffectOptions(_ params: NSDictionary, _ callback: Callback)

    func enableRemoteSuperResolution(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineAudioMixingInterface {
    func startAudioMixing(_ params: NSDictionary, _ callback: Callback)

    func stopAudioMixing(_ callback: Callback)

    func pauseAudioMixing(_ callback: Callback)

    func resumeAudioMixing(_ callback: Callback)

    func adjustAudioMixingVolume(_ params: NSDictionary, _ callback: Callback)

    func adjustAudioMixingPlayoutVolume(_ params: NSDictionary, _ callback: Callback)

    func adjustAudioMixingPublishVolume(_ params: NSDictionary, _ callback: Callback)

    func getAudioMixingPlayoutVolume(_ callback: Callback)

    func getAudioMixingPublishVolume(_ callback: Callback)

    func getAudioMixingDuration(_ params: NSDictionary, _ callback: Callback)

    func getAudioMixingCurrentPosition(_ callback: Callback)

    func setAudioMixingPosition(_ params: NSDictionary, _ callback: Callback)

    func setAudioMixingPitch(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineAudioEffectInterface {
    func getEffectsVolume(_ callback: Callback)

    func setEffectsVolume(_ params: NSDictionary, _ callback: Callback)

    func setVolumeOfEffect(_ params: NSDictionary, _ callback: Callback)

    func playEffect(_ params: NSDictionary, _ callback: Callback)

    func setEffectPosition(_ params: NSDictionary, _ callback: Callback)

    func getEffectDuration(_ params: NSDictionary, _ callback: Callback)

    func getEffectCurrentPosition(_ params: NSDictionary, _ callback: Callback)

    func stopEffect(_ params: NSDictionary, _ callback: Callback)

    func stopAllEffects(_ callback: Callback)

    func preloadEffect(_ params: NSDictionary, _ callback: Callback)

    func unloadEffect(_ params: NSDictionary, _ callback: Callback)

    func pauseEffect(_ params: NSDictionary, _ callback: Callback)

    func pauseAllEffects(_ callback: Callback)

    func resumeEffect(_ params: NSDictionary, _ callback: Callback)

    func resumeAllEffects(_ callback: Callback)

    func setAudioSessionOperationRestriction(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineVoiceChangerInterface {
    @available(*, deprecated)
    func setLocalVoiceChanger(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func setLocalVoiceReverbPreset(_ params: NSDictionary, _ callback: Callback)

    func setLocalVoicePitch(_ params: NSDictionary, _ callback: Callback)

    func setLocalVoiceEqualization(_ params: NSDictionary, _ callback: Callback)

    func setLocalVoiceReverb(_ params: NSDictionary, _ callback: Callback)

    func setAudioEffectPreset(_ params: NSDictionary, _ callback: Callback)

    func setVoiceBeautifierPreset(_ params: NSDictionary, _ callback: Callback)

    func setVoiceConversionPreset(_ params: NSDictionary, _ callback: Callback)

    func setAudioEffectParameters(_ params: NSDictionary, _ callback: Callback)

    func setVoiceBeautifierParameters(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineVoicePositionInterface {
    func enableSoundPositionIndication(_ params: NSDictionary, _ callback: Callback)

    func setRemoteVoicePosition(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEnginePublishStreamInterface {
    func setLiveTranscoding(_ params: NSDictionary, _ callback: Callback)

    func addPublishStreamUrl(_ params: NSDictionary, _ callback: Callback)

    func removePublishStreamUrl(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineMediaRelayInterface {
    func startChannelMediaRelay(_ params: NSDictionary, _ callback: Callback)

    func updateChannelMediaRelay(_ params: NSDictionary, _ callback: Callback)

    func stopChannelMediaRelay(_ callback: Callback)
}

protocol RtcEngineAudioRouteInterface {
    func setDefaultAudioRoutetoSpeakerphone(_ params: NSDictionary, _ callback: Callback)

    func setEnableSpeakerphone(_ params: NSDictionary, _ callback: Callback)

    func isSpeakerphoneEnabled(_ callback: Callback)
}

protocol RtcEngineEarMonitoringInterface {
    func enableInEarMonitoring(_ params: NSDictionary, _ callback: Callback)

    func setInEarMonitoringVolume(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineDualStreamInterface {
    func enableDualStreamMode(_ params: NSDictionary, _ callback: Callback)
    
    func setDualStreamMode(_ params: NSDictionary, _ callback: Callback)
    
    func setDualStreamModeWithConfig(_ params: NSDictionary, _ callback: Callback)
    
    func setDualStreamModeWithConfigEx(_ params: NSDictionary, _ callback: Callback)

    func setRemoteVideoStreamType(_ params: NSDictionary, _ callback: Callback)
    
    func setRemoteVideoStreamTypeEx(_ params: NSDictionary, _ callback: Callback)

    func setRemoteDefaultVideoStreamType(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineFallbackInterface {
    func setLocalPublishFallbackOption(_ params: NSDictionary, _ callback: Callback)

    func setRemoteSubscribeFallbackOption(_ params: NSDictionary, _ callback: Callback)

    func setRemoteUserPriority(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineTestInterface {
    func startEchoTest(_ params: NSDictionary, _ callback: Callback)

    func stopEchoTest(_ callback: Callback)

    func enableLastmileTest(_ callback: Callback)

    func disableLastmileTest(_ callback: Callback)

    func startLastmileProbeTest(_ params: NSDictionary, _ callback: Callback)

    func stopLastmileProbeTest(_ callback: Callback)
}

protocol RtcEngineMediaMetadataInterface {
    func registerMediaMetadataObserver(_ callback: Callback)

    func unregisterMediaMetadataObserver(_ callback: Callback)

    func setMaxMetadataSize(_ params: NSDictionary, _ callback: Callback)

    func sendMetadata(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineWatermarkInterface {
    func addVideoWatermark(_ params: NSDictionary, _ callback: Callback)

    func clearVideoWatermarks(_ callback: Callback)
}

protocol RtcEngineEncryptionInterface {
    @available(*, deprecated)
    func setEncryptionSecret(_ params: NSDictionary, _ callback: Callback)

    @available(*, deprecated)
    func setEncryptionMode(_ params: NSDictionary, _ callback: Callback)

    func enableEncryption(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineAudioRecorderInterface {
    func startAudioRecording(_ params: NSDictionary, _ callback: Callback)

    func stopAudioRecording(_ callback: Callback)
}

protocol RtcEngineInjectStreamInterface {
    func addInjectStreamUrl(_ params: NSDictionary, _ callback: Callback)

    func removeInjectStreamUrl(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineCameraInterface {
    func switchCamera(_ callback: Callback)

    func isCameraZoomSupported(_ callback: Callback)

    func isCameraTorchSupported(_ callback: Callback)

    func isCameraFocusSupported(_ callback: Callback)

    func isCameraExposurePositionSupported(_ callback: Callback)

    func isCameraAutoFocusFaceModeSupported(_ callback: Callback)

    func setCameraZoomFactor(_ params: NSDictionary, _ callback: Callback)

    func getCameraMaxZoomFactor(_ callback: Callback)

    func setCameraFocusPositionInPreview(_ params: NSDictionary, _ callback: Callback)

    func setCameraExposurePosition(_ params: NSDictionary, _ callback: Callback)

    func enableFaceDetection(_ params: NSDictionary, _ callback: Callback)

    func setCameraTorchOn(_ params: NSDictionary, _ callback: Callback)

    func setCameraAutoFocusFaceModeEnabled(_ params: NSDictionary, _ callback: Callback)

    func setCameraCapturerConfiguration(_ params: NSDictionary, _ callback: Callback)
}

protocol RtcEngineStreamMessageInterface {
    func createDataStream(_ params: NSDictionary, _ callback: Callback)

    func sendStreamMessage(_ params: NSDictionary, _ callback: Callback)
}

@objc
class RtcEngineManager: NSObject, RtcEngineInterface {
    private var emitter: (_ methodName: String, _ data: [String: Any?]?) -> Void
    private(set) var engine: AgoraRtcEngineKit?
    private var delegate: RtcEngineEventHandler?
    private var mediaObserver: MediaObserver?
    private var legacyEncryptionKey: String?
    private var legacyEncryptionMode: AgoraEncryptionMode?

    init(_ emitter: @escaping (_ methodName: String, _ data: [String: Any?]?) -> Void) {
        self.emitter = emitter
    }

    func Release() {
        PersonPresenceFrameCoordinator.shared.bindEngine(nil)
        AgoraRtcEngineKit.destroy()
        engine = nil
        delegate = nil
        mediaObserver = nil
        legacyEncryptionKey = nil
        legacyEncryptionMode = nil
    }

    private func applyLegacyEncryption(_ callback: Callback) {
        callback.resolve(engine) { engine in
            guard let secret = self.legacyEncryptionKey, !secret.isEmpty else {
                let config = AgoraEncryptionConfig()
                return engine.enableEncryption(false, encryptionConfig: config)
            }
            let config = AgoraEncryptionConfig()
            config.encryptionKey = secret
            // Match legacy setEncryptionMode default (AES-128-XTS) when mode was not set.
            config.encryptionMode = self.legacyEncryptionMode ?? .AES128XTS
            return engine.enableEncryption(true, encryptionConfig: config)
        }
    }

    @objc func create(_ params: NSDictionary, _ callback: Callback) {
//        NSLog("rtcEngine create:%@", params)
        delegate = RtcEngineEventHandler { [weak self] in
            self?.emitter($0, $1)
        }
        let config = mapToRtcEngineConfig(params["config"] as! Dictionary)
        config.eventDelegate = delegate;
        engine = AgoraRtcEngineKit.sharedEngine(with: config, delegate: delegate)
        PersonPresenceFrameCoordinator.shared.bindEngine(engine)
        callback.code(1)
    }

    @objc func destroy(_ callback: Callback) {
        callback.resolve(engine) { [weak self] _ in
            self?.Release()
        }
    }

    @objc func setChannelProfile(_ params: NSDictionary, _ callback: Callback) {
//        NSLog("rtcEngine setChannelProfile:%@", params)
        callback.code(engine?.setChannelProfile(AgoraChannelProfile(rawValue: (params["profile"] as! NSNumber).intValue)!))
    }

    @objc func setClientRole(_ params: NSDictionary, _ callback: Callback) {
//        NSLog("rtcEngine setClientRole:%@", params)
        let role = AgoraClientRole(rawValue: (params["role"] as! NSNumber).intValue)!
        if let options = params["options"] as? [String: Any] {
            callback.code(engine?.setClientRole(role, options: mapToClientRoleOptions(options)))
            return
        }
        callback.code(engine?.setClientRole(role))
    }

    @objc func joinChannel(_ params: NSDictionary, _ callback: Callback) {
//        NSLog("rtcEngine joinChannel:%@", params)
        let token = params["token"] as? String
        let channelName = params["channelName"] as! String
        let optionalInfo = params["optionalInfo"] as? String
        let optionalUid = params["optionalUid"] as! NSNumber
//        if let options = params["options"] as? [String: Any] {
//            callback.code(engine?.joinChannel(byToken: token, channelId: channelName, info: optionalInfo, uid: optionalUid.uintValue, options: mapToChannelMediaOptions(options)))
//            return
//        }
        callback.code(engine?.joinChannel(byToken: token, channelId: channelName, info: optionalInfo, uid: optionalUid.uintValue, joinSuccess: nil))
    }

    @objc func switchChannel(_ params: NSDictionary, _ callback: Callback) {
//        NSLog("switchChannel joinChannel:%@", params)
//        let token = params["token"] as? String
//        let channelName = params["channelName"] as! String
//        if let options = params["options"] as? [String: Any] {
//            callback.code(engine?.switchChannel(byToken: token, channelId: channelName, options: mapToChannelMediaOptions(options)))
//            return
//        }
//        callback.code(engine?.switchChannel(byToken: token, channelId: channelName))
    }

    @objc func leaveChannel(_ callback: Callback) {
//        NSLog("switchChannel leaveChannel")
        callback.code(engine?.leaveChannel())
    }

    @objc func renewToken(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.renewToken(params["token"] as! String))
    }

    @objc func enableWebSdkInteroperability(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enableWebSdkInteroperability(params["enabled"] as! Bool))
    }

    @objc func getConnectionState(_ callback: Callback) {
        callback.resolve(engine) {
            $0.getConnectionState().rawValue
        }
    }

    @objc func sendCustomReportMessage(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.sendCustomReportMessage(params["id"] as! String, category: params["category"] as! String, event: params["event"] as! String, label: params["label"] as! String, value: (params["value"] as! NSNumber).intValue))
    }

    @objc func getCallId(_ callback: Callback) {
        callback.resolve(engine) {
            $0.getCallId()
        }
    }

    @objc func rate(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.rate(params["callId"] as! String, rating: (params["rating"] as! NSNumber).intValue, description: params["description"] as? String))
    }

    @objc func complain(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.complain(params["callId"] as! String, description: params["description"] as? String))
    }

    @objc func setLogFile(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setLogFile(params["filePath"] as! String))
    }

    @objc func setLogFilter(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setLogFilter((params["filter"] as! NSNumber).uintValue))
    }

    @objc func setLogFileSize(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setLogFileSize((params["fileSizeInKBytes"] as! NSNumber).uintValue))
    }

    @objc func getNativeHandle(_ callback: Callback) {
        callback.resolve(engine) {
            Int(bitPattern: $0.getNativeHandle())
        }
    }

    @objc func setParameters(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setParameters(params["parameters"] as! String))
    }

    @objc func registerLocalUserAccount(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.registerLocalUserAccount(params["userAccount"] as! String, appId: params["appId"] as! String))
    }

    @objc func joinChannelWithUserAccount(_ params: NSDictionary, _ callback: Callback) {
//        let userAccount = params["userAccount"] as! String
//        let token = params["token"] as? String
//        let channelName = params["channelName"] as! String
//        if let options = params["options"] as? [String: Any] {
//            callback.code(engine?.joinChannel(byUserAccount: userAccount, token: token, channelId: channelName, options: mapToChannelMediaOptions(options)))
//            return
//        }
//        callback.code(engine?.joinChannel(byUserAccount: userAccount, token: token, channelId: channelName))
    }

    @objc func getUserInfoByUserAccount(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.getUserInfo(byUserAccount: params["userAccount"] as! String, withError: nil)?.toMap()
        }
    }

    @objc func getUserInfoByUid(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.getUserInfo(byUid: (params["uid"] as! NSNumber).uintValue, withError: nil)?.toMap()
        }
    }

    @objc func enableAudio(_ callback: Callback) {
        callback.code(engine?.enableAudio())
    }

    @objc func disableAudio(_ callback: Callback) {
        callback.code(engine?.disableAudio())
    }

    @objc func setAudioProfile(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setAudioProfile(AgoraAudioProfile(rawValue: (params["profile"] as! NSNumber).intValue)!, scenario: AgoraAudioScenario(rawValue: (params["scenario"] as! NSNumber).intValue)!))
    }

    @objc func adjustRecordingSignalVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.adjustRecordingSignalVolume((params["volume"] as! NSNumber).intValue))
    }

    @objc func adjustUserPlaybackSignalVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.adjustUserPlaybackSignalVolume((params["uid"] as! NSNumber).uintValue, volume: (params["volume"] as! NSNumber).int32Value))
    }

    @objc func adjustPlaybackSignalVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.adjustPlaybackSignalVolume((params["volume"] as! NSNumber).intValue))
    }

    @objc func enableLocalAudio(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enableLocalAudio(params["enabled"] as! Bool))
    }

    @objc func muteLocalAudioStream(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.muteLocalAudioStream(params["muted"] as! Bool))
    }

    @objc func muteRemoteAudioStream(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.muteRemoteAudioStream((params["uid"] as! NSNumber).uintValue, mute: params["muted"] as! Bool))
    }

    @objc func muteAllRemoteAudioStreams(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.muteAllRemoteAudioStreams(params["muted"] as! Bool))
    }

    @objc func setDefaultMuteAllRemoteAudioStreams(_ params: NSDictionary, _ callback: Callback) {
        // SDK 4.5+ removed setDefaultMuteAllRemoteAudioStreams; muteAllRemoteAudioStreams before join has the same effect.
        callback.code(engine?.muteAllRemoteAudioStreams(params["muted"] as! Bool))
    }

    @objc func enableAudioVolumeIndication(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.enableAudioVolumeIndication((params["interval"] as! NSNumber).intValue, smooth: (params["smooth"] as! NSNumber).intValue, report_vad: params["report_vad"] as! Bool))
    }

    @objc func startRhythmPlayer(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.startRhythmPlayer(params["sound1"] as! String, sound2: params["sound2"] as! String, config: mapToRhythmPlayerConfig(params["config"] as! Dictionary)))
    }

    @objc func stopRhythmPlayer(_ callback: Callback) {
        callback.code(engine?.stopRhythmPlayer())
    }

    @objc func configRhythmPlayer(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.configRhythmPlayer(mapToRhythmPlayerConfig(params as! Dictionary)))
    }

    @objc func enableVideo(_ callback: Callback) {
        callback.code(engine?.enableVideo())
    }

    @objc func disableVideo(_ callback: Callback) {
        callback.code(engine?.disableVideo())
    }

    @objc func setVideoEncoderConfiguration(_ params: NSDictionary, _ callback: Callback) {
        let configMap = params["config"] as! [String: Any]
        if isInvalidVideoEncoderCodecType(in: configMap) {
            callback.failure("2", AgoraRtcEngineKit.getErrorDescription(2))
            return
        }
        callback.code(engine?.setVideoEncoderConfiguration(mapToVideoEncoderConfiguration(configMap)))
    }

    @objc func startPreview(_ callback: Callback) {
        callback.code(engine?.startPreview())
    }

    @objc func stopPreview(_ callback: Callback) {
        callback.code(engine?.stopPreview())
    }

    @objc func enableLocalVideo(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enableLocalVideo(params["enabled"] as! Bool))
    }

    @objc func muteLocalVideoStream(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.muteLocalVideoStream(params["muted"] as! Bool))
    }

    @objc func muteRemoteVideoStream(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.muteRemoteVideoStream((params["uid"] as! NSNumber).uintValue, mute: params["muted"] as! Bool))
    }

    @objc func muteAllRemoteVideoStreams(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.muteAllRemoteVideoStreams(params["muted"] as! Bool))
    }

    @objc func setDefaultMuteAllRemoteVideoStreams(_ params: NSDictionary, _ callback: Callback) {
        // SDK 4.5+ removed setDefaultMuteAllRemoteVideoStreams; muteAllRemoteVideoStreams before join has the same effect.
        callback.code(engine?.muteAllRemoteVideoStreams(params["muted"] as! Bool))
    }

    @objc func setBeautyEffectOptions(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setBeautyEffectOptions(params["enabled"] as! Bool, options: mapToBeautyOptions(params["options"] as! Dictionary)))
    }

    @objc func startAudioMixing(_ params: NSDictionary, _ callback: Callback) {
        let loopback = params["loopback"] as! Bool
        let filePath = params["filePath"] as! String
        let cycle = (params["cycle"] as! NSNumber).intValue
        if let startPos = params["startPos"] as? NSNumber {
            callback.code(engine?.startAudioMixing(filePath, loopback:loopback, cycle: cycle, startPos: startPos.intValue))
            return
        }
        callback.code(engine?.startAudioMixing(filePath, loopback: loopback, cycle: cycle))
    }

    @objc func stopAudioMixing(_ callback: Callback) {
        callback.code(engine?.stopAudioMixing())
    }

    @objc func pauseAudioMixing(_ callback: Callback) {
        callback.code(engine?.pauseAudioMixing())
    }

    @objc func resumeAudioMixing(_ callback: Callback) {
        callback.code(engine?.resumeAudioMixing())
    }

    @objc func adjustAudioMixingVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.adjustAudioMixingVolume((params["volume"] as! NSNumber).intValue))
    }

    @objc func adjustAudioMixingPlayoutVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.adjustAudioMixingPlayoutVolume((params["volume"] as! NSNumber).intValue))
    }

    @objc func adjustAudioMixingPublishVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.adjustAudioMixingPublishVolume((params["volume"] as! NSNumber).intValue))
    }

    @objc func getAudioMixingPlayoutVolume(_ callback: Callback) {
        callback.code(engine?.getAudioMixingPlayoutVolume()) {
            $0
        }
    }

    @objc func getAudioMixingPublishVolume(_ callback: Callback) {
        callback.code(engine?.getAudioMixingPublishVolume()) {
            $0
        }
    }

    @objc func getAudioMixingDuration(_ params: NSDictionary, _ callback: Callback) {
//        if let filePath = (params["filePath"] as? String) {
//            callback.code(engine?.getAudioMixingDuration(filePath)) {
//                $0
//            }
//            return
//        }
//        callback.code(engine?.getAudioMixingDuration()) {
//            $0
//        }
    }

    @objc func getAudioMixingCurrentPosition(_ callback: Callback) {
        callback.code(engine?.getAudioMixingCurrentPosition()) {
            $0
        }
    }

    @objc func setAudioMixingPosition(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setAudioMixingPosition((params["pos"] as! NSNumber).intValue))
    }

    @objc func setAudioMixingPitch(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setAudioMixingPitch((params["pitch"] as! NSNumber).intValue))
    }

    @objc func getEffectsVolume(_ callback: Callback) {
        callback.resolve(engine) {
            $0.getEffectsVolume()
        }
    }

    @objc func setEffectsVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setEffectsVolume((params["volume"] as! NSNumber).intValue))
    }

    @objc func setVolumeOfEffect(_ params: NSDictionary, _ callback: Callback) {
        let soundId = params["soundId"] as! NSNumber;
        let volume = params["volume"] as! NSNumber;
        callback.code(engine?.setVolumeOfEffect(soundId.int32Value, withVolume: volume.int32Value))
    }

    @objc func playEffect(_ params: NSDictionary, _ callback: Callback) {
        if let startPos = (params["startPos"] as? NSNumber) {
            callback.code(engine?.playEffect((params["soundId"] as! NSNumber).int32Value, filePath: params["filePath"] as! String, loopCount: (params["loopCount"] as! NSNumber).intValue, pitch: (params["pitch"] as! NSNumber).doubleValue, pan: (params["pan"] as! NSNumber).doubleValue, gain: (params["gain"] as! NSNumber).intValue, publish: params["publish"] as! Bool, startPos: startPos.int32Value))
            return
        }
        callback.code(engine?.playEffect((params["soundId"] as! NSNumber).int32Value, filePath: params["filePath"] as! String, loopCount: (params["loopCount"] as! NSNumber).intValue, pitch: (params["pitch"] as! NSNumber).doubleValue, pan: (params["pan"] as! NSNumber).doubleValue, gain: (params["gain"] as! NSNumber).intValue, publish: params["publish"] as! Bool))
    }

    @objc func setEffectPosition(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setEffectPosition((params["soundId"] as! NSNumber).int32Value, pos: (params["pos"] as! NSNumber).intValue))
    }

    @objc func getEffectDuration(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.getEffectDuration(params["filePath"] as! String)) {
            $0
        }
    }

    @objc func getEffectCurrentPosition(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.getEffectCurrentPosition((params["soundId"] as! NSNumber).int32Value)) {
            $0
        }
    }

    @objc func stopEffect(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.stopEffect((params["soundId"] as! NSNumber).int32Value))
    }

    @objc func stopAllEffects(_ callback: Callback) {
        callback.code(engine?.stopAllEffects())
    }

    @objc func preloadEffect(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.preloadEffect((params["soundId"] as! NSNumber).int32Value, filePath: params["filePath"] as! String))
    }

    @objc func unloadEffect(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.unloadEffect((params["soundId"] as! NSNumber).int32Value))
    }

    @objc func pauseEffect(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.pauseEffect((params["soundId"] as! NSNumber).int32Value))
    }

    @objc func pauseAllEffects(_ callback: Callback) {
        callback.code(engine?.pauseAllEffects())
    }

    @objc func resumeEffect(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.resumeEffect((params["soundId"] as! NSNumber).int32Value))
    }

    @objc func resumeAllEffects(_ callback: Callback) {
        callback.code(engine?.resumeAllEffects())
    }

    @objc func setAudioSessionOperationRestriction(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.setAudioSessionOperationRestriction(AgoraAudioSessionOperationRestriction(rawValue: (params["restriction"] as! NSNumber).uintValue))
        }
    }

    @objc func setLocalVoiceChanger(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.setLocalVoiceChanger(AgoraAudioVoiceChanger(rawValue: (params["voiceChanger"] as! NSNumber).intValue)!))
    }

    @objc func setLocalVoiceReverbPreset(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.setLocalVoiceReverbPreset(AgoraAudioReverbPreset(rawValue: (params["preset"] as! NSNumber).intValue)!))
    }

    @objc func setLocalVoicePitch(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setLocalVoicePitch((params["pitch"] as! NSNumber).doubleValue))
    }

    @objc func setLocalVoiceEqualization(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setLocalVoiceEqualizationOf(AgoraAudioEqualizationBandFrequency(rawValue: (params["bandFrequency"] as! NSNumber).intValue)!, withGain: (params["bandGain"] as! NSNumber).intValue))
    }

    @objc func setLocalVoiceReverb(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setLocalVoiceReverbOf(AgoraAudioReverbType(rawValue: (params["reverbKey"] as! NSNumber).intValue)!, withValue: (params["value"] as! NSNumber).intValue))
    }

    @objc func setAudioEffectPreset(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setAudioEffectPreset(AgoraAudioEffectPreset(rawValue: (params["preset"] as! NSNumber).intValue)!))
    }

    @objc func setVoiceBeautifierPreset(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setVoiceBeautifierPreset(AgoraVoiceBeautifierPreset(rawValue: (params["preset"] as! NSNumber).intValue)!))
    }

    @objc func setVoiceConversionPreset(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setVoiceConversionPreset(AgoraVoiceConversionPreset(rawValue: (params["preset"] as! NSNumber).intValue)!))
    }

    @objc func setAudioEffectParameters(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setAudioEffectParameters(AgoraAudioEffectPreset(rawValue: (params["preset"] as! NSNumber).intValue)!, param1: (params["param1"] as! NSNumber).int32Value, param2: (params["param2"] as! NSNumber).int32Value))
    }

    @objc func enableSoundPositionIndication(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enableSoundPositionIndication(params["enabled"] as! Bool))
    }

    @objc func setRemoteVoicePosition(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setRemoteVoicePosition((params["uid"] as! NSNumber).uintValue, pan: (params["pan"] as! NSNumber).doubleValue, gain: (params["gain"] as! NSNumber).doubleValue))
    }

    @objc func setLiveTranscoding(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.setLiveTranscoding(mapToLiveTranscoding(params["transcoding"] as! Dictionary)))
    }

    @objc func addPublishStreamUrl(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.addPublishStreamUrl(params["url"] as! String, transcodingEnabled: params["transcodingEnabled"] as! Bool))
    }

    @objc func removePublishStreamUrl(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.removePublishStreamUrl(params["url"] as! String))
    }

    @objc func startChannelMediaRelay(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.startOrUpdateChannelMediaRelay(mapToChannelMediaRelayConfiguration(params["channelMediaRelayConfiguration"] as! Dictionary)))
    }

    @objc func updateChannelMediaRelay(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.startOrUpdateChannelMediaRelay(mapToChannelMediaRelayConfiguration(params["channelMediaRelayConfiguration"] as! Dictionary)))
    }

    @objc func stopChannelMediaRelay(_ callback: Callback) {
        callback.code(engine?.stopChannelMediaRelay())
    }

    @objc func setDefaultAudioRoutetoSpeakerphone(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setDefaultAudioRouteToSpeakerphone(params["defaultToSpeaker"] as! Bool))
    }

    @objc func setEnableSpeakerphone(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setEnableSpeakerphone(params["enabled"] as! Bool))
    }

    @objc func isSpeakerphoneEnabled(_ callback: Callback) {
        callback.resolve(engine) {
            $0.isSpeakerphoneEnabled()
        }
    }

    @objc func enableInEarMonitoring(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enable(inEarMonitoring: params["enabled"] as! Bool))
    }

    @objc func setInEarMonitoringVolume(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setInEarMonitoringVolume((params["volume"] as! NSNumber).intValue))
    }

    @objc func enableDualStreamMode(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enableDualStreamMode(params["enabled"] as! Bool))
    }

    @objc func setDualStreamMode(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setDualStreamMode(AgoraSimulcastStreamMode(rawValue: (params["mode"] as! NSNumber).intValue)!))
    }

    @objc func setDualStreamModeWithConfig(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setDualStreamMode(AgoraSimulcastStreamMode(rawValue: (params["mode"] as! NSNumber).intValue)!, streamConfig:mapToDualStreamConfig(params["config"] as! Dictionary)))
    }
    
    @objc func setDualStreamModeWithConfigEx(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setDualStreamModeEx(AgoraSimulcastStreamMode(rawValue: (params["mode"] as! NSNumber).intValue)!, streamConfig: mapToDualStreamConfig(params["config"] as! Dictionary), connection: mapToAgoraRtcConnection(params["connection"] as! Dictionary)))
    }
    

    @objc func setRemoteVideoStreamType(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setRemoteVideoStream((params["uid"] as! NSNumber).uintValue, type: AgoraVideoStreamType(rawValue: (params["streamType"] as! NSNumber).intValue)!))
    }
    
    @objc func setRemoteVideoStreamTypeEx(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setRemoteVideoStreamEx((params["uid"] as! NSNumber).uintValue, type: AgoraVideoStreamType(rawValue: (params["streamType"] as! NSNumber).intValue)!, connection: mapToAgoraRtcConnection(params["connection"] as! Dictionary)))
    }

    @objc func setRemoteDefaultVideoStreamType(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setRemoteDefaultVideoStreamType(AgoraVideoStreamType(rawValue: (params["streamType"] as! NSNumber).intValue)!))
    }

    @objc func setLocalPublishFallbackOption(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setLocalPublishFallbackOption(AgoraStreamFallbackOptions(rawValue: (params["option"] as! NSNumber).intValue)!))
    }

    @objc func setRemoteSubscribeFallbackOption(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setRemoteSubscribeFallbackOption(AgoraStreamFallbackOptions(rawValue: (params["option"] as! NSNumber).intValue)!))
    }

    @objc func setRemoteUserPriority(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.setRemoteUserPriority((params["uid"] as! NSNumber).uintValue, type: AgoraUserPriority(rawValue: (params["userPriority"] as! NSNumber).intValue)!))
    }

    @objc func startEchoTest(_ params: NSDictionary, _ callback: Callback) {
        let config = AgoraEchoTestConfiguration()
        config.intervalInSeconds = (params["intervalInSeconds"] as? NSNumber)?.intValue ?? 10
        config.channelId = (params["channelId"] as? String) ?? "agora_echo_test"
        if let token = params["token"] as? String {
            config.token = token
        }
        if let enableAudio = params["enableAudio"] as? Bool {
            config.enableAudio = enableAudio
        }
        if let enableVideo = params["enableVideo"] as? Bool {
            config.enableVideo = enableVideo
        }
        callback.code(engine?.startEchoTest(withConfig: config))
    }

    @objc func stopEchoTest(_ callback: Callback) {
        callback.code(engine?.stopEchoTest())
    }

    @objc func enableLastmileTest(_ callback: Callback) {
//        callback.code(engine?.enableLastmileTest())
    }

    @objc func disableLastmileTest(_ callback: Callback) {
//        callback.code(engine?.disableLastmileTest())
    }

    @objc func startLastmileProbeTest(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.startLastmileProbeTest(mapToLastmileProbeConfig(params["config"] as! Dictionary)))
    }

    @objc func stopLastmileProbeTest(_ callback: Callback) {
        callback.code(engine?.stopLastmileProbeTest())
    }

    @objc func registerMediaMetadataObserver(_ callback: Callback) {
        let mediaObserver = MediaObserver { [weak self] in
            self?.emitter(RtcEngineEvents.MetadataReceived, $0)
        }
        callback.resolve(engine) {
            if $0.setMediaMetadataDelegate(mediaObserver, with: .video) {
                self.mediaObserver = mediaObserver
            }
            return nil
        }
    }

    @objc func unregisterMediaMetadataObserver(_ callback: Callback) {
        callback.resolve(engine) {
            if $0.setMediaMetadataDelegate(nil, with: .video) {
                self.mediaObserver = nil
            }
            return nil
        }
    }

    @objc func setMaxMetadataSize(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(mediaObserver) {
            $0.setMaxMetadataSize((params["size"] as! NSNumber).intValue)
        }
    }

    @objc func sendMetadata(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(mediaObserver) {
            $0.addMetadata(params["metadata"] as! String)
        }
    }

    @objc func addVideoWatermark(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.addVideoWatermark(URL(string: params["watermarkUrl"] as! String)!, options: mapToWatermarkOptions(params["options"] as! Dictionary)))
    }

    @objc func clearVideoWatermarks(_ callback: Callback) {
        callback.code(engine?.clearVideoWatermarks())
    }

    @objc func setEncryptionSecret(_ params: NSDictionary, _ callback: Callback) {
        legacyEncryptionKey = params["secret"] as? String
        applyLegacyEncryption(callback)
    }

    @objc func setEncryptionMode(_ params: NSDictionary, _ callback: Callback) {
        let modeValue = (params["encryptionMode"] as! NSNumber).intValue
        if let mode = AgoraEncryptionMode(rawValue: modeValue) {
            legacyEncryptionMode = mode
        } else {
            legacyEncryptionMode = nil
        }
        if legacyEncryptionKey != nil {
            applyLegacyEncryption(callback)
        } else {
            callback.code(0)
        }
    }

    @objc func enableEncryption(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enableEncryption(params["enabled"] as! Bool, encryptionConfig: mapToEncryptionConfig(params["config"] as! Dictionary)))
    }

    @objc func startAudioRecording(_ params: NSDictionary, _ callback: Callback) {
//        if let config = params["config"] as? [String: Any] {
//            callback.code(engine?.startAudioRecording(withConfig: mapToAudioRecordingConfiguration(config)))
//            return
//        }
//        callback.code(engine?.startAudioRecording(params["filePath"] as! String, sampleRate: (params["sampleRate"] as! NSNumber).intValue, quality: AgoraAudioRecordingQuality(rawValue: (params["quality"] as! NSNumber).int32Value)!))
    }

    @objc func stopAudioRecording(_ callback: Callback) {
        callback.code(engine?.stopAudioRecording())
    }

    @objc func addInjectStreamUrl(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.addInjectStreamUrl(params["url"] as! String, config: mapToLiveInjectStreamConfig(params["config"] as! Dictionary)))
    }

    @objc func removeInjectStreamUrl(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.removeInjectStreamUrl(params["url"] as! String))
    }

    @objc func switchCamera(_ callback: Callback) {
        callback.code(engine?.switchCamera())
    }

    @objc func isCameraZoomSupported(_ callback: Callback) {
        callback.resolve(engine) {
            $0.isCameraZoomSupported()
        }
    }

    @objc func isCameraTorchSupported(_ callback: Callback) {
        callback.resolve(engine) {
            $0.isCameraTorchSupported()
        }
    }

    @objc func isCameraFocusSupported(_ callback: Callback) {
        callback.code(-Int32(AgoraErrorCode.notSupported.rawValue))
    }

    @objc func isCameraExposurePositionSupported(_ callback: Callback) {
        callback.resolve(engine) {
            $0.isCameraExposurePositionSupported()
        }
    }

    @objc func isCameraAutoFocusFaceModeSupported(_ callback: Callback) {
        callback.resolve(engine) {
            $0.isCameraAutoFocusFaceModeSupported()
        }
    }

    @objc func setCameraZoomFactor(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.setCameraZoomFactor(CGFloat(truncating: params["factor"] as! NSNumber))
            return nil
        }
    }

    @objc func getCameraMaxZoomFactor(_ callback: Callback) {
        callback.code(-Int32(AgoraErrorCode.notSupported.rawValue))
    }

    @objc func setCameraFocusPositionInPreview(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.setCameraFocusPositionInPreview(CGPoint(x: (params["positionX"] as! NSNumber).doubleValue, y: (params["positionY"] as! NSNumber).doubleValue))
            return nil
        }
    }

    @objc func setCameraExposurePosition(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.setCameraExposurePosition(CGPoint(x: (params["positionXinView"] as! NSNumber).doubleValue, y: (params["positionYinView"] as! NSNumber).doubleValue))
            return nil
        }
    }

    @objc func enableFaceDetection(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.enableFaceDetection(params["enable"] as! Bool))
    }

    @objc func setCameraTorchOn(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.setCameraTorchOn(params["isOn"] as! Bool)
            return nil
        }
    }

    @objc func setCameraAutoFocusFaceModeEnabled(_ params: NSDictionary, _ callback: Callback) {
        callback.resolve(engine) {
            $0.setCameraAutoFocusFaceModeEnabled(params["enabled"] as! Bool)
        }
    }

    @objc func setCameraCapturerConfiguration(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setCameraCapturerConfiguration(mapToCameraCapturerConfiguration(params["config"] as! Dictionary)))
    }

    @objc func createDataStream(_ params: NSDictionary, _ callback: Callback) {
        var streamId = 0
        if let config = params["config"] as? [String: Any] {
            callback.code(engine?.createDataStream(&streamId, config: mapToDataStreamConfig(config))) { _ in streamId }
            return
        }
        callback.code(engine?.createDataStream(&streamId, reliable: params["reliable"] as! Bool, ordered: params["ordered"] as! Bool)) { _ in streamId }
    }

    @objc func sendStreamMessage(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.sendStreamMessage((params["streamId"] as! NSNumber).intValue, data: (params["message"] as! String).data(using: .utf8)!))
    }

    @objc func setVoiceBeautifierParameters(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setVoiceBeautifierParameters(AgoraVoiceBeautifierPreset(rawValue: (params["preset"] as! NSNumber).intValue)!, param1: (params["param1"] as! NSNumber).int32Value, param2: (params["param2"] as! NSNumber).int32Value))
    }

    @objc func getSdkVersion(_ callback: Callback) {
        callback.success(AgoraRtcEngineKit.getSdkVersion())
    }

    @objc func queryDeviceScore(_ callback: Callback) {
        // Match Android: on success the callback returns the score number directly.
        callback.code(engine?.queryDeviceScore()) { score in
            Int(score ?? 0)
        }
    }

    @objc func getErrorDescription(_ params: NSDictionary, _ callback: Callback) {
        callback.success(AgoraRtcEngineKit.getErrorDescription((params["error"] as! NSNumber).intValue))
    }

    @objc func enableDeepLearningDenoise(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.enableDeepLearningDenoise(params["enabled"] as! Bool))
    }

    @objc func setCloudProxy(_ params: NSDictionary, _ callback: Callback) {
        callback.code(engine?.setCloudProxy(AgoraCloudProxyType(rawValue: (params["proxyType"] as! NSNumber).uintValue)!))
    }

    @objc func uploadLogFile(_ callback: Callback) {
        callback.resolve(engine) {
            $0.uploadLogFile()
        }
    }
    
    @objc func takeSnapshot(_ params: NSDictionary, _ callback: Callback) {
        let fileFolder = params["filePath"] as? String
        let uid = (params["uid"] as! NSNumber).intValue
        let fileName = params["fileName"] as? String
        if (fileFolder == nil) || (fileName == nil){
            return
        }
        let manager = FileManager.default
        let exist = manager.fileExists(atPath: fileFolder!)
        if !exist {
            try! manager.createDirectory(atPath: fileFolder!, withIntermediateDirectories: true, attributes: nil)
        }
        
        let filePath = fileFolder! + "/" + fileName!
        let ret = Int32((engine?.takeSnapshot((params["uid"] as! NSNumber).intValue, filePath: filePath))!)
        print("takeSnapshot ret = \(ret) path:\(filePath) fileFolder:\(fileFolder!) fileName:\(fileName!) uid:\(uid)")
        callback.code(ret)
    }

    @objc func enableRemoteSuperResolution(_ params: NSDictionary, _ callback: Callback) {
//        callback.code(engine?.enableRemoteSuperResolution((params["uid"] as! NSNumber).uintValue, enabled: params["enabled"] as! Bool))
    }
    
    @objc func enableExtension(_ params: NSDictionary, _ callback: Callback) {
        let ret = engine?.enableExtension(withVendor: params["provider"] as! String, extension: params["extension"] as! String, enabled: (params["enable"] as! NSNumber).boolValue)
        callback.code(ret)
    }
    
    @objc func setExtensionProperty(_ params: NSDictionary, _ callback: Callback) {
        let ret = engine?.setExtensionPropertyWithVendor(params["provider"] as! String, extension: params["extension"] as! String, key: params["key"] as! String, value: params["property"] as! String)
        callback.code(ret);
    }

    /// Bridge capability snapshot. Same callback shape as the Android plugin.
    @objc static func capabilityMap() -> NSDictionary {
        return [
            "platform": "ios",
            "bridgeVersion": "ex-2",
            "sdkVersion": AgoraRtcEngineKit.getSdkVersion(),
            "moduleName": "Agora-RTC-EngineModule",
            "requiresInitManager": false,
            "methods": [
                "joinChannelExByToken",
                "updateChannelExWithMediaOptions",
                "updateChannelWithMediaOptions",
                "renewTokenEx",
                "leaveChannelEx",
                "setupRemoteVideoEx",
                "queryDeviceScore"
            ],
            "mediaOptionsAliases": ["mediaOptions", "options"],
            "videoEncoderCodecType": true,
            "personDetectionFromFrame": true,
            "cancelPersonPresenceFromFrame": true
        ]
    }

    @objc func getCapabilities(_ callback: Callback) {
        callback.success(RtcEngineManager.capabilityMap())
    }

    @objc func joinChannelExByToken(_ params: NSDictionary, _ callback: Callback) {
        let token = params["token"] as? String
        let mediaOptionsMap = (params["mediaOptions"] ?? params["options"]) as? [String: Any] ?? [:]
        let mediaOptions = mapToChannelMediaOptions(mediaOptionsMap)

        if let userAccount = params["userAccount"] as? String {
            let channelId = params["channelId"] as! String
            callback.code(engine?.joinChannelEx(byToken: token, channelId: channelId, userAccount: userAccount, delegate: delegate, mediaOptions: mediaOptions, joinSuccess: nil))
            return
        }

        let connection = mapToAgoraRtcConnection(params["connection"] as! [String: Any])
        callback.code(engine?.joinChannelEx(byToken: token, connection: connection, delegate: delegate, mediaOptions: mediaOptions, joinSuccess: nil))
    }

    /// Ex token renewal. SDK 4.2.2 has no renewTokenEx; only the token field is sent.
    @objc func renewTokenEx(_ params: NSDictionary, _ callback: Callback) {
        let token = (params["token"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !token.isEmpty,
              let connectionMap = params["connection"] as? [String: Any],
              let channelId = connectionMap["channelId"] as? String,
              !channelId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              connectionMap["localUid"] is NSNumber else {
            callback.failure("2", AgoraRtcEngineKit.getErrorDescription(2))
            return
        }
        guard engine != nil else {
            callback.code(nil)
            return
        }
        let options = AgoraRtcChannelMediaOptions()
        options.token = token
        let connection = mapToAgoraRtcConnection(connectionMap)
        callback.code(engine?.updateChannelEx(with: options, connection: connection))
    }

    /// Main joinChannel connection only. One camera track can publish to a single connection on SDK 4.2.2.
    @objc func updateChannelWithMediaOptions(_ params: NSDictionary, _ callback: Callback) {
        let mediaOptionsMap = (params["mediaOptions"] ?? params["options"]) as? [String: Any] ?? [:]
        callback.code(engine?.updateChannel(with: mapToChannelMediaOptions(mediaOptionsMap)))
    }

    @objc func updateChannelExWithMediaOptions(_ params: NSDictionary, _ callback: Callback) {
        let mediaOptionsMap = (params["mediaOptions"] ?? params["options"]) as? [String: Any] ?? [:]
        let connection = mapToAgoraRtcConnection(params["connection"] as! [String: Any])
        callback.code(engine?.updateChannelEx(with: mapToChannelMediaOptions(mediaOptionsMap), connection: connection))
    }

    @objc func leaveChannelEx(_ params: NSDictionary, _ callback: Callback) {
        let connection = mapToAgoraRtcConnection(params["connection"] as! [String: Any])
        if let optionsMap = params["options"] as? [String: Any] {
            callback.code(engine?.leaveChannelEx(connection, options: mapToLeaveChannelOptions(optionsMap), leaveChannelBlock: nil))
            return
        }
        callback.code(engine?.leaveChannelEx(connection, leaveChannelBlock: nil))
    }

    @objc func setupRemoteVideoEx(_ params: NSDictionary, _ callback: Callback) {
        let canvasMap: [String: Any]
        if let canvas = params["canvas"] as? [String: Any] {
            canvasMap = canvas
        } else if let remote = params["remote"] as? [String: Any] {
            canvasMap = remote
        } else {
            canvasMap = params as! [String: Any]
        }
        let connection = mapToAgoraRtcConnection(params["connection"] as! [String: Any])
        callback.code(engine?.setupRemoteVideoEx(mapToVideoCanvas(canvasMap), connection: connection))
    }
}
