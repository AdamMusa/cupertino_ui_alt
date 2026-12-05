// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import UIKit

/// Backs `CupertinoSearchBar` with a real `UISearchBar`.
///
/// `UISearchBar` is iOS 2.0, so there is nothing to gate at the class level.
/// One property inside it is newer than this plugin's iOS 15 floor:
/// `isEnabled` is iOS 16.4, and only that line is wrapped. A bar that was
/// *asked* to be disabled on an older system never gets here at all -- the
/// Dart side keeps the composed bar for those, so this is the belt to that
/// braces rather than a silent no-op. See
/// `NativeCupertinoSearchBar.fallbackReason`.
///
/// Two guards matter in `apply`. Assigning `text` moves the caret to the end,
/// and assigning `scopeButtonTitles` rebuilds the scope segments and drops the
/// selection; both arrive on every push, including the echo of the user's own
/// typing, so both are skipped when the bar already holds the value.
final class NativeSearchBarView: TypedNativeControlPlatformView<SearchBarProperties>,
  SearchBarApi, UISearchBarDelegate
{
  private let searchBar = UISearchBar()

  /// The last height sent through `onMeasured`, so an unchanged measurement
  /// does not cross the channel on every layout pass -- and, more to the
  /// point, does not send Dart into a rebuild that lays this view out again.
  private var reportedHeight: CGFloat?

  /// Sends this bar's events to the Dart widget that owns it.
  private lazy var events = SearchBarEvents(
    binaryMessenger: messenger,
    messageChannelSuffix: channelSuffix
  )

  override func build() {
    searchBar.delegate = self
    // The whole box, not the centre of it: a search bar is a bar.
    container.install(searchBar, fillsContainer: true)
    container.didLayout = { [weak self] in self?.reportHeight() }
  }

  override func register() {
    SearchBarApiSetup.setUp(
      binaryMessenger: messenger, api: self, messageChannelSuffix: channelSuffix)
  }

  override func unregister() {
    SearchBarApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: channelSuffix)
  }

  func setProperties(properties: SearchBarProperties) throws {
    apply(properties)
  }

  override func apply(_ properties: SearchBarProperties) {
    applyText(properties)
    searchBar.placeholder = properties.placeholder
    searchBar.prompt = properties.prompt
    searchBar.searchBarStyle = Self.style(properties.style)
    searchBar.showsCancelButton = properties.showsCancelButton ?? false
    applyScopes(properties)
    searchBar.isTranslucent = properties.translucent ?? true
    // `tintColor` is null_resettable: assigning nil is how UIKit is told to go
    // back to the inherited tint, which is what a null field means here.
    searchBar.tintColor = ColorCodec.color(properties.tintColor)
    searchBar.barTintColor = ColorCodec.color(properties.barTintColor)
    if #available(iOS 16.4, *) {
      searchBar.isEnabled = properties.enabled ?? true
    }
    container.overrideUserInterfaceStyle = BrightnessCodec.userInterfaceStyle(
      properties.theme?.brightness)
    // The magnifier leads and the cancel button trails, both of which UIKit
    // mirrors for a right-to-left layout.
    searchBar.semanticContentAttribute = TextDirectionCodec.semanticContentAttribute(
      properties.textDirection)
  }

  // MARK: - Measuring

  /// Tells Dart how tall this bar needs to be at the width it was given.
  ///
  /// `UISearchBar` does not degrade when it is given less: the scope bar is
  /// laid out below the bar's own full height either way, so a box a few
  /// points short clips the scope container and leaves the segmented control
  /// inside it at zero alpha -- a bar with no scope bar at all rather than a
  /// shorter one. The composed bar fixes the box from this package's own
  /// widgets and has no way to know UIKit's metrics, which move between
  /// releases, so the measurement has to come from here.
  ///
  /// Only the height. The width is Flutter's and a bar fills it.
  private func reportHeight() {
    let width = container.bounds.width
    // A pass before Flutter has given the view a box measures nothing.
    guard width > 0 else { return }
    let height = searchBar.sizeThatFits(CGSize(width: width, height: 0)).height
    guard height > 0, reportedHeight != height else { return }
    reportedHeight = height
    events.onMeasured(height: Double(height)) { _ in }
  }

  // MARK: - Text

  private func applyText(_ properties: SearchBarProperties) {
    // A null field means the Dart widget has no value here, so the bar keeps
    // what it has. An equal one means this push is the echo of a keystroke the
    // user just made, and assigning it would send the caret to the end of the
    // query mid-word. Only a value that actually differs is written.
    guard let text = properties.text, searchBar.text != text else { return }
    searchBar.text = text
  }

  // MARK: - Scopes

  /// Applies the scope titles, the selection and the scope bar's visibility.
  ///
  /// Order matters and is UIKit's, not a preference: the titles have to be in
  /// place before an index into them means anything, and
  /// `selectedScopeButtonIndex` is documented to be ignored when it is out of
  /// range -- so an index pushed before its titles would be dropped and never
  /// retried.
  private func applyScopes(_ properties: SearchBarProperties) {
    let titles = properties.scopeTitles
    // Reassigning the titles rebuilds the scope bar's segments, which is both
    // visible and a lost selection, so it is skipped when nothing moved.
    if searchBar.scopeButtonTitles != titles {
      searchBar.scopeButtonTitles = titles
    }
    if let selected = properties.selectedScopeIndex {
      let index = Int(selected)
      if searchBar.selectedScopeButtonIndex != index {
        searchBar.selectedScopeButtonIndex = index
      }
    }
    // `showsScopeBar` changes the bar's own layout, and UIKit draws no scope
    // bar for fewer than two titles whatever this says -- which is why the
    // Dart side measures the composed bar under the same rule.
    //
    // The animated setter with `animated: false`, not the plain property:
    // there is no transition to run inside a platform view, and the plain
    // property leaves the reveal to a later animation that never comes. Swift
    // imports `-setShowsScopeBar:animated:` under this shorter name.
    searchBar.setShowsScope(properties.showsScopeBar ?? false, animated: false)
  }

  // MARK: - Style

  /// The bar's background style.
  ///
  /// `.standard` is the schema's name for `UISearchBarStyle.default`, Dart
  /// having reserved the word. The `nil` arm shares it: a push with no style
  /// means the widget has no value there, and `.default` is `searchBarStyle`'s
  /// own default.
  ///
  /// The arms are written out rather than defaulted, because on an *optional*
  /// enum `case .none` binds to `Optional.none` and not to a case of the enum.
  private static func style(_ value: NativeSearchBarStyle?) -> UISearchBar.Style {
    switch value {
    case .prominent: return .prominent
    case .minimal: return .minimal
    case .standard, nil: return .default
    }
  }

  // MARK: - UISearchBarDelegate

  func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
    events.onChanged(text: searchText) { _ in }
  }

  func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
    events.onSubmitted(text: searchBar.text ?? "") { _ in }
  }

  func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
    // UIKit does none of this itself. A bare `UISearchBar` only tells its
    // delegate that the button was pressed -- it is `UISearchController` that
    // clears the query and dismisses the keyboard, and there is no controller
    // here. `SearchBarEvents.onCancel` promises the field is already cleared
    // and has already resigned first responder when it arrives, so this is
    // where that becomes true, and it is also what an app written against
    // UIKit directly would put in this method.
    if searchBar.text?.isEmpty == false {
      searchBar.text = ""
      // Assigning `text` does not call `searchBar(_:textDidChange:)`, so the
      // Dart controller would otherwise keep the query the user just
      // cancelled and push it straight back down.
      events.onChanged(text: "") { _ in }
    }
    // Resigning sends `searchBarTextDidEndEditing`, so onFocusChange(false)
    // travels on its own and is not reported twice here.
    searchBar.resignFirstResponder()
    events.onCancel { _ in }
  }

  func searchBar(_ searchBar: UISearchBar, selectedScopeButtonIndexDidChange selectedScope: Int) {
    events.onScopeChanged(index: Int64(selectedScope)) { _ in }
  }

  func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
    events.onFocusChange(focused: true) { _ in }
  }

  func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
    events.onFocusChange(focused: false) { _ in }
  }
}
