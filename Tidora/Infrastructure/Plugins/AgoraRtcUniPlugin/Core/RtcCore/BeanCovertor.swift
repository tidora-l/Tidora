//
//  BeanCovertor.swift
//  RCTAgora
//
//  Created by LXH on 2020/4/9.
//  Copyright © 2020 Syan. All rights reserved.
//

import AgoraRtcKit
import Foundation

func mapToPoint(_ map: [String: Any]) -> CGPoint {
    var point = CGPoint()
    if let x = map["x"] as? NSNumber {
        point.x = CGFloat(truncating: x)
    }
    if let y = map["y"] as? NSNumber {
        point.y = CGFloat(truncating: y)
    }
    return point
}

func mapToSize(_ map: [String: Any]) -> CGSize {
    var size = CGSize()
    if let width = map["width"] as? NSNumber {
        size.width = CGFloat(truncating: width)
    }
    if let height = map["height"] as? NSNumber {
        size.height = CGFloat(truncating: height)
    }
    return size
}

func mapToRect(_ map: [String: Any]) -> CGRect {
    return CGRect(
        origin: mapToPoint(map),
        size: mapToSize(map)
    )
}

/// Returns true when `codecType` is present but not a valid SDK video codec enum (integer).
func isInvalidVideoEncoderCodecType(in map: [String: Any]) -> Bool {
    guard map.keys.contains("codecType") else {
        return false
    }
    let value = map["codecType"]
    if value is NSNull {
        return true
    }
    guard let number = value as? NSNumber else {
        return true
    }
    let intValue = number.intValue
    if Double(intValue) != number.doubleValue {
        return true
    }
    guard let type = AgoraVideoCodecType(rawValue: intValue), type != .none else {
        return true
    }
    return false
}

func mapToVideoEncoderConfiguration(_ map: [String: Any]) -> AgoraVideoEncoderConfiguration {
    let config = AgoraVideoEncoderConfiguration()
    if let dimensions = map["dimensions"] as? [String: Any] {
        config.dimensions = mapToSize(dimensions)
    }
    if let frameRate = map["frameRate"] as? NSNumber {
        config.frameRate = frameRate.intValue
    }
//    if let minFrameRate = map["minFrameRate"] as? NSNumber {
//        config.minFrameRate = minFrameRate.intValue
//    }
    if let bitrate = map["bitrate"] as? NSNumber {
        config.bitrate = bitrate.intValue
    }
    if let minBitrate = map["minBitrate"] as? NSNumber {
        config.minBitrate = minBitrate.intValue
    }
    if let orientationMode = map["orientationMode"] as? NSNumber {
        if let orientationMode = AgoraVideoOutputOrientationMode(rawValue: orientationMode.intValue) {
            config.orientationMode = orientationMode
        }
    }
    if let degradationPreference = map["degradationPrefer"] as? NSNumber {
        if let degradationPreference = AgoraDegradationPreference(rawValue: degradationPreference.intValue) {
            config.degradationPreference = degradationPreference
        }
    }
    if let mirrorMode = map["mirrorMode"] as? NSNumber {
        if let mirrorMode = AgoraVideoMirrorMode(rawValue: mirrorMode.uintValue) {
            config.mirrorMode = mirrorMode
        }
    }
    if let codecType = map["codecType"] as? NSNumber,
       let type = AgoraVideoCodecType(rawValue: codecType.intValue),
       type != .none {
        config.codecType = type
    }
    return config
}

func mapToBeautyOptions(_ map: [String: Any]) -> AgoraBeautyOptions {
    let options = AgoraBeautyOptions()
    if let lighteningContrastLevel = map["lighteningContrastLevel"] as? NSNumber {
        if let lighteningContrastLevel = AgoraLighteningContrastLevel(rawValue: lighteningContrastLevel.uintValue) {
            options.lighteningContrastLevel = lighteningContrastLevel
        }
    }
    if let lighteningLevel = map["lighteningLevel"] as? NSNumber {
        options.lighteningLevel = lighteningLevel.floatValue
    }
    if let smoothnessLevel = map["smoothnessLevel"] as? NSNumber {
        options.smoothnessLevel = smoothnessLevel.floatValue
    }
    if let rednessLevel = map["rednessLevel"] as? NSNumber {
        options.rednessLevel = rednessLevel.floatValue
    }
    return options
}

func mapToAgoraImage(_ map: [String: Any]) -> AgoraImage {
    let image = AgoraImage()
    if let url = map["url"] as? String {
        if let url = URL(string: url) {
            image.url = url
        }
    }
    image.rect = mapToRect(map)
    return image
}

