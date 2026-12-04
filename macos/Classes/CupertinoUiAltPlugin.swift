import AppKit
import FlutterMacOS

public class CupertinoUiAltPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger
    registrar.register(NativeButtonViewFactory(messenger: messenger), withId: "cupertino_ui_alt/button")
    registrar.register(NativeSwitchViewFactory(messenger: messenger), withId: "cupertino_ui_alt/switch")
    registrar.register(NativeCheckboxViewFactory(messenger: messenger), withId: "cupertino_ui_alt/checkbox")
    registrar.register(NativeRadioViewFactory(messenger: messenger), withId: "cupertino_ui_alt/radio")
    registrar.register(NativeSliderViewFactory(messenger: messenger), withId: "cupertino_ui_alt/slider")
    registrar.register(NativeTextFieldViewFactory(messenger: messenger), withId: "cupertino_ui_alt/textfield")
    registrar.register(NativeCircularProgressViewFactory(messenger: messenger), withId: "cupertino_ui_alt/circular_progress")
    registrar.register(NativeLinearProgressViewFactory(messenger: messenger), withId: "cupertino_ui_alt/linear_progress")
    registrar.register(NativeDatePickerViewFactory(messenger: messenger), withId: "cupertino_ui_alt/date_picker")
    registrar.register(NativeSegmentedControlViewFactory(messenger: messenger), withId: "cupertino_ui_alt/segmented_control")
    registrar.register(NativeSearchBarViewFactory(messenger: messenger), withId: "cupertino_ui_alt/search_bar")
  }
}
