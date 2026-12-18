platform :ios, '17.6'
use_frameworks!

target 'Tidora' do
  pod 'Alamofire', '~> 5.11'
  pod 'Kingfisher', '~> 8.0'
  pod 'KeychainAccess'
  pod 'lottie-ios', '~> 4.5'
  pod 'AgoraRtcEngine_Special_iOS', '4.5.3.6'

  # UniMP 5.24 — local package from official zip UniMPSDK_iOS@5.24.zip
  # (gitcode CocoaPods tags currently only publish up to 5.15; do not pin a guessed 5.24 tag)
  pod 'unimp', :path => './Vendor/UniMPSDK', :subspecs => [
    'Core',
    'XMLHttpRequest',
    'Log',
    'Cache',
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
