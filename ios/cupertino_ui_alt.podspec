Pod::Spec.new do |s|
  s.name             = 'cupertino_ui_alt'
  s.version          = '0.2.0'
  s.summary          = 'Native UIKit controls behind the Cupertino widget API.'
  s.description      = <<-DESC
Renders Cupertino widgets as real UIKit controls via Platform Views, with a
small dart:ffi bridge for synchronous trait reads.
                       DESC
  s.homepage         = 'https://github.com/AdamMusa/cupertino_ui_alt'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'cupertino_ui_alt' => 'adammusaaly@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.{swift,h}'
  s.public_header_files = 'Classes/include/**/*.h'
  s.dependency 'Flutter'
  # UIApplication's key window is only reachable through UIWindowScene from
  # iOS 15, and that read is how the FFI bridge answers for the system accent
  # colour. UIButton.Configuration -- the only route to the authentic tinted
  # and filled backgrounds, and to Liquid Glass on iOS 26 -- is iOS 15 too.
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.0'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    # Cocoapods links this plugin's Swift statically into the host app binary,
    # so the @_cdecl exports in FFIBridge.swift are reachable through
    # DynamicLibrary.process() -- but only if the linker is told to keep them.
    # Nothing in the compiled Swift references them, so dead-code stripping
    # removes them and every FFI lookup fails with "symbol not found".
    'DEAD_CODE_STRIPPING' => 'NO',
    # Keeps global symbol names in the binary, which is what dlsym needs.
    'STRIP_STYLE' => 'non-global',
  }
end
