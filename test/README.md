# Parity test suite

Everything in this directory except this file, `goldens_io.dart` and
`goldens_web.dart` is forked verbatim from `cupertino_ui` 1.1.7 (see
`../UPSTREAM.md`). It is the package's parity harness: if a widget's behaviour
diverges from upstream Cupertino, upstream's own tests fail.

Only the import path is rewritten
(`package:cupertino_ui` -> `package:cupertino_ui_alt`). No assertion is
weakened, skipped or deleted.

The native backend deliberately stays **off** under `flutter test`: platform
views do not render in the widget tester, so native-backed widgets fall back to
the forked Dart implementation there. That is what makes it possible to run
upstream's suite unmodified. See `lib/src/native/native_backend.dart`.

Native-backend tests live in `native/`, which upstream does not have.

## Golden files

Upstream keeps its golden images in Skia Gold rather than in the package, and
reaches them through `package:flutter_goldens` — a path dependency inside the
flutter/packages monorepo that is not published to pub.dev. There are therefore
no golden PNGs on disk here, and `matchesGoldenFile` is a no-op by default.

**Goldens are not verified locally.** Behavioural assertions are.

To opt into real comparison after generating images locally:

```sh
flutter test --update-goldens
CUPERTINO_UI_ALT_GOLDENS=strict flutter test
```
