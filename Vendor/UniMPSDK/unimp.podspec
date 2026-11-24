Pod::Spec.new do |s|
  s.name         = 'unimp'
  # Official UniMP iOS SDK 5.24 from:
  # https://web-ext-storage.dcloud.net.cn/unimpsdk/ios/UniMPSDK_iOS@5.24.zip
  # Matched HBuilderX changelog id: 5.24.2026081301
  # Note: gitcode.com/dcloud/unimpsdk-ios CocoaPods tags currently stop at 5.15;
  # this local path pod packages the official 5.24 zip Core (+XHR/Log).
  s.version      = '5.24'
  s.summary      = 'DCloud UniMP SDK (local 5.24 Core)'
  s.homepage     = 'https://nativesupport.dcloud.net.cn/UniMPDocs/UseSdk/ios.html'
  s.license      = { :type => 'Commercial', :file => 'license.md' }
  s.author       = { 'DCloud' => 'https://www.dcloud.io' }
  s.source       = { :path => '.' }
  s.platform     = :ios, '13.0'
  s.static_framework = true
  s.default_subspec = 'Core'

  s.pod_target_xcconfig = {
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'arm64',
    'OTHER_LDFLAGS' => '$(inherited) -ObjC'
  }
  s.user_target_xcconfig = {
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'arm64',
    'OTHER_LDFLAGS' => '$(inherited) -ObjC'
  }

  s.subspec 'Core' do |ss|
    ss.public_header_files = 'Core/Headers/**/*.h'
    ss.source_files = 'Core/Headers/**/*.h'
    ss.vendored_libraries = 'Core/Libs/*.a'
    ss.vendored_frameworks = 'Core/Libs/*.framework'
    ss.resources = 'Core/Resources/*'
    ss.frameworks = 'UIKit', 'CoreText', 'JavaScriptCore', 'WebKit', 'CoreTelephony',
                    'MediaPlayer', 'QuartzCore', 'CFNetwork', 'Foundation', 'CoreFoundation',
                    'CoreGraphics', 'QuickLook', 'CoreServices', 'CoreMotion', 'AVFoundation',
                    'AVKit', 'GLKit', 'OpenGLES', 'AssetsLibrary', 'CoreLocation', 'AddressBook',
                    'CoreMedia', 'MetalKit', 'Metal', 'VideoToolbox', 'AudioToolbox', 'Security'
    ss.libraries = 'c++', 'iconv', 'z', 'bz2'
  end

  s.subspec 'XMLHttpRequest' do |ss|
    ss.vendored_libraries = 'XMLHttpRequest/Libs/*.a'
  end

  s.subspec 'Log' do |ss|
    ss.vendored_libraries = 'Log/Libs/*.a'
  end

  s.subspec 'Cache' do |ss|
    ss.vendored_libraries = 'Cache/Libs/*.a'
  end

  s.subspec 'OAuth' do |ss|
    ss.vendored_libraries = 'OAuth/Libs/*.a'
    ss.weak_frameworks = 'AuthenticationServices'
  end

  s.subspec 'Share' do |ss|
    ss.vendored_libraries = 'Share/Libs/*.a'
    ss.frameworks = 'Social'
  end

  s.subspec 'Zip' do |ss|
    ss.vendored_libraries = 'Zip/Libs/*.a'
  end

  s.subspec 'Record' do |ss|
    ss.vendored_frameworks = 'Record/Libs/*.framework'
  end
end
