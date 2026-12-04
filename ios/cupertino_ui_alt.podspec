Pod::Spec.new do |s|
  s.name             = 'cupertino_ui_alt'
  s.version          = '0.1.0'
  s.summary          = 'Native Cupertino UI (Swift/UIKit) behind a Material-identical Flutter widget API.'
  s.description      = <<-DESC
Renders Flutter widgets using real UIKit controls via Platform Views, with
an FFI bridge for fast native theme/trait/haptic queries.
                       DESC
  s.homepage         = 'https://github.com/example/cupertino_ui_alt'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'TODO' => 'TODO@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.swift'
  s.public_header_files = 'Classes/include/**/*.h'
  s.dependency 'Flutter'
  s.platform         = :ios, '12.0'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    # dart:ffi's DynamicLibrary.process() must resolve the @_cdecl-exported
    # symbols below from this statically-linked pod; these two settings stop
    # the linker from stripping/dead-code-eliminating them. Verify on device
    # build, not just simulator -- this is unverified from a Linux sandbox.
    'STRIP_STYLE' => 'non-global',
    'DEAD_CODE_STRIPPING' => 'NO',
  }
  s.swift_version = '5.0'
end
