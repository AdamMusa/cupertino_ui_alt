// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// The cupertino_ui_alt showcase.
///
/// Every component in the package, running on the real UIKit and AppKit
/// classes, in an app whose own frame is built out of the package it is
/// showing. See `example/` for the parity harness, which is a different
/// document for a different reader: that one exists so each control can be
/// checked against its measurements, and this one exists to make the argument.
library;

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

import 'src/shell/shell.dart';

void main() => runApp(const ShowcaseApp());

/// The root.
class ShowcaseApp extends StatefulWidget {
  /// Creates the app.
  const ShowcaseApp({super.key});

  @override
  State<ShowcaseApp> createState() => _ShowcaseAppState();
}

class _ShowcaseAppState extends State<ShowcaseApp> {
  /// The appearance the reader picked, or null to follow the system.
  ///
  /// Null is the default and the interesting one: a `CupertinoThemeData` with
  /// no brightness lets every native control follow the operating system's own
  /// appearance, which is what a Mac app does. Naming one here is an override,
  /// and the native side honours it by pinning each control's `NSAppearance`
  /// rather than repainting anything.
  Brightness? _brightness;

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'cupertino_ui_alt',
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(brightness: _brightness),
      home: ShowcaseShell(
        onBrightnessChanged: (Brightness? b) => setState(() => _brightness = b),
      ),
    );
  }
}
