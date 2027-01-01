import Cocoa
import FlutterMacOS
import IOKit.pwr_mgt

class MainFlutterWindow: NSWindow {
  private static let wakeLockChannelName = "com.mulingo.app/wakelock"
  private var wakeLockChannel: FlutterMethodChannel?
  private var wakeLockAssertionId: IOPMAssertionID = 0
  private var hasWakeLockAssertion = false

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(
      name: Self.wakeLockChannelName,
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "setEnabled":
        let args = call.arguments as? [String: Any]
        let enabled = (args?["enabled"] as? Bool) ?? (call.arguments as? Bool) ?? true
        DispatchQueue.main.async {
          self.setWakeLockEnabled(enabled)
          result(nil)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.wakeLockChannel = channel

    super.awakeFromNib()
  }

  private func setWakeLockEnabled(_ enabled: Bool) {
    if enabled {
      guard !hasWakeLockAssertion else { return }
      var assertionId: IOPMAssertionID = 0
      let status = IOPMAssertionCreateWithName(
        kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
        IOPMAssertionLevel(kIOPMAssertionLevelOn),
        "Practicing music in Mulingo" as CFString,
        &assertionId
      )
      if status == kIOReturnSuccess {
        wakeLockAssertionId = assertionId
        hasWakeLockAssertion = true
      }
    } else {
      releaseWakeLock()
    }
  }

  private func releaseWakeLock() {
    guard hasWakeLockAssertion else { return }
    IOPMAssertionRelease(wakeLockAssertionId)
    wakeLockAssertionId = 0
    hasWakeLockAssertion = false
  }

  deinit {
    releaseWakeLock()
  }
}