func mapToTranscodingUser(_ map: [String: Any]) -> AgoraLiveTranscodingUser {
    let user = AgoraLiveTranscodingUser()
    if let uid = map["uid"] as? NSNumber {
        user.uid = uid.uintValue
    }
    user.rect = mapToRect(map)
    if let zOrder = map["zOrder"] as? NSNumber {
        user.zOrder = zOrder.intValue
    }
    if let alpha = map["alpha"] as? NSNumber {
        user.alpha = alpha.doubleValue
    }
    if let audioChannel = map["audioChannel"] as? NSNumber {
        user.audioChannel = audioChannel.intValue
    }
    return user
}

func mapToColor(_ map: [String: Any]) -> UIColor {
    return UIColor(
        red: CGFloat((map["red"] as! NSNumber).intValue),
        green: CGFloat((map["green"] as! NSNumber).intValue),
        blue: CGFloat((map["blue"] as! NSNumber).intValue),
        alpha: 1.0
    )
}

func mapToLiveTranscoding(_ map: [String: Any]) -> AgoraLiveTranscoding {
    let transcoding = AgoraLiveTranscoding.default()
    transcoding.size = mapToSize(map)
    if let videoBitrate = map["videoBitrate"] as? NSNumber {
        transcoding.videoBitrate = videoBitrate.intValue
    }
    if let videoFramerate = map["videoFramerate"] as? NSNumber {
        transcoding.videoFramerate = videoFramerate.intValue
    }
    if let lowLatency = map["lowLatency"] as? Bool {
        transcoding.lowLatency = lowLatency
    }
    if let videoGop = map["videoGop"] as? NSNumber {
        transcoding.videoGop = videoGop.intValue
    }
    if let watermark = map["watermark"] as? [String: Any] {
//        transcoding.watermark = mapToAgoraImage(watermark)
        transcoding.watermarkArray = [mapToAgoraImage(watermark)]
    }
    if let backgroundImage = map["backgroundImage"] as? [String: Any] {
//        transcoding.backgroundImage = mapToAgoraImage(backgroundImage)
        transcoding.backgroundImageArray = [mapToAgoraImage(backgroundImage)]
    }
    if let audioSampleRate = map["audioSampleRate"] as? NSNumber {
        if let audioSampleRate = AgoraAudioSampleRateType(rawValue: audioSampleRate.intValue) {
            transcoding.audioSampleRate = audioSampleRate
        }
    }
    if let audioBitrate = map["audioBitrate"] as? NSNumber {
        transcoding.audioBitrate = audioBitrate.intValue
    }
    if let audioChannels = map["audioChannels"] as? NSNumber {
        transcoding.audioChannels = audioChannels.intValue
    }
    if let audioCodecProfile = map["audioCodecProfile"] as? NSNumber {
        if let audioCodecProfile = AgoraAudioCodecProfileType(rawValue: audioCodecProfile.intValue) {
            transcoding.audioCodecProfile = audioCodecProfile
        }
    }
    if let videoCodecProfile = map["videoCodecProfile"] as? NSNumber {
        if let videoCodecProfile = AgoraVideoCodecProfileType(rawValue: videoCodecProfile.intValue) {
            transcoding.videoCodecProfile = videoCodecProfile
        }
    }
    if let backgroundColor = map["backgroundColor"] as? [String: Any] {
        transcoding.backgroundColor = mapToColor(backgroundColor)
    }
    if let userConfigExtraInfo = map["userConfigExtraInfo"] as? String {
        transcoding.transcodingExtraInfo = userConfigExtraInfo
    }
    if let transcodingUsers = map["transcodingUsers"] as? [Any] {
        transcodingUsers.forEach {
            if let item = $0 as? [String: Any] {
                transcoding.add(mapToTranscodingUser(item))
            }
        }
    }
    return transcoding
}

func mapToChannelMediaInfo(_ map: [String: Any]) -> AgoraChannelMediaRelayInfo {
    let info = AgoraChannelMediaRelayInfo()
    if let channelName = map["channelName"] as? String {
        info.channelName = channelName
    }
    if let token = map["token"] as? String {
        info.token = token
    }
    if let uid = map["uid"] as? NSNumber {
        info.uid = uid.uintValue
    }
    return info
}

