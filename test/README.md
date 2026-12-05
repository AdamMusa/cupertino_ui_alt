# Parity test suite

Everything in this directory is forked verbatim from `cupertino_ui` 1.1.7 (see
`../UPSTREAM.md`) except for this file, `goldens_io.dart`, `goldens_web.dart`,
`api_parity_test.dart` and `native/`. It is the package's parity harness: if a
widget's behaviour diverges from upstream Cupertino, upstream's own tests
fail.

Only the import path is rewritten
(`package:cupertino_ui` -> `package:cupertino_ui_alt`). No assertion is
weakened, skipped or deleted.

The native backend deliberately stays **off** under `flutter test`: platform
views do not render in the widget tester, so native-backed widgets fall back to
the forked Dart implementation there. That is what makes it possible to run
upstream's suite unmodified. See `lib/src/native/native_backend.dart`.

Which leaves two things upstream's suite cannot see, and two tests of our own.

`api_parity_test.dart` holds this fork to upstream's public API, parameter
defaults included — a default is only visible when a caller omits the
argument, and upstream's tests mostly pass arguments. It compares every public
declaration in `lib/src` against a baseline extracted from a pristine 1.1.7,
and separately asserts the runtime value of each default that was allowed to
move textually.

`native/` holds tests of the native layer, which upstream does not have.
`native/typed_channel_test.dart` covers the generated platform channel: every
properties struct round-trips through the generated codec with every field
populated, and again with every field null, since null is the protocol — it
means "this widget has no value here", and the native side answers it by
leaving the system default alone. Each case also asserts the struct's field
count, so a field added to `pigeons/cupertino_native.dart` and not added here
fails rather than crossing the bridge untested.

What those tests cannot reach is the Swift side, because there is no Swift in a
`flutter test` process. `tool/pigeon.sh --check` covers the half of that which
is checkable without a device: that the committed Swift is what the schema
generates.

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
