package com.formulasea.planner

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.ChronoUnit

/** Reads the snapshot the app saves; every widget picks "today" by itself. */
private object Snap {
    val dayShort = arrayOf("Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz")
    val dayUpper = arrayOf("PZT", "SAL", "ÇAR", "PER", "CUM", "CMT", "PAZ")

    fun load(prefs: SharedPreferences): JSONObject? = try {
        prefs.getString("snapshot", null)?.let { JSONObject(it) }
    } catch (e: Exception) {
        null
    }

    fun day(s: JSONObject?, date: LocalDate): JSONObject? = s?.optJSONObject("days")?.optJSONObject(date.toString())

    fun tasks(d: JSONObject?): JSONArray = d?.optJSONArray("tasks") ?: JSONArray()

    fun firstOpenTitle(d: JSONObject?): String? {
        val t = tasks(d)
        for (i in 0 until t.length()) {
            val o = t.getJSONObject(i)
            if (!o.optBoolean("done")) return o.optString("title")
        }
        return if (t.length() > 0) t.getJSONObject(0).optString("title") else null
    }

    fun allDone(d: JSONObject?): Boolean {
        val t = tasks(d)
        if (t.length() == 0) return false
        for (i in 0 until t.length()) if (!t.getJSONObject(i).optBoolean("done")) return false
        return true
    }

    /** Unfinished tasks before [today] in the snapshot. */
    fun carriedCount(s: JSONObject?, today: LocalDate): Int {
        if (s == null || !s.optBoolean("carry", true)) return 0
        var n = 0
        for (i in 1..14) {
            val t = tasks(day(s, today.minusDays(i.toLong())))
            for (k in 0 until t.length()) if (!t.getJSONObject(k).optBoolean("done")) n++
        }
        return n
    }

    fun open(context: Context) = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
}


/** Widget colours per theme (General Academic tokens). */
private data class Pal(
    val bg: Int, val ink: Int, val muted: Int, val accent: Int, val ok: Int, val warn: Int,
    val track: Int, val dark: Boolean,
)

private fun c(hex: Long) = hex.toInt()

private val palettes = mapOf(
    "light" to Pal(R.drawable.w_bg_light, c(0xFF141414), c(0xFF6A665E), c(0xFFC4410C), c(0xFF2E7A4B), c(0xFF9A5B0A), c(0xFFE7E4DD), false),
    "ivory" to Pal(R.drawable.w_bg_ivory, c(0xFF1E1A15), c(0xFF655C4E), c(0xFFB4471B), c(0xFF2F6E3F), c(0xFF93530A), c(0xFFE1D8C6), false),
    "midnight" to Pal(R.drawable.w_bg_midnight, c(0xFFF1EEE8), c(0xFFA19C92), c(0xFFF0894A), c(0xFF6FCB91), c(0xFFE7B24E), c(0xFF2A2926), true),
    "plum" to Pal(R.drawable.w_bg_plum, c(0xFFF3ECF4), c(0xFFAC98B1), c(0xFFF4A27A), c(0xFF74CFA0), c(0xFFE9B656), c(0xFF37283F), true),
)

private fun pal(s: JSONObject?) = palettes[s?.optString("theme")] ?: palettes.getValue("midnight")

private fun RemoteViews.text(id: Int, color: Int) = setTextColor(id, color)

private fun RemoteViews.bar(id: Int, fill: Int, track: Int) {
    setColorStateList(id, "setProgressTintList", ColorStateList.valueOf(fill))
    setColorStateList(id, "setProgressBackgroundTintList", ColorStateList.valueOf(track))
}

private fun RemoteViews.tintImage(id: Int, color: Int) = setInt(id, "setColorFilter", color)

abstract class PlannerWidget : HomeWidgetProvider() {
    abstract val layout: Int
    abstract fun fill(context: Context, v: RemoteViews, s: JSONObject?, today: LocalDate)

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val s = Snap.load(widgetData)
        val today = LocalDate.now()
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, layout)
            v.setInt(R.id.root, "setBackgroundResource", pal(s).bg)
            try {
                fill(context, v, s, today)
            } catch (e: Exception) {
                // Keep the last good layout rather than crash the launcher.
            }
            v.setOnClickPendingIntent(R.id.root, Snap.open(context))
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}