func mapToDualStreamConfig(_ map: [String: Any]) -> AgoraSimulcastStreamConfig {
    
    let config = AgoraSimulcastStreamConfig()
    
    if let kBitrate = map["kBitrate"] as? NSNumber {
        config.kBitrate = Int32(kBitrate.intValue)
    }
    
    if let framerate = map["framerate"] as? NSNumber {
        config.framerate = Int32(framerate.intValue)
    }
    
    var dimensionsWidth = 0
    if map.keys.contains("dimensionsWidth") {
        dimensionsWidth = (map["dimensionsWidth"] as! NSNumber).intValue
    }
    
    var dimensionsHeight = 0
    if map.keys.contains("dimensionsHeight") {
        dimensionsHeight = (map["dimensionsHeight"] as! NSNumber).intValue
    }
    if dimensionsWidth > 0 && dimensionsHeight > 0 {
        config.dimensions = CGSize(width: dimensionsWidth, height: dimensionsHeight)
    }
    
    return config
}

func mapToAgoraRtcConnection(_ map: [String: Any]) -> AgoraRtcConnection {
    
    let config = AgoraRtcConnection()
    
    if let channelId = map["channelId"] as? String {
        config.channelId = channelId
    }
    
    if let localUid = map["localUid"] as? NSNumber {
        config.localUid = localUid.uintValue
    }
    
    return config
}

func mapToChannelMediaRelayConfiguration(_ map: [String: Any]) -> AgoraChannelMediaRelayConfiguration {
    let config = AgoraChannelMediaRelayConfiguration()
    if let srcInfo = map["srcInfo"] as? [String: Any] {
        config.sourceInfo = mapToChannelMediaInfo(srcInfo)
    }
    if let destInfos = map["destInfos"] as? [Any] {
        destInfos.forEach {
            if let item = $0 as? [String: Any] {
                let info = mapToChannelMediaInfo(item)
                config.setDestinationInfo(info, forChannelName: info.channelName ?? "")
            }
        }
    }
    return config
}

func mapToLastmileProbeConfig(_ map: [String: Any]) -> AgoraLastmileProbeConfig {
    let config = AgoraLastmileProbeConfig()
    if let probeUplink = map["probeUplink"] as? Bool {
        config.probeUplink = probeUplink
    }
    if let probeDownlink = map["probeDownlink"] as? Bool {
        config.probeDownlink = probeDownlink
    }
    if let expectedUplinkBitrate = map["expectedUplinkBitrate"] as? NSNumber {
        config.expectedUplinkBitrate = expectedUplinkBitrate.uintValue
    }
    if let expectedDownlinkBitrate = map["expectedDownlinkBitrate"] as? NSNumber {
        config.expectedDownlinkBitrate = expectedDownlinkBitrate.uintValue
    }
    return config
}

func mapToWatermarkOptions(_ map: [String: Any]) -> WatermarkOptions {
    let options = WatermarkOptions()
    if let visibleInPreview = map["visibleInPreview"] as? Bool {
        options.visibleInPreview = visibleInPreview
    }
    if let positionInLandscapeMode = map["positionInLandscapeMode"] as? [String: Any] {
        options.positionInLandscapeMode = mapToRect(positionInLandscapeMode)
    }
    if let positionInPortraitMode = map["positionInPortraitMode"] as? [String: Any] {
        options.positionInPortraitMode = mapToRect(positionInPortraitMode)
    }
    return options
}

func mapToLiveInjectStreamConfig(_ map: [String: Any]) -> AgoraLiveInjectStreamConfig {
    let config = AgoraLiveInjectStreamConfig.defaultConfig()
    config.size = mapToSize(map)
    if let videoGop = map["videoGop"] as? NSNumber {
        config.videoGop = videoGop.intValue
    }
    if let videoFramerate = map["videoFramerate"] as? NSNumber {
        config.videoFramerate = videoFramerate.intValue
    }
    if let videoBitrate = map["videoBitrate"] as? NSNumber {
        config.videoBitrate = videoBitrate.intValue
    }
    if let audioSampleRate = map["audioSampleRate"] as? NSNumber {
        if let audioSampleRate = AgoraAudioSampleRateType(rawValue: audioSampleRate.intValue) {
            config.audioSampleRate = audioSampleRate
        }
    }
    if let audioBitrate = map["audioBitrate"] as? NSNumber {
        config.audioBitrate = audioBitrate.intValue
    }
    if let audioChannels = map["audioChannels"] as? NSNumber {
        config.audioChannels = audioChannels.intValue
    }
    return config
}

