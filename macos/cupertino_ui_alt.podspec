Pod::Spec.new do |s|
  s.name             = 'cupertino_ui_alt'
  s.version          = '0.1.0'
  s.summary          = 'Native Cupertino UI (Swift/AppKit) behind a Material-identical Flutter widget API.'
  s.description      = <<-DESC
Renders Flutter widgets using real AppKit controls via Platform Views, with
an FFI bridge for fast native theme/trait/haptic queries.
                       DESC
  s.homepage         = 'https://github.com/example/cupertino_ui_alt'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'TODO' => 'TODO@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.swift'
  s.dependency 'FlutterMacOS'
  # 10.15 floor: NativeSwitchView uses NSSwitch, introduced in macOS 10.15.
  s.platform         = :osx, '10.15'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'STRIP_STYLE' => 'non-global',
    'DEAD_CODE_STRIPPING' => 'NO',
  }
  s.swift_version = '5.0'
end
