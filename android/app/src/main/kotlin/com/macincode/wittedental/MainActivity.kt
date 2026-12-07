package com.macincode.wittedental

import android.content.Context
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val securityChannel = "com.macincode.wittedental/security"
    private val prefsName = "witte_security_prefs"
    private val screenshotKey = "screenshot_restricted"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val restricted = getSharedPreferences(prefsName, Context.MODE_PRIVATE)
            .getBoolean(screenshotKey, true)
        applyScreenshotRestriction(restricted)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, securityChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setScreenshotRestriction" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        getSharedPreferences(prefsName, Context.MODE_PRIVATE)
                            .edit()
                            .putBoolean(screenshotKey, enabled)
                            .apply()
                        applyScreenshotRestriction(enabled)
                        result.success(enabled)
                    }
                    "isScreenshotRestricted" -> {
                        val restricted = getSharedPreferences(prefsName, Context.MODE_PRIVATE)
                            .getBoolean(screenshotKey, true)
                        result.success(restricted)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun applyScreenshotRestriction(enabled: Boolean) {
        runOnUiThread {
            if (enabled) {
                window.setFlags(
                    WindowManager.LayoutParams.FLAG_SECURE,
                    WindowManager.LayoutParams.FLAG_SECURE,
                )
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
        }
    }
}
