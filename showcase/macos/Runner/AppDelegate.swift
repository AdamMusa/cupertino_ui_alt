import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    // False, unlike the Flutter template's true: this app restores no state,
    // and leaving restoration on puts the window back at its saved frame after
    // MainFlutterWindow has sized it. See the note there.
    return false
  }

}
