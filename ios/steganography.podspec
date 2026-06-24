Pod::Spec.new do |s|
  s.name             = 'steganography'
  s.version          = '0.1.0'
  s.summary          = 'Native JPEG-DCT and LSB steganography for Flutter.'
  s.description      = <<-DESC
Flutter plugin: AES-256-GCM / GOST Magma payload encryption and native
image steganography (LSB, DCT, TelegramRobust2, DCT Residual Modulation)
on iOS using libjpeg-turbo.
                       DESC
  s.homepage         = 'https://github.com/anastasiaduplina/steganography'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Anastasia Duplina' => 'https://github.com/anastasiaduplina' }
  s.source           = { :path => '.' }
  s.source_files = 'steganography/Sources/steganography/**/*.{swift,h,m}', 'jpeg_stego/**/*.{h,cpp}'
  s.exclude_files = 'steganography/Sources/steganography/PrivacyInfo.xcprivacy'
  s.public_header_files = 'jpeg_stego/include/jpeg_stego_api.h'
  s.dependency 'Flutter'
  s.dependency 'libjpeg-turbo', '~> 3.1'
  s.platform = :ios, '12.0'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386 x86_64',
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
    'HEADER_SEARCH_PATHS' => '$(inherited) "${PODS_ROOT}/libjpeg-turbo/prebuilt/iphonesimulator/install/include" "${PODS_ROOT}/libjpeg-turbo/prebuilt/iphoneos/install/include" "${PODS_TARGET_SRCROOT}/jpeg_stego/include" "${PODS_TARGET_SRCROOT}/jpeg_stego/io" "${PODS_TARGET_SRCROOT}/jpeg_stego/util"',
    'OTHER_LDFLAGS[sdk=iphoneos*]' => '$(inherited) -force_load "${PODS_ROOT}/libjpeg-turbo/prebuilt/libjpeg-device.a"',
    'OTHER_LDFLAGS[sdk=iphonesimulator*]' => '$(inherited) -force_load "${PODS_ROOT}/libjpeg-turbo/prebuilt/libjpeg-simulator.a"',
  }
  s.libraries = 'c++'
  s.swift_version = '5.0'
  s.resource_bundles = {
    'steganography_privacy' => ['steganography/Sources/steganography/PrivacyInfo.xcprivacy'],
  }
end
