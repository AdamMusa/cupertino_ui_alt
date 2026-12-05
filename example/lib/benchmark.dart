// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Measures what the native rendering layer costs, by scrolling the showcase
/// past every control and recording what each frame took.
///
/// Run it twice on the same device, in the same session, same window size:
///
/// ```sh
/// flutter run -d macos --profile -t lib/benchmark.dart
/// flutter run -d macos --profile -t lib/benchmark.dart --dart-define=paint_only=true
/// ```
///
/// `paint_only` is the control group, and it is a fair one: this package's
/// `lib/src` is a verbatim fork of `package:cupertino_ui` 1.1.7, so pinning
/// the tree to [CupertinoNativeRenderingMode.never] runs upstream's own
/// painting code, unchanged, in the same process on the same frames. The
/// difference between the two runs is the native layer and nothing else —
/// which is a cleaner comparison than two apps built against two packages.
///
/// Profile mode matters. A debug build measures the Dart VM's unoptimised
/// code, and a platform view costs the same there while everything around it
/// costs several times more, which flatters the native path for a reason that
/// has nothing to do with it.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/scheduler.dart' show FrameTiming, SchedulerBinding;

import 'package:cupertino_ui_alt/cupertino_ui_alt.dart';

import 'main.dart';

/// How many times to scroll the gallery from top to bottom and back.
const int kSweeps = 6;

/// How long one sweep takes. Long enough that the scroll is a real one rather
/// than a jump, short enough that the whole run is over in under a minute.
const Duration kSweepDuration = Duration(milliseconds: 2500);

void main() => runApp(const BenchmarkApp());

/// The showcase, scrolled by the clock instead of by a finger.
class BenchmarkApp extends StatefulWidget {
  const BenchmarkApp({super.key});

  @override
  State<BenchmarkApp> createState() => _BenchmarkAppState();
}

class _BenchmarkAppState extends State<BenchmarkApp> {
  final ScrollController _controller = ScrollController();
  final List<FrameTiming> _timings = <FrameTiming>[];
  bool _recording = false;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => unawaited(_run()));
  }

  void _onTimings(List<FrameTiming> timings) {
    if (_recording) {
      _timings.addAll(timings);
    }
  }

  Future<void> _run() async {
    // One sweep before recording starts. The first pass through the list is
    // where every platform view is created, every SF Symbol is resolved and
    // every shader is warmed, and none of that happens again — counting it
    // would be measuring start-up under the name of scrolling.
    await _sweep();
    _recording = true;
    for (int i = 0; i < kSweeps; i++) {
      await _sweep();
    }
    _recording = false;
    _report();
  }

  Future<void> _sweep() async {
    if (!_controller.hasClients) {
      return;
    }
    final double extent = _controller.position.maxScrollExtent;
    await _controller.animateTo(extent, duration: kSweepDuration, curve: Curves.linear);
    await _controller.animateTo(0, duration: kSweepDuration, curve: Curves.linear);
  }

  void _report() {
    final List<int> build = <int>[
      for (final FrameTiming t in _timings) t.buildDuration.inMicroseconds,
    ]..sort();
    final List<int> raster = <int>[
      for (final FrameTiming t in _timings) t.rasterDuration.inMicroseconds,
    ]..sort();
    final List<int> total = <int>[
      for (final FrameTiming t in _timings) t.totalSpan.inMicroseconds,
    ]..sort();

    final Map<String, Object?> report = <String, Object?>{
      'mode': kPaintOnly ? 'paint_only' : 'native',
      'platform': Platform.operatingSystem,
      'nativeBackendAvailable': CupertinoNativeBackend.isAvailable && !kPaintOnly,
      'frames': _timings.length,
      'buildMicros': _summary(build),
      'rasterMicros': _summary(raster),
      'totalSpanMicros': _summary(total),
      // A frame budget of 16.7 ms is the wrong bar on a 120 Hz display, so
      // both are reported and the reader picks the one their device uses.
      'framesOver16ms': total.where((int t) => t > 16667).length,
      'framesOver8ms': total.where((int t) => t > 8333).length,
    };
    // print, not stdout.writeln: on a device the engine forwards `print` to
    // the tool's log, while a raw stdout write goes to a stream nobody is
    // reading. And exit only after a turn of the event loop, so the line is
    // on its way before the process stops.
    // ignore: avoid_print
    print('CUPERTINO_UI_ALT_BENCHMARK ${jsonEncode(report)}');
    Timer(const Duration(seconds: 2), () => exit(0));
  }

  Map<String, Object?> _summary(List<int> sorted) {
    if (sorted.isEmpty) {
      return <String, Object?>{'count': 0};
    }
    int at(double q) => sorted[((sorted.length - 1) * q).round()];
    final int sum = sorted.reduce((int a, int b) => a + b);
    return <String, Object?>{
      'mean': (sum / sorted.length).round(),
      'p50': at(0.50),
      'p90': at(0.90),
      'p99': at(0.99),
      'max': sorted.last,
    };
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: const CupertinoThemeData(brightness: Brightness.light),
      builder: (BuildContext context, Widget? child) {
        if (!kPaintOnly) {
          return child!;
        }
        return CupertinoNativeRendering(
          mode: CupertinoNativeRenderingMode.never,
          child: child!,
        );
      },
      home: GalleryPage(
        brightness: Brightness.light,
        onBrightnessChanged: (Brightness _) {},
        scrollController: _controller,
      ),
    );
  }
}
