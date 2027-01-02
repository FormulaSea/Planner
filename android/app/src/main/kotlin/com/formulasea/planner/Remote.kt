package com.formulasea.planner

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * Data that can change without a new APK: data/timetable.json and data/config.json are read
 * straight from the repo by the phone itself (bells, midnight, boot), so a new timetable or a
 * tweak in config.json arrives even when Planner is never opened.
 */
object Remote {
    private const val PREFS = "planner_remote"
    private const val BASE = "https://raw.githubusercontent.com/FormulaSea/Planner/main/data/"
    private const val EVERY = 3 * 60 * 60_000L

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun get(name: String): String? = try {
        val c = URL(BASE + name + "?t=" + System.currentTimeMillis() / 60_000).openConnection() as HttpURLConnection
        c.connectTimeout = 10_000
        c.readTimeout = 10_000
        c.setRequestProperty("Cache-Control", "no-cache")
        try {
            if (c.responseCode == 200) c.inputStream.bufferedReader().readText() else null
        } finally {
            c.disconnect()
        }
    } catch (e: Exception) {
        null
    }

    /** Fetches both files at most every three hours (or always with [force]); true if anything changed. */
    fun pull(ctx: Context, force: Boolean = false): Boolean {
        val p = prefs(ctx)
        if (!force && System.currentTimeMillis() - p.getLong("at", 0) < EVERY) return false
        p.edit().putLong("at", System.currentTimeMillis()).apply()
        var changed = false
        get("timetable.json")?.let { if (Timetable.replace(ctx, it)) changed = true }
        get("config.json")?.let { raw ->
            val ok = try { JSONObject(raw); true } catch (e: Exception) { false }
            if (ok && raw != p.getString("config", null)) {
                p.edit().putString("config", raw).apply()
                changed = true
            }
        }
        return changed
    }

    fun config(ctx: Context): JSONObject = try {
        JSONObject(prefs(ctx).getString("config", null) ?: "{}")
    } catch (e: Exception) {
        JSONObject()
    }

    /** A list of strings from config.json, or [fallback] if it has none. */
    fun strings(ctx: Context, key: String, fallback: List<String>): List<String> {
        val a: JSONArray = config(ctx).optJSONArray(key) ?: return fallback
        val out = (0 until a.length()).map { a.optString(it) }.filter { it.isNotBlank() }
        return out.ifEmpty { fallback }
    }
}
