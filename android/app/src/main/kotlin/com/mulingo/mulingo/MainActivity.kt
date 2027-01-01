package com.mulingo.mulingo

import android.os.Bundle
import android.view.WindowManager
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val WAKELOCK_CHANNEL = "com.mulingo.app/wakelock"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Extend Flutter surface edge-to-edge behind status bar & display cutout
        // so there is NEVER a white band at the top; Flutter SafeArea handles insets cleanly.
        WindowCompat.setDecorFitsSystemWindows(window, false)
        // Keep the screen awake immediately on launch (permission-free; auto-releases in background).
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WAKELOCK_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setEnabled" -> {
                        val args = call.arguments as? Map<*, *>
                        val enabled =
                            (args?.get("enabled") as? Boolean)
                                ?: (call.arguments as? Boolean)
                                ?: true
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
