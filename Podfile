platform :ios, '17.6'
use_frameworks!

target 'Tidora' do
  pod 'Alamofire', '~> 5.11'
  pod 'Kingfisher', '~> 8.0'
  pod 'KeychainAccess'
  pod 'Adjust/AdjustWebBridge', '~> 5.7.0'
  pod 'lottie-ios', '~> 4.5'
  pod 'AgoraRtcEngine_Special_iOS', '4.5.3.6'

  # Native plugin ports (moduleSDKs). Uncomment / add when wiring real SDKs:
  pod 'Bugly'
  pod 'MQTTClient', '~> 0.15.3'
  # pod 'CocoaMQTT'
  # Native SVGA is not required on iOS by the Streamer acceptance scope
  # (the iOS gift animation flow uses WebView). The Swift bridge keeps a safe no-op fallback.
  pod 'TensorFlowLiteC', '~> 2.17.0'
  # Amplify Face Liveness is typically added via SPM (Amplify, AWSCognitoAuthPlugin, FaceLiveness).

  # UniMP 5.24 — local package from official zip UniMPSDK_iOS@5.24.zip
  # (gitcode CocoaPods tags currently only publish up to 5.15; do not pin a guessed 5.24 tag)
  pod 'unimp', :path => './Vendor/UniMPSDK', :subspecs => [
    'Core',
    'XMLHttpRequest',
    'Log',
    'Cache',
    'OAuth',
    'Share',
    'Zip',
    'Record',
  ]
end

post_install do |installer|
  installer.pods_project.build_configurations.each do |config|
    config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.6'
  end

  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.6'
    end
  end

  # UniMP ships x86_64-only simulator slices; TensorFlowLiteC declares a conflicting value,
  # so CocoaPods drops the setting from the app xcconfig unless it is restored here.
  installer.aggregate_targets.each do |aggregate|
    aggregate.xcconfigs.each do |config_name, xcconfig|
      xcconfig.attributes['EXCLUDED_ARCHS[sdk=iphonesimulator*]'] = 'arm64'
      xcconfig.save_as(aggregate.xcconfig_path(config_name))
    end
  end
end