func mapToCameraCapturerConfiguration(_ map: [String: Any]) -> AgoraCameraCapturerConfiguration {
    let config = AgoraCameraCapturerConfiguration()
    if let frameRate = map["frameRate"] as? NSNumber {
        config.frameRate = frameRate.int32Value
    }
    var captureWidth = 0
    if map.keys.contains("captureWidth") {
        captureWidth = (map["captureWidth"] as! NSNumber).intValue
    }
    
    var captureHeight = 0
    if map.keys.contains("captureHeight") {
        captureHeight = (map["captureHeight"] as! NSNumber).intValue
    }
    if captureWidth > 0 && captureHeight > 0 {
        config.dimensions = CGSize(width: captureWidth, height: captureHeight)
    }
    if let cameraDirection = map["cameraDirection"] as? NSNumber {
        if let cameraDirection = AgoraCameraDirection(rawValue: cameraDirection.uintValue) {
            config.cameraDirection = cameraDirection
        }
    }
    return config
}

func mapToChannelMediaOptions(_ map: [String: Any]) -> AgoraRtcChannelMediaOptions {
    let options = AgoraRtcChannelMediaOptions()
    if let autoSubscribeAudio = map["autoSubscribeAudio"] as? Bool {
        options.autoSubscribeAudio = autoSubscribeAudio
    }
    if let autoSubscribeVideo = map["autoSubscribeVideo"] as? Bool {
        options.autoSubscribeVideo = autoSubscribeVideo
    }
    if let publishCameraTrack = map["publishCameraTrack"] as? Bool {
        options.publishCameraTrack = publishCameraTrack
    }
    if let publishMicrophoneTrack = map["publishMicrophoneTrack"] as? Bool {
        options.publishMicrophoneTrack = publishMicrophoneTrack
    }
    if let publishSecondaryCameraTrack = map["publishSecondaryCameraTrack"] as? Bool {
        options.publishSecondaryCameraTrack = publishSecondaryCameraTrack
    }
    if let publishScreenCaptureVideo = map["publishScreenCaptureVideo"] as? Bool {
        options.publishScreenCaptureVideo = publishScreenCaptureVideo
    }
    if let publishScreenCaptureAudio = map["publishScreenCaptureAudio"] as? Bool {
        options.publishScreenCaptureAudio = publishScreenCaptureAudio
    }
    if let publishCustomAudioTrack = map["publishCustomAudioTrack"] as? Bool {
        options.publishCustomAudioTrack = publishCustomAudioTrack
    }
    if let publishCustomVideoTrack = map["publishCustomVideoTrack"] as? Bool {
        options.publishCustomVideoTrack = publishCustomVideoTrack
    }
    if let clientRoleType = map["clientRoleType"] as? NSNumber {
        if let role = AgoraClientRole(rawValue: clientRoleType.intValue) {
            options.clientRoleType = role
        }
    }
    if let channelProfile = map["channelProfile"] as? NSNumber {
        if let profile = AgoraChannelProfile(rawValue: channelProfile.intValue) {
            options.channelProfile = profile
        }
    }
    if let publishLocalAudio = map["publishLocalAudio"] as? Bool {
        options.publishMicrophoneTrack = publishLocalAudio
    }
    if let publishLocalVideo = map["publishLocalVideo"] as? Bool {
        options.publishCameraTrack = publishLocalVideo
    }
    return options
}

func mapToVideoCanvas(_ map: [String: Any]) -> AgoraRtcVideoCanvas {
    let canvas = AgoraRtcVideoCanvas()
    if let uid = map["uid"] as? NSNumber {
        canvas.uid = uid.uintValue
    }
    if let renderMode = map["renderMode"] as? NSNumber {
        if let mode = AgoraVideoRenderMode(rawValue: renderMode.uintValue) {
            canvas.renderMode = mode
        }
    }
    if let mirrorMode = map["mirrorMode"] as? NSNumber {
        if let mode = AgoraVideoMirrorMode(rawValue: mirrorMode.uintValue) {
            canvas.mirrorMode = mode
        }
    }
    return canvas
}

func mapToLeaveChannelOptions(_ map: [String: Any]) -> AgoraLeaveChannelOptions {
    let options = AgoraLeaveChannelOptions()
    if let stopAudioMixing = map["stopAudioMixing"] as? Bool {
        options.stopAudioMixing = stopAudioMixing
    }
    if let stopAllEffect = map["stopAllEffect"] as? Bool {
        options.stopAllEffect = stopAllEffect
    }
    if let stopMicrophoneRecording = map["stopMicrophoneRecording"] as? Bool {
        options.stopMicrophoneRecording = stopMicrophoneRecording
    }
    return options
}

