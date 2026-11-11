platform :ios, '17.6'
use_frameworks!

target 'Tidora' do
  pod 'Alamofire', '~> 5.11'
  pod 'Kingfisher', '~> 8.0'
  pod 'KeychainAccess'
  pod 'Adjust/AdjustWebBridge', '~> 5.7.0'
  pod 'lottie-ios', '~> 4.5'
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
