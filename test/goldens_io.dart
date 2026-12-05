// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// cupertino_ui_alt: upstream delegates to package:flutter_goldens, which is a
// path dependency inside the flutter/packages monorepo and is not published.
// Upstream also keeps its golden PNGs in Skia Gold rather than in the package,
// so there is nothing on disk to compare against here. This shim lets the
// forked parity suite run: every behavioural assertion executes normally, and
// `matchesGoldenFile` becomes a no-op instead of failing on a missing file.
//
// Set CUPERTINO_UI_ALT_GOLDENS=strict to restore real local comparison once
// golden files have been generated with `flutter test --update-goldens`.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  if (Platform.environment['CUPERTINO_UI_ALT_GOLDENS'] != 'strict') {
    goldenFileComparator = _SkippingGoldenFileComparator();
  }
  await testMain();
}

class _SkippingGoldenFileComparator implements GoldenFileComparator {
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async => true;

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {}

  @override
  Uri getTestUri(Uri key, int? version) => key;
}