class TodayWidget : PlannerWidget() {
    override val layout = R.layout.widget_today

    override fun fill(context: Context, v: RemoteViews, s: JSONObject?, today: LocalDate) {
        val p = pal(s)
        val d = Snap.day(s, today)
        val dow = today.dayOfWeek.value - 1
        v.setTextViewText(R.id.kicker, "BUGÜN · ${Snap.dayUpper[dow]} ${today.dayOfMonth}")
        v.text(R.id.kicker, p.accent)
        val title = Snap.firstOpenTitle(d) ?: d?.optString("note")?.takeIf { it.isNotEmpty() } ?: "Yalnızca minimum"
        v.setTextViewText(R.id.title, if (Snap.allDone(d)) "✓ $title" else title)
        v.text(R.id.title, p.ink)

        val carried = Snap.carriedCount(s, today)
        v.setViewVisibility(R.id.carried, if (carried > 0) View.VISIBLE else View.GONE)
        v.setTextViewText(R.id.carried, "+$carried kalan")
        v.text(R.id.carried, p.warn)

        val goals = d?.optJSONArray("goals") ?: JSONArray()
        val slots = arrayOf(
            intArrayOf(R.id.goal1, R.id.goal1_name, R.id.goal1_count, R.id.goal1_bar),
            intArrayOf(R.id.goal2, R.id.goal2_name, R.id.goal2_count, R.id.goal2_bar),
            intArrayOf(R.id.goal3, R.id.goal3_name, R.id.goal3_count, R.id.goal3_bar),
        )
        for ((i, slot) in slots.withIndex()) {
            if (i >= goals.length()) {
                v.setViewVisibility(slot[0], View.GONE)
                continue
            }
            val g = goals.getJSONObject(i)
            val target = g.optInt("target")
            val count = g.optInt("count")
            val met = count >= target
            v.setViewVisibility(slot[0], View.VISIBLE)
            v.setTextViewText(slot[1], g.optString("name"))
            v.text(slot[1], p.ink)
            v.setTextViewText(slot[2], "$count/$target")
            v.text(slot[2], if (met) p.ok else p.muted)
            val pct = if (target <= 0) 100 else (count * 100 / target).coerceIn(0, 100)
            v.setProgressBar(slot[3], 100, pct, false)
            v.bar(slot[3], if (met) p.ok else p.ink, p.track)
        }
        val reviewDone = d?.optBoolean("review") ?: false
        if (reviewDone) {
            v.setImageViewResource(R.id.review_box, if (p.dark) R.drawable.w_box_on_dark else R.drawable.w_box_on_light)
            v.setInt(R.id.review_box, "setColorFilter", 0)
        } else {
            v.setImageViewResource(R.id.review_box, R.drawable.w_box)
            v.tintImage(R.id.review_box, p.muted)
        }
        v.setTextViewText(R.id.review_label, "${s?.optInt("reviewMinutes", 20) ?: 20} dk")
        v.text(R.id.review_label, p.ink)
    }
}

class CountdownWidget : PlannerWidget() {
    override val layout = R.layout.widget_countdown

    override fun fill(context: Context, v: RemoteViews, s: JSONObject?, today: LocalDate) {
        val p = pal(s)
        v.text(R.id.kicker, p.accent)
        v.text(R.id.days, p.ink)
        v.text(R.id.unit, p.ink)
        v.text(R.id.title, p.ink)
        v.text(R.id.label, p.muted)
        val list = s?.optJSONArray("deadlines") ?: JSONArray()
        var best: JSONObject? = null
        var bestStart: LocalDate? = null
        for (i in 0 until list.length()) {
            val o = list.getJSONObject(i)
            val start = runCatching { LocalDate.parse(o.optString("start")) }.getOrNull() ?: continue
            val end = runCatching { LocalDate.parse(o.optString("end")) }.getOrNull() ?: start
            if (end.isBefore(today)) continue
            if (bestStart == null || start.isBefore(bestStart)) {
                best = o
                bestStart = start
            }
        }
        if (best == null || bestStart == null) {
            v.setTextViewText(R.id.days, "–")
            v.setTextViewText(R.id.unit, "")
            v.setTextViewText(R.id.title, "Takvim boş")
            v.setTextViewText(R.id.label, "")
            return
        }
        val n = ChronoUnit.DAYS.between(today, bestStart)
        if (n > 0) {
            v.setTextViewText(R.id.days, n.toString())
            v.setTextViewText(R.id.unit, "gün")
        } else {
            v.setTextViewText(R.id.days, "Bu hafta")
            v.setTextViewText(R.id.unit, "")
        }
        v.setTextViewText(R.id.title, best.optString("title"))
        v.setTextViewText(R.id.label, best.optString("label"))
    }
}

