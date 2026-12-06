// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoScrubber` with a real `NSScrubber`.
///
/// `NSScrubber` is data-source-driven, which is the shape that keeps
/// `NSTableView` and `NSOutlineView` out of this package: a table asks its
/// delegate for a view per row, and a view written in Dart does not exist.
/// A scrubber asks the same question, but the answer is one of exactly two
/// AppKit classes -- `NSScrubberTextItemView`, whose whole content is a
/// `title`, and `NSScrubberImageItemView`, whose whole content is an `image`.
/// Both measured as `NSScrubberArrangedView` subclasses carrying nothing else.
/// So the data source below is not a stand-in for a caller's views; it is the
/// control's entire item vocabulary, and `NativeScrubberItem` holds all of it.
///
/// `NSScrubber` is macOS 10.12.2, below the plugin's 11.0 floor, so no part of
/// this class needs an availability gate.
///
/// Four measured facts shape `apply(_:)`, and each is worth stating because
/// nothing documents them:
///
///   * `reloadData()` resets `selectedIndex` to -1. So the selection is always
///     written *after* a reload, never before, or changing the items would
///     silently clear the selection the Dart side still believes in.
///   * writing `selectedIndex` sends no delegate message, so the value the
///     Dart widget echoes back after our own event cannot come round again.
///   * writing an out-of-range `selectedIndex` is accepted verbatim -- 99 on a
///     five-item scrubber stays 99 -- so it is clamped here.
///   * the control reports an intrinsic size of (-1, 30) whatever its frame,
///     so the 30 is advice, not a constraint; a scrubber given a 56-point box
///     lays its items out at 56. The Dart side owns the height.
final class NativeScrubberView: TypedNativeControlPlatformView<ScrubberProperties>,
  ScrubberApi
{
  /// The identifiers the two item views are registered under. Measured:
  /// `makeItem(withIdentifier:owner:)` answers nil for an identifier that was
  /// never registered, so both are registered up front in `build()` and an
  /// item picks between them by whether it carries a symbol.
  private enum ItemIdentifier {
    static let text = NSUserInterfaceItemIdentifier("cupertino_ui_alt.scrubber.text")
    static let image = NSUserInterfaceItemIdentifier("cupertino_ui_alt.scrubber.image")
  }

  private let scrubber = NSScrubber()

  /// The items as Dart last described them. Also the data source's backing
  /// store, read on the main thread only, as every AppKit callback is.
  private var items: [NativeScrubberItem] = []

  /// The colour a text item's label is drawn in, already resolved.
  ///
  /// Resolved rather than left as the dynamic `labelColor`, because the item
  /// views live inside the scrubber's own content hierarchy and a dynamic
  /// colour there is resolved against whatever appearance that hierarchy
  /// carries -- which is the Touch Bar's, where `labelColor` is white. The
  /// value is recomputed on every push, so a brightness change still lands.
  private var labelColor: NSColor = .labelColor

  /// Whether the row currently reports selections. False stops the delegate
  /// reporting and makes the container refuse the hit; see
  /// `ScrubberProperties.enabled` for why it changes nothing visually.
  private var reportsSelection = true

  /// Sends this scrubber's events to the Dart widget that owns it.
  private lazy var events = ScrubberEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    scrubber.dataSource = self
    scrubber.delegate = self
    scrubber.register(NSScrubberTextItemView.self, forItemIdentifier: ItemIdentifier.text)
    scrubber.register(NSScrubberImageItemView.self, forItemIdentifier: ItemIdentifier.image)
    // `.both`, not `.width`: the scrubber's intrinsic height is advice the
    // Dart side has already taken -- the box it built is `itemHeight` tall and
    // the items are laid out to the same number -- so the control fills it.
    container.install(scrubber, fill: .both)
  }

  override func register() {
    ScrubberApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    ScrubberApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: ScrubberProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: ScrubberProperties) {
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    // `NSScrubber` pins itself to the Touch Bar's own appearance: measured,
    // `effectiveAppearance` is `NSAppearanceNameFunctionRow` even for a
    // scrubber sitting in an ordinary aqua window. Every system colour it
    // resolves then comes out of the Touch Bar's palette -- its
    // `backgroundColor` is a near-black and `labelColor` is white -- which is
    // right on a Touch Bar and invisible in a window. Pinning it to the
    // container's own appearance puts it back in the window's world. It is
    // re-pinned on every push rather than left to track, because an explicit
    // appearance does not follow its ancestors and the Dart side pushes
    // whenever the brightness changes.
    scrubber.appearance = container.effectiveAppearance
    labelColor = Self.resolve(.labelColor, in: container.effectiveAppearance)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      scrubber.userInterfaceLayoutDirection = direction
    }
    if let enabled = properties.enabled {
      reportsSelection = enabled
      container.isInert = !enabled
    }
    applyBehaviour(properties)
    applySelectionStyles(properties)
    applyLayout(properties)
    // Items before selection, and selection last of all: `reloadData()` clears
    // `selectedIndex` to -1, measured, so a reload followed by nothing would
    // drop a selection the Dart widget still holds.
    applyItems(properties.items ?? [])
    applySelectedIndex(properties.selectedIndex)
    if let background = ColorCodec.color(properties.backgroundColor) {
      scrubber.backgroundColor = background
    }
  }

  /// The properties that are the control's own state and cost nothing to
  /// re-apply.
  private func applyBehaviour(_ properties: ScrubberProperties) {
    switch properties.mode {
    case .fixed:
      scrubber.mode = .fixed
    case .free:
      scrubber.mode = .free
    case nil:
      break
    }
    switch properties.itemAlignment {
    case .unaligned:
      scrubber.itemAlignment = .none
    case .leading:
      scrubber.itemAlignment = .leading
    case .center:
      scrubber.itemAlignment = .center
    case .trailing:
      scrubber.itemAlignment = .trailing
    case nil:
      break
    }
    if let arrows = properties.showsArrowButtons {
      scrubber.showsArrowButtons = arrows
    }
    if let indicators = properties.showsAdditionalContentIndicators {
      scrubber.showsAdditionalContentIndicators = indicators
    }
    if let floats = properties.floatsSelectionViews {
      scrubber.floatsSelectionViews = floats
    }
    if let continuous = properties.continuous {
      scrubber.isContinuous = continuous
    }
  }

  /// The two selection styles, which stack: a scrubber can fill behind the
  /// selected item and ring it at the same time.
  ///
  /// Both are nil on a fresh `NSScrubber`, measured, which is why
  /// `NativeScrubberSelectionStyle` carries a `hidden` case: it is the only
  /// way for the Dart side to ask for AppKit's own default back once it has
  /// sent something else.
  private func applySelectionStyles(_ properties: ScrubberProperties) {
    if let background = properties.selectionBackgroundStyle {
      scrubber.selectionBackgroundStyle = Self.selectionStyle(background)
    }
    if let overlay = properties.selectionOverlayStyle {
      scrubber.selectionOverlayStyle = Self.selectionStyle(overlay)
    }
  }

  private static func selectionStyle(
    _ style: NativeScrubberSelectionStyle
  ) -> NSScrubberSelectionStyle? {
    switch style {
    case .hidden:
      return nil
    case .roundedBackground:
      return .roundedBackground
    case .outlineOverlay:
      return .outlineOverlay
    }
  }

  /// Installs the layout the Dart side asked for, reusing the one already
  /// there when it is the right class.
  ///
  /// Guarded, because assigning `scrubberLayout` is not free: it rebuilds every
  /// item's placement, and a push that only moved the selection has no business
  /// doing that. A fresh `NSScrubber` already carries an `NSScrubberFlowLayout`
  /// with an item size of 50 by 30 and zero spacing, measured.
  private func applyLayout(_ properties: ScrubberProperties) {
    let height = properties.itemHeight ?? 30
    switch properties.layout {
    case .proportional:
      let visible = max(1, Int(properties.visibleItems ?? 5))
      if let existing = scrubber.scrubberLayout as? NSScrubberProportionalLayout {
        if existing.numberOfVisibleItems != visible {
          existing.numberOfVisibleItems = visible
        }
      } else {
        scrubber.scrubberLayout = NSScrubberProportionalLayout(
          numberOfVisibleItems: visible)
      }
    case .flow, nil:
      let size = NSSize(width: properties.itemWidth ?? 50, height: height)
      let spacing = properties.itemSpacing ?? 0
      let flow: NSScrubberFlowLayout
      if let existing = scrubber.scrubberLayout as? NSScrubberFlowLayout {
        flow = existing
      } else {
        flow = NSScrubberFlowLayout()
        scrubber.scrubberLayout = flow
      }
      if flow.itemSize != size {
        flow.itemSize = size
      }
      if flow.itemSpacing != spacing {
        flow.itemSpacing = spacing
      }
    }
  }

  /// Replaces the items, and reloads only when they actually differ.
  ///
  /// `reloadData()` tears every item view down and clears the selection, so it
  /// is the one call here worth guarding: a push that moved nothing but the
  /// theme must not restart the row.
  private func applyItems(_ wanted: [NativeScrubberItem]) {
    guard !Self.sameItems(items, wanted) else { return }
    items = wanted
    scrubber.reloadData()
  }

  private static func sameItems(
    _ a: [NativeScrubberItem], _ b: [NativeScrubberItem]
  ) -> Bool {
    guard a.count == b.count else { return false }
    for (left, right) in zip(a, b) where left.title != right.title || left.symbol != right.symbol {
      return false
    }
    return true
  }

  /// Writes the selection, clamped.
  ///
  /// AppKit does not clamp: writing 99 to a five-item scrubber leaves
  /// `selectedIndex` at 99, measured, and the row then has a selection that
  /// cannot be drawn. Anything outside the items becomes -1, which is the
  /// control's own spelling of "nothing selected".
  private func applySelectedIndex(_ index: Int64?) {
    guard let index else { return }
    let resolved = index >= 0 && index < Int64(items.count) ? Int(index) : -1
    guard scrubber.selectedIndex != resolved else { return }
    // Sends no delegate message, measured, so this cannot come back as an
    // event and start a loop with the Dart widget's own rebuild.
    scrubber.selectedIndex = resolved
  }
}

