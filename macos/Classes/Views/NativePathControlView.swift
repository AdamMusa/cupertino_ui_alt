// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import AppKit

/// Backs `CupertinoPathControl` with a real `NSPathControl`.
///
/// Two things about this control come from outside the app, and neither is
/// available to anything drawn in Flutter. The icons are the Finder's:
/// assigning `url` makes AppKit fill `pathItems` with one item per component,
/// each carrying the image the file system has for that path -- a volume, a
/// bundle, a folder somebody gave a custom icon. And the truncation is the
/// system's: the header says a `NSPathStyleStandard` path that cannot be fully
/// displayed loses its middle components, which AppKit decides as the control
/// is laid out and which no arithmetic on this side is party to.
///
/// `NSPathControl` is macOS 10.5 and the plugin's floor is 11, so neither the
/// class nor anything touched here needs an availability gate: `url`,
/// `pathStyle` and `backgroundColor` are 10.5, and `isEditable`,
/// `placeholderString`, `clickedPathItem` and `pathItems` -- the newest of
/// them -- are 10.10.
final class NativePathControlView: TypedNativeControlPlatformView<PathControlProperties>,
  PathControlApi
{
  private let control = NSPathControl()

  /// The path the control is showing, as the string it arrived as.
  ///
  /// Kept for two reasons. Assigning `url` is not free -- AppKit discards every
  /// `NSPathControlItem` and builds a fresh one per component, asking the file
  /// system for each icon -- and it is also what distinguishes a value the user
  /// moved from one this side put there, which is what `reportPath()` needs.
  private var shownPath: String?

  /// Sends this control's events to the Dart widget that owns it.
  private lazy var events = PathControlEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    control.target = self
    control.action = #selector(handleAction)
    // The whole width, its own height. The width is the configuration and not
    // just the placement -- it is what decides how much of the path AppKit can
    // show before it starts dropping components out of the middle -- but the
    // height is the control's, and it is 22 points: measured, since the header
    // publishes no metric. The composed fallback's box is a line of text plus
    // padding and comes out a few points taller than that, so stretching to
    // fill would draw a bezel taller than any real path control on the system.
    container.install(control, fill: .width)
  }

  override func register() {
    PathControlApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    PathControlApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: PathControlProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: PathControlProperties) {
    // Before the path: `pathStyle` is what decides whether the control draws
    // the whole path or only its last component, and switching it rebuilds the
    // presentation, so it is guarded rather than reassigned under a push that
    // moved some other field. The type is `NSPathStyle` in the header; Swift
    // renamed it to a nested one.
    let style: NSPathControl.Style = {
      switch properties.pathStyle {
      case .popUp: return .popUp
      case .standard, nil: return .standard
      }
    }()
    if control.pathStyle != style {
      control.pathStyle = style
    }
    applyPath(properties.path)
    control.placeholderString = properties.placeholder
    if let color = ColorCodec.color(properties.backgroundColor) {
      // Only when Dart named one. AppKit's own default is a light blue under
      // the standard style and nil under the pop-up, neither of which is a
      // colour this side can name -- the blue is not a published `NSColor` --
      // so a null field has to leave the property as the control set it.
      control.backgroundColor = color
    }
    // The header's own default is YES, and an editable control also accepts
    // dropped files and folders: either way the value it lands on arrives
    // through `reportPath()`.
    control.isEditable = properties.editable ?? true
    control.isEnabled = properties.enabled ?? true
    container.appearance = BrightnessCodec.appearance(properties.theme?.brightness)
    if let direction = TextDirectionCodec.userInterfaceLayoutDirection(
      properties.textDirection)
    {
      control.userInterfaceLayoutDirection = direction
    }
  }

  /// Puts `path` on the control as a file URL.
  ///
  /// Not validated and not refused when it does not exist: AppKit asks the
  /// file system only for the icons, so a path to something that is not there
  /// is still drawn, component by component, with generic images. A caller
  /// showing a path it is about to create, or one on a volume that has been
  /// ejected, gets the control rather than an empty one.
  private func applyPath(_ path: String?) {
    guard path != shownPath else { return }
    shownPath = path
    control.url = path.map { URL(fileURLWithPath: $0) }
  }

  // MARK: - Events

  @objc private func handleAction() {
    // `clickedPathItem` is read here and nowhere else. The header is explicit
    // that it is valid only while the action is being sent, so there is no
    // stored reference to it and no work deferred past this call.
    guard let clicked = control.clickedPathItem else {
      // Nil is the header's own signal that the control's value moved rather
      // than a component being clicked: a drop on an editable control, or the
      // path the pop-up style's "Choose..." row came back from its NSOpenPanel
      // with. The action is sent for both, which is why this view observes no
      // `url` of its own.
      reportPath()
      return
    }
    guard let url = clicked.url, let index = indexOfItem(clicked) else { return }
    events.onClicked(index: Int64(index), path: url.path) { _ in }
  }

  /// Where `item` sits in the path, counted from the root.
  ///
  /// By identity first, because `pathItems` holds the very objects AppKit built
  /// from the URL and the clicked one is normally among them. The fall back to
  /// a URL match is for the pop-up style, where the click arrives through a
  /// menu AppKit built for itself and the header only promises the item is
  /// "correctly set" -- not that it is the same object. Nil rather than a
  /// guessed index when neither finds it: a component click that cannot be
  /// addressed is better dropped than reported against the wrong component.
  private func indexOfItem(_ item: NSPathControlItem) -> Int? {
    let items = control.pathItems
    if let index = items.firstIndex(where: { $0 === item }) {
      return index
    }
    guard let url = item.url else { return nil }
    return items.firstIndex { $0.url == url }
  }

  /// Reports the path the control now holds, if it is not the one this side
  /// put there.
  ///
  /// The guard is what keeps an echo from coming back around: Dart answers
  /// this event by pushing the new path down, and that push must not look like
  /// another change. It also drops an action sent while the control has no
  /// value at all, which a click on a placeholder produces.
  private func reportPath() {
    guard let path = control.url?.path, path != shownPath else { return }
    shownPath = path
    events.onChanged(path: path) { _ in }
  }
}