class TytWidget : PlannerWidget() {
    override val layout = R.layout.widget_tyt

    override fun fill(context: Context, v: RemoteViews, s: JSONObject?, today: LocalDate) {
        fun sums(d: JSONObject?): Pair<Int, Int> {
            val g = d?.optJSONArray("goals") ?: return 0 to 0
            var c = 0
            var t = 0
            for (i in 0 until g.length()) {
                c += g.getJSONObject(i).optInt("count")
                t += g.getJSONObject(i).optInt("target")
            }
            return c to t
        }
        val p = pal(s)
        v.text(R.id.kicker, p.accent)
        v.text(R.id.count, p.ink)
        v.text(R.id.target, p.muted)
        v.text(R.id.week, p.muted)
        v.bar(R.id.ring, p.accent, p.track)
        val (c, t) = sums(Snap.day(s, today))
        v.setTextViewText(R.id.count, c.toString())
        v.setTextViewText(R.id.target, "/ $t\nsoru")
        v.setProgressBar(R.id.ring, 100, if (t <= 0) 0 else (c * 100 / t).coerceIn(0, 100), false)
        val monday = today.with(DayOfWeek.MONDAY)
        var wc = 0
        var wt = 0
        for (i in 0..6) {
            val (a, b) = sums(Snap.day(s, monday.plusDays(i.toLong())))
            wc += a
            wt += b
        }
        v.setTextViewText(R.id.week, "Hafta $wc / $wt")
    }
}

class WeekWidget : PlannerWidget() {
    override val layout = R.layout.widget_week

    override fun fill(context: Context, v: RemoteViews, s: JSONObject?, today: LocalDate) {
        val p = pal(s)
        val labels = intArrayOf(R.id.d0, R.id.d1, R.id.d2, R.id.d3, R.id.d4, R.id.d5, R.id.d6)
        val dots = intArrayOf(R.id.dot0, R.id.dot1, R.id.dot2, R.id.dot3, R.id.dot4, R.id.dot5, R.id.dot6)
        val monday = today.with(DayOfWeek.MONDAY)
        for (i in 0..6) {
            val date = monday.plusDays(i.toLong())
            val d = Snap.day(s, date)
            val hasTasks = Snap.tasks(d).length() > 0
            val done = if (hasTasks) Snap.allDone(d) else (d?.optBoolean("minMet") ?: false)
            val (res, color) = when {
                done && !date.isAfter(today) -> R.drawable.w_dot to p.ok
                date == today -> R.drawable.w_dot to p.accent
                date.isBefore(today) && hasTasks -> R.drawable.w_dot to p.warn
                !hasTasks -> R.drawable.w_dot to p.track
                else -> R.drawable.w_dot_ring to p.muted
            }
            v.setTextViewText(labels[i], Snap.dayShort[i])
            v.text(labels[i], if (date == today) p.accent else p.muted)
            v.setImageViewResource(dots[i], res)
            v.tintImage(dots[i], color)
        }
    }
}

class NextWidget : PlannerWidget() {
    override val layout = R.layout.widget_next

    override fun fill(context: Context, v: RemoteViews, s: JSONObject?, today: LocalDate) {
        val p = pal(s)
        v.text(R.id.star, p.accent)
        v.text(R.id.kicker, p.accent)
        v.text(R.id.title, p.ink)
        val tomorrow = today.plusDays(1)
        val d = Snap.day(s, tomorrow)
        val dow = tomorrow.dayOfWeek.value - 1
        v.setTextViewText(R.id.kicker, "YARIN · ${Snap.dayUpper[dow]} ${tomorrow.dayOfMonth}")
        val title = Snap.firstOpenTitle(d) ?: d?.optString("note")?.takeIf { it.isNotEmpty() } ?: "Yalnızca minimum"
        v.setTextViewText(R.id.title, title)
    }
}
