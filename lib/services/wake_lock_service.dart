import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/web_bridge.dart';

/// Cross-platform screen wake-lock controller with zero third-party plugins.
///
/// - **Android / Linux / macOS / Windows:** invokes `MethodChannel('com.mulingo.app/wakelock')`
///   method `setEnabled({'enabled': bool})`.
/// - **Web:** delegates to [WebBridge.setWakeLock] (`navigator.wakeLock.request('screen')`
///   with `visibilitychange` re-acquisition and gesture retry in `web/index.html`).
/// - **Tests / unsupported runners:** swallows [MissingPluginException] and platform
///   errors cleanly so practice is never interrupted.
class WakeLockService {
  WakeLockService._();

  static final WakeLockService instance = WakeLockService._();

  static const String channelName = 'com.mulingo.app/wakelock';
  static const MethodChannel channel = MethodChannel(channelName);

  /// When `true`, skips platform channel / WebBridge dispatch while still updating
  /// [isActive] and invoking [setEnabledOverrideForTesting] if set.
  static bool testMode = false;

  /// Optional test hook to intercept or record [setEnabled] transitions.
  static Future<void> Function(bool enabled)? setEnabledOverrideForTesting;

  /// Optional override to exercise the WebBridge path under non-web `flutter test`.
  @visibleForTesting
  static bool? isWebOverrideForTesting;

  bool _isActive = false;

  /// Whether Mulingo currently intends the screen wake lock to be active.
  bool get isActive => _isActive;

  bool get _useWebBridge => isWebOverrideForTesting ?? kIsWeb;

  /// Acquires (`enabled == true`) or releases (`enabled == false`) the wake lock.
  Future<void> setEnabled(bool enabled) async {
    _isActive = enabled;
    final hook = setEnabledOverrideForTesting;
    if (hook != null) {
      await hook(enabled);
      return;
    }
    if (testMode) return;
    try {
      if (_useWebBridge) {
        await WebBridge.setWakeLock(enabled);
      } else {
        await channel.invokeMethod<void>('setEnabled', <String, Object>{
          'enabled': enabled,
        });
      }
    } on MissingPluginException {
      // Expected in headless unit/widget tests or runners without a handler.
    } on PlatformException {
      // Ignore OS-level refusal (e.g., headless session or power policy).
    } catch (_) {
      // Never crash or interrupt practice if the platform wake lock fails.
    }
  }

  /// Resets in-memory state and test overrides (for automated tests).
  @visibleForTesting
  void resetForTesting() {
    _isActive = false;
    testMode = false;
    setEnabledOverrideForTesting = null;
    isWebOverrideForTesting = null;
  }
}
