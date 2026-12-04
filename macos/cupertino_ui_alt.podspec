Pod::Spec.new do |s|
  s.name             = 'cupertino_ui_alt'
  s.version          = '0.2.0'
  s.summary          = 'Native AppKit controls behind the Cupertino widget API.'
  s.description      = <<-DESC
Renders Cupertino widgets as real AppKit controls via Platform Views, with a
small dart:ffi bridge for synchronous trait reads.
                       DESC
  s.homepage         = 'https://github.com/AdamMusa/cupertino_ui_alt'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'cupertino_ui_alt' => 'adammusaaly@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.swift'
  s.dependency 'FlutterMacOS'
  # NSSwitch is macOS 10.15+.
  s.platform         = :osx, '10.15'
  s.swift_version    = '5.0'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    # See the iOS podspec: without these the @_cdecl exports in FFIBridge.swift
    # are stripped and every DynamicLibrary.process() lookup fails.
    'DEAD_CODE_STRIPPING' => 'NO',
    'STRIP_STYLE' => 'non-global',
  }
end
