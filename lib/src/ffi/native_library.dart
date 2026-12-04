import 'dart:ffi';
import 'dart:io';

import 'bindings_generated.dart';

DynamicLibrary _openNativeLibrary() {
  // Both platforms link this plugin's Swift sources statically into the
  // host app/process, so the @_cdecl-exported symbols are already loaded.
  if (Platform.isIOS || Platform.isMacOS) {
    return DynamicLibrary.process();
  }
  throw UnsupportedError(
    'cupertino_ui_alt only supports iOS and macOS (native Swift backend).',
  );
}

final CupertinoUiAltBindings cupertinoUiAltBindings =
    CupertinoUiAltBindings(_openNativeLibrary());
