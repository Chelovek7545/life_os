import Cocoa
import FlutterMacOS
import Sparkle

class MainFlutterWindow: NSWindow {
  private var updates: PulseUpdater?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)


    // Set minimum window size 
    self.minSize = NSSize(width: 800, height: 600)

    RegisterGeneratedPlugins(registry: flutterViewController)
    updates = PulseUpdater(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}

// Keep the controller and its delegate alive for the lifetime of the window.
private final class PulseUpdater: NSObject, SPUUpdaterDelegate {
  private let channel: FlutterMethodChannel
  private lazy var controller = SPUStandardUpdaterController(
    startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
  private var started = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "pulse/macos_updates", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      let updater = self.controller.updater
      switch call.method {
      case "initialize":
        let args = call.arguments as? [String: Any]
        updater.automaticallyChecksForUpdates = args?["automatic"] as? Bool ?? true
        do {
          if !self.started {
            try updater.start()
            self.started = true
          }
          let info = Bundle.main.infoDictionary
          guard let name = info?["CFBundleShortVersionString"] as? String,
                let build = info?["CFBundleVersion"] as? String else {
            return result(FlutterError(code: "version", message: "Missing bundle version", details: nil))
          }
          result(name + "+" + build)
        } catch {
          result(FlutterError(code: "sparkle", message: error.localizedDescription, details: nil))
        }
      case "setAutomatic":
        guard let value = call.arguments as? Bool else { return result(FlutterMethodNotImplemented) }
        updater.automaticallyChecksForUpdates = value
        result(nil)
      case "download":
        guard self.started && updater.canCheckForUpdates else {
          return result(FlutterError(code: "busy", message: "Sparkle is busy", details: nil))
        }
        self.controller.checkForUpdates(nil)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func updater(_ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem,
               untilInvokingBlock installHandler: @escaping () -> Void) -> Bool {
    // Let Flutter check drafts and flush pending file/SQLite writes first.
    channel.invokeMethod("prepareForUpdate", arguments: nil) { [weak self] answer in
      guard let self = self, answer as? Bool == true else { return }
      self.channel.invokeMethod("shutdownForUpdate", arguments: nil) { result in
        if result == nil { installHandler() }
      }
    }
    return true
  }
}
