package com.formulasea.planner

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import java.io.File
import java.security.MessageDigest

/** Installs the APK that lib/updater.dart downloaded. */
object UpdateInstaller {
    private const val PREFS = "planner_update"
    private const val CHANNEL = "updates"

    fun dir(ctx: Context) = File(ctx.cacheDir, "update")

    fun info(ctx: Context): Map<String, Any?> {
        val p = ctx.packageManager.getPackageInfo(ctx.packageName, 0)
        val by = try { ctx.packageManager.getInstallSourceInfo(ctx.packageName).installingPackageName } catch (e: Exception) { null }
        return mapOf(
            "version" to (p.versionName ?: ""),
            "build" to p.longVersionCode.toInt(),
            // Android asks for the first update; once Planner installed itself it may do it again quietly.
            "silent" to (by == ctx.packageName && ctx.packageManager.canRequestPackageInstalls()),
            "dir" to dir(ctx).path,
        )
    }

    class Broken : Exception("İndirilen dosya bozuk, yeniden inecek")

    /** Runs off the main thread. [byHand]: say so when the new version is in. */
    fun install(ctx: Context, path: String, sha256: String, byHand: Boolean) {
        val f = File(path)
        if (f.canonicalFile.parentFile != dir(ctx).canonicalFile || !f.isFile) throw Broken()
        if (sha256.isNotEmpty() && hash(f) != sha256) throw Broken()
        val pi = ctx.packageManager.packageInstaller
        for (s in pi.mySessions) runCatching { pi.abandonSession(s.sessionId) }
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(ctx.packageName) // anything else is refused
            setSize(f.length())
            setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean("byHand", byHand).commit()
        val id = pi.createSession(params)
        try {
            pi.openSession(id).use { s ->
                s.openWrite("Planner.apk", 0, f.length()).use { out ->
                    f.inputStream().use { it.copyTo(out, 1 shl 16) }
                    s.fsync(out)
                }
                val done = PendingIntent.getBroadcast(
                    ctx, id, Intent(ctx, InstallReceiver::class.java),
                    PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
                s.commit(done.intentSender)
            }
        } catch (e: Exception) {
            runCatching { pi.abandonSession(id) }
            throw e
        }
    }

    private fun hash(f: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        f.inputStream().use {
            val buf = ByteArray(1 shl 16)
            while (true) {
                val n = it.read(buf)
                if (n < 0) break
                md.update(buf, 0, n)
            }
        }
        return md.digest().joinToString("") { b -> "%02x".format(b) }
    }

    /** The new version is in. Android closed the app, so a tap on this brings it back. */
    fun finished(ctx: Context) {
        dir(ctx).deleteRecursively()
        val p = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val byHand = p.getBoolean("byHand", false)
        p.edit().clear().apply()
        if (!byHand) return
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Güncelleme", NotificationManager.IMPORTANCE_LOW))
        val open = PendingIntent.getActivity(ctx, 3, Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE)
        nm.notify(
            7320,
            Notification.Builder(ctx, CHANNEL).setSmallIcon(R.drawable.ic_notification).setContentTitle("Planner güncellendi")
                .setContentText("Sürüm ${info(ctx)["version"]}. Açmak için dokun.").setAutoCancel(true).setContentIntent(open).build(),
        )
    }
}

class InstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val ask = intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java) ?: return
                val top: Activity? = MainActivity.current
                try {
                    if (top != null) top.startActivity(ask) else context.startActivity(ask.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                } catch (e: Exception) {
                    // Android keeps the question; the app offers it again.
                }
                MainActivity.installStatus("asked")
            }
            PackageInstaller.STATUS_SUCCESS -> {}
            PackageInstaller.STATUS_FAILURE_ABORTED -> MainActivity.installStatus("cancelled")
            else -> MainActivity.installStatus(
                when (status) {
                    PackageInstaller.STATUS_FAILURE_STORAGE -> "telefonda yer yok"
                    PackageInstaller.STATUS_FAILURE_CONFLICT -> "imza farklı, APK’yı elle kur"
                    PackageInstaller.STATUS_FAILURE_BLOCKED -> "telefon engelledi"
                    else -> intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: "hata $status"
                },
            )
        }
    }
}
