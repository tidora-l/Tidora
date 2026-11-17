platform :ios, '17.6'
use_frameworks!

target 'Tidora' do
  pod 'Alamofire', '~> 5.11'
  pod 'Kingfisher', '~> 8.0'
  pod 'KeychainAccess'
  pod 'Adjust/AdjustWebBridge', '~> 5.7.0'
  pod 'lottie-ios', '~> 4.5'
  pod 'AgoraRtcEngine_Special_iOS', '4.5.3.6'

  # UniMP 5.24 — local package from official zip UniMPSDK_iOS@5.24.zip
  # (gitcode CocoaPods tags currently only publish up to 5.15; do not pin a guessed 5.24 tag)
  pod 'unimp', :path => './Vendor/UniMPSDK', :subspecs => [
    'Core',
    'XMLHttpRequest',
    'Log',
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
end
