package com.formulasea.planner

import android.webkit.CookieManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Saves the in-app browser's cookies (the e-Devlet session) to disk on request.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planner/cookies").setMethodCallHandler { call, result ->
            when (call.method) {
                "flush" -> {
                    CookieManager.getInstance().flush()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onPause() {
        CookieManager.getInstance().flush()
        super.onPause()
    }
}
