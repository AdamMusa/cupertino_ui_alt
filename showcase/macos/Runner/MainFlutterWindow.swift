import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // A size the sidebar and a two-up grid of component cards both fit in.
    // 1280 is not arbitrary: the content column stops at 1040 points and the
    // sidebar is 256, so this is the first width at which nothing is cramped
    // and nothing is stretched. The minimum is below the 768-point mark where
    // CupertinoDrawerScaffold moves the sidebar over the content instead of
    // beside it, so that behaviour can be seen by dragging the window.
    let size = NSSize(width: 1280, height: 800)
    self.contentMinSize = NSSize(width: 520, height: 520)
    // Measured, and the reason the size below is set on a later run-loop
    // turn rather than here: with restoration on, AppKit puts the window
    // back at its saved frame *after* the first turn, so a resize that
    // logged 1280 points wide was 800 by the time the window appeared.
    // The showcase has no state worth restoring, so it opts out and the
    // size below is the last word.
    self.isRestorable = false

    self.title = "cupertino_ui_alt"
    // The sidebar runs to the top of the window, as a Mac sidebar does, so the
    // title bar is transparent and the toolbar area is left to the content.
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    // Without this the Flutter view starts *below* the title bar and the strip
    // above it is the window's own background, which is black whatever
    // appearance the app is in -- visible as a dark band across the top of a
    // light-mode window. With it, the view fills the frame and the traffic
    // lights float over the sidebar, which is what a Mac sidebar window does.
    // The sidebar's first row is padded down to clear them.
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = true

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()

    // On the next turn of the run loop, deliberately, and not before `super`
    // or straight after it. AppKit finishes laying the window out -- and
    // restores the frame it saved under its autosave name -- after
    // `awakeFromNib` returns, so a size set inside this method is overwritten
    // before the window is ever shown. Measured: setting it here and logging
    // the frame afterwards reported 1280 wide, and the window came up at 800.
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.setContentSize(size)
      self.center()
    }
  }
}
