package com.mulingo.mulingo

import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Extend Flutter surface edge-to-edge behind status bar & display cutout
        // so there is NEVER a white band at the top; Flutter SafeArea handles insets cleanly.
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
    }
}
