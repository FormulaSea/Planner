package com.formulasea.planner

import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.webkit.CookieManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    companion object {
        /** The open app, if there is one. */
        var current: MainActivity? = null
            private set

        fun tapped() = current?.live?.invokeMethod("changed", null)
        fun installStatus(s: String) = current?.updates?.invokeMethod("status", s)
    }

    private var live: MethodChannel? = null
    private var updates: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        current = this
        super.onCreate(savedInstanceState)
    }

    override fun onDestroy() {
        if (current === this) current = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val m = flutterEngine.dartExecutor.binaryMessenger
        // Saves the in-app browser's cookies (the e-Devlet session) to disk on request.
        MethodChannel(m, "planner/cookies").setMethodCallHandler { call, result ->
            when (call.method) {
                "flush" -> {
                    CookieManager.getInstance().flush()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(m, "planner/lessons").setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    Timetable.save(this, call.argument("json"), call.argument("keys"), call.argument<Boolean>("enabled") == true)
                    NowBar.refresh(this)
                    Widgets.update(this)
                    result.success(null)
                }
                "test" -> {
                    NowBar.test(this)
                    result.success(null)
                }
                "promotionSettings" -> {
                    NowBar.openSettings(this)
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
        live = MethodChannel(m, "planner/live").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> result.success(Plan.take(this@MainActivity))
                    "refresh" -> {
                        NowBar.refresh(this@MainActivity)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        updates = MethodChannel(m, "planner/update").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "info" -> result.success(UpdateInstaller.info(this@MainActivity))
                    "install" -> thread {
                        val error = try {
                            UpdateInstaller.install(applicationContext, call.argument<String>("path")!!, call.argument<String>("sha256") ?: "", call.argument<Boolean>("byHand") == true)
                            null
                        } catch (e: Exception) {
                            e
                        }
                        runOnUiThread {
                            if (error == null) result.success(null)
                            else result.error(if (error is UpdateInstaller.Broken) "broken" else "failed", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onPause() {
        CookieManager.getInstance().flush()
        super.onPause()
    }
}