func mapToRtcEngineConfig(_ map: [String: Any]) -> AgoraRtcEngineConfig {
    let config = AgoraRtcEngineConfig()
    config.appId = map["appId"] as? String
    if let areaCode = map["areaCode"] as? NSNumber {
        config.areaCode = AgoraAreaCodeType(rawValue: areaCode.uintValue)!
    }
    if let logConfig = map["logConfig"] as? [String: Any] {
        config.logConfig = mapToLogConfig(logConfig)
    }
    
    return config
}

func mapToAudioRecordingConfiguration(_ map: [String: Any]) -> AgoraAudioRecordingConfiguration {
    let config = AgoraAudioRecordingConfiguration()
//    if let filePath = map["filePath"] as? String {
//        config.filePath = filePath
//    }
//    if let recordingQuality = map["recordingQuality"] as? NSNumber {
//        if let recordingQuality = AgoraAudioRecordingQuality(rawValue: recordingQuality.intValue) {
//            config.recordingQuality = recordingQuality
//        }
//    }
//    if let recordingPosition = map["recordingPosition"] as? NSNumber {
//        if let recordingPosition = AgoraAudioRecordingPosition(rawValue: recordingPosition.intValue) {
//            config.recordingPosition = recordingPosition
//        }
//    }
//    if let recordingSampleRate = map["recordingSampleRate"] as? NSNumber {
//        config.recordingSampleRate = recordingSampleRate.intValue
//    }
    return config
}

func mapToEncryptionConfig(_ map: [String: Any]) -> AgoraEncryptionConfig {
    let config = AgoraEncryptionConfig()
//    if let encryptionMode = map["encryptionMode"] as? NSNumber {
//        if let encryptionMode = AgoraEncryptionMode(rawValue: encryptionMode.intValue) {
//            config.encryptionMode = encryptionMode
//        }
//    }
//    if let encryptionKey = map["encryptionKey"] as? String {
//        config.encryptionKey = encryptionKey
//    }
//    if let list = map["encryptionKdfSalt"] as? [Any] {
//        var encryptionKdfSalt: [UInt8] = []
//        for i in list.indices {
//            if let item = list[i] as? NSNumber {
//                encryptionKdfSalt[i] = item.uint8Value
//            }
//        }
//        config.encryptionKdfSalt = Data(bytes: encryptionKdfSalt)
//    }
    return config
}

//func mapToRhythmPlayerConfig(_ map: [String: Any]) -> AgoraRtcRhythmPlayerConfig {
//    let config = AgoraRtcRhythmPlayerConfig()
////    if let beatsPerMeasure = map["beatsPerMeasure"] as? NSNumber {
////        config.beatsPerMeasure = beatsPerMeasure.uintValue
////    }
////    if let beatsPerMinute = map["beatsPerMinute"] as? NSNumber {
////        config.beatsPerMinute = beatsPerMinute.uintValue
////    }
////    if let publish = map["publish"] as? NSNumber {
////        config.publish = publish.boolValue
////    }
//    return config
//}

func mapToClientRoleOptions(_ map: [String: Any]) -> AgoraClientRoleOptions {
    let options = AgoraClientRoleOptions()
    if let audienceLatencyLevel = map["audienceLatencyLevel"] as? NSNumber {
        if let audienceLatencyLevel = AgoraAudienceLatencyLevelType(rawValue: audienceLatencyLevel.intValue) {
            options.audienceLatencyLevel = audienceLatencyLevel
        }
    }
    return options
}

func mapToLogConfig(_ map: [String: Any]) -> AgoraLogConfig {
    let config = AgoraLogConfig()
    config.filePath = map["filePath"] as? String
    if let fileSize = map["fileSize"] as? NSNumber {
        config.fileSizeInKB = fileSize.intValue
    }
    if let level = map["level"] as? NSNumber {
        if let level = AgoraLogLevel(rawValue: level.intValue) {
            config.level = level
        }
    }
    return config
}

func mapToDataStreamConfig(_ map: [String: Any]) -> AgoraDataStreamConfig {
    let config = AgoraDataStreamConfig()
    if let syncWithAudio = map["syncWithAudio"] as? Bool {
        config.syncWithAudio = syncWithAudio
    }
    if let ordered = map["ordered"] as? Bool {
        config.ordered = ordered
    }
    return config
}
