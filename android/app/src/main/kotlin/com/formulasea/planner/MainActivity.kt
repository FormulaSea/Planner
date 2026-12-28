package com.formulasea.planner

import android.app.NotificationManager
import android.content.Intent
import android.os.Build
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
        lessons(flutterEngine)
    }

    private fun lessons(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "planner/lessons").setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    LessonLive.save(this, call.argument<String>("json"), call.argument<Boolean>("enabled") == true)
                    result.success(null)
                }
                "test" -> {
                    LessonLive.test(this)
                    result.success(null)
                }
                "promotionSettings" -> {
                    LessonLive.openPromotionSettings(this)
                    result.success(null)
                }
                "notificationsAllowed" -> {
                    result.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                }
                "open" -> {
                    startActivity(Intent(this, TimetableActivity::class.java))
                    result.success(null)
                }
                // Whether the system lets Planner show Live Updates (Now Bar).
                "canPromote" -> {
                    val nm = getSystemService(NotificationManager::class.java)
                    result.success(if (Build.VERSION.SDK_INT >= 36) nm.canPostPromotedNotifications() else false)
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