// MARK: - NSScrubberDataSource

extension NativeScrubberView: NSScrubberDataSource {
  func numberOfItems(for scrubber: NSScrubber) -> Int {
    items.count
  }

  func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
    // Defensive rather than expected: AppKit asks only for indices inside the
    // count this object just reported, but the alternative to a bounds check
    // here is a crash in someone else's app during a reload.
    guard index >= 0 && index < items.count else {
      return NSScrubberItemView()
    }
    let item = items[index]
    // Symbol wins over title, because the two item views are different classes
    // and one item is one view. Documented on `NativeScrubberItem.symbol`.
    if let symbol = item.symbol, !symbol.isEmpty {
      let view =
        scrubber.makeItem(withIdentifier: ItemIdentifier.image, owner: nil)
        as? NSScrubberImageItemView ?? NSScrubberImageItemView()
      // An unknown symbol name leaves an empty image rather than no view: a
      // nil here would mean no item where the Dart side described one, and a
      // gap in the row is harder to diagnose than a blank item.
      view.image =
        NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage()
      // Measured: the item view's image view comes set to
      // `scaleProportionallyUpOrDown`, which takes a 16-point SF Symbol and
      // blows it up to the item's full width -- a 50-wide item gave a 50x50
      // image view inside a 30-point row, so the glyph was enlarged and then
      // clipped top and bottom. That is reasonable on a Touch Bar, where the
      // owning app supplies artwork already sized to the strip, and wrong for
      // a symbol. `scaleProportionallyDown` never enlarges, so the symbol
      // draws at its own size, centred, whole.
      view.imageView.imageScaling = .scaleProportionallyDown
      return view
    }
    let view =
      scrubber.makeItem(withIdentifier: ItemIdentifier.text, owner: nil)
      as? NSScrubberTextItemView ?? NSScrubberTextItemView()
    view.title = item.title ?? ""
    // Measured, and the one place this class overrides AppKit's own drawing:
    // `NSScrubberTextItemView`'s text field comes coloured
    // `alternateSelectedControlTextColor`, which resolves to pure white under
    // Aqua, Dark Aqua *and* the Function Row appearance alike -- it is the
    // colour for text on an accent fill, and on a Touch Bar's dark strip it is
    // the right one. In a window it is white on white: the row renders, the
    // items are laid out, and nothing is legible. Shipping that unchanged
    // would be shipping an invisible control, so the label takes `labelColor`,
    // which the pinned appearance above resolves to the window's own.
    view.textField.textColor = labelColor
    return view
  }

  /// `color` as a plain sRGB value under `appearance`.
  ///
  /// A dynamic `NSColor` resolves when it is drawn, against the appearance of
  /// the view drawing it -- which inside a scrubber is the Touch Bar's. This
  /// pins the answer to the appearance the Dart side asked for, so the colour
  /// cannot be re-resolved into the Touch Bar's palette further down.
  private static func resolve(_ color: NSColor, in appearance: NSAppearance) -> NSColor {
    var resolved = color
    appearance.performAsCurrentDrawingAppearance {
      resolved = color.usingColorSpace(.sRGB) ?? color
    }
    return resolved
  }
}

// MARK: - NSScrubberDelegate

extension NativeScrubberView: NSScrubberDelegate {
  func scrubber(_ scrubber: NSScrubber, didSelectItemAt selectedIndex: Int) {
    // A disabled row reports nothing. The container refuses the hit as well,
    // so this is a second lock on the same door rather than the only one.
    guard reportsSelection else { return }
    guard selectedIndex >= 0 && selectedIndex < items.count else { return }
    events.onSelectedIndexChanged(index: Int64(selectedIndex)) { _ in }
  }
}
