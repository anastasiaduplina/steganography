Pod::Spec.new do |s|
  s.name             = 'libjpeg-turbo'
  s.version          = '3.1.1'
  s.summary          = 'SIMD-accelerated libjpeg-compatible JPEG codec library.'
  s.homepage         = 'https://libjpeg-turbo.org'
  s.license          = { :type => 'BSD and IJG', :file => 'LICENSE.md' }
  s.author           = { 'libjpeg-turbo Project' => 'https://libjpeg-turbo.org' }
  s.source           = {
    :git => 'https://github.com/libjpeg-turbo/libjpeg-turbo.git',
    :tag => s.version.to_s,
  }
  s.platform         = :ios, '12.0'

  s.prepare_command  = <<-CMD
    set -e
    ROOT="$PWD"

    build_for() {
      SYSROOT="$1"
      OUT="$2"
      LIB_NAME="$3"
      mkdir -p "$OUT" && cd "$OUT"
      cmake "$ROOT" \
        -DCMAKE_SYSTEM_NAME=iOS \
        -DCMAKE_SYSTEM_PROCESSOR=arm64 \
        -DCMAKE_OSX_SYSROOT="$SYSROOT" \
        -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0 \
        -DCMAKE_INSTALL_PREFIX=install \
        -DENABLE_SHARED=OFF \
        -DENABLE_STATIC=ON \
        -DWITH_TURBOJPEG=OFF \
        -DWITH_JAVA=OFF \
        -DWITH_TOOLS=OFF \
        -DWITH_TESTS=OFF
      cmake --build . --config Release -j$(sysctl -n hw.ncpu)
      cmake --install . --config Release
      cp libjpeg.a "$ROOT/prebuilt/$LIB_NAME"
      rm -f libjpeg.a
      cd "$ROOT"
    }

    mkdir -p prebuilt
    build_for iphonesimulator prebuilt/iphonesimulator libjpeg-simulator.a
    build_for iphoneos prebuilt/iphoneos libjpeg-device.a
  CMD

  s.preserve_paths     = 'prebuilt'
  s.xcconfig           = {
    'HEADER_SEARCH_PATHS' => '"${PODS_ROOT}/libjpeg-turbo/prebuilt/iphonesimulator/install/include" "${PODS_ROOT}/libjpeg-turbo/prebuilt/iphoneos/install/include"',
    'OTHER_LDFLAGS[sdk=iphoneos*]' => '$(inherited) -force_load "${PODS_ROOT}/libjpeg-turbo/prebuilt/libjpeg-device.a"',
    'OTHER_LDFLAGS[sdk=iphonesimulator*]' => '$(inherited) -force_load "${PODS_ROOT}/libjpeg-turbo/prebuilt/libjpeg-simulator.a"',
  }
end
