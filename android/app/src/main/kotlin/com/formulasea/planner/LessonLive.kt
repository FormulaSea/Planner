package com.formulasea.planner

import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.text.TextPaint
import android.text.TextUtils
import android.view.View
import org.json.JSONObject
import java.util.Calendar

/**
 * The school day as a Live Update (Android 16), which One UI 8 shows in the
 * Now Bar on the lock screen: the current lesson with a countdown to its end,
 * or the next lesson during a break. Tapping it opens the timetable over the
 * lock screen. Flutter sends the timetable through the "planner/lessons" channel.
 */
object LessonLive {
    private const val PREFS = "planner_lessons"
    private const val CHANNEL = "lessons_live"
    private const val NOTE_ID = 7301
    private const val REQ_TICK = 7302

    data class Slot(val period: Int, val name: String, val start: Int, val end: Int)

    // ------------------------------------------------------------- storage

    fun save(ctx: Context, json: String?, enabled: Boolean) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("json", json ?: "")
            .putBoolean("enabled", enabled)
            .apply()
        refresh(ctx)
    }

    private fun enabled(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean("enabled", false)

    private fun json(ctx: Context): JSONObject? {
        val s = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("json", "") ?: ""
        return if (s.isBlank()) null else try { JSONObject(s) } catch (e: Exception) { null }
    }

    private fun minutes(hhmm: String): Int? {
        val p = hhmm.trim().split(":")
        if (p.size != 2) return null
        val h = p[0].toIntOrNull() ?: return null
        val m = p[1].toIntOrNull() ?: return null
        return h * 60 + m
    }

    /** Lessons of one weekday (1 = Monday) with their bell times. */
    fun day(ctx: Context, weekday: Int): List<Slot> {
        val j = json(ctx) ?: return emptyList()
        val names = j.optJSONObject("days")?.optJSONArray("$weekday") ?: return emptyList()
        val bellsObj = j.optJSONObject("bells") ?: return emptyList()
        val bells = bellsObj.optJSONArray("$weekday") ?: bellsObj.optJSONArray("default") ?: return emptyList()
        val out = mutableListOf<Slot>()
        for (i in 0 until names.length()) {
            val name = names.optString(i, "").trim()
            if (name.isEmpty() || name == "-") continue
            val b = bells.optJSONArray(i) ?: continue
            val s = minutes(b.optString(0, "")) ?: continue
            val e = minutes(b.optString(1, "")) ?: continue
            out.add(Slot(i + 1, name, s, e))
        }
        return out
    }

    // ------------------------------------------------------------- state

    private sealed class State {
        object None : State()
        data class Before(val next: Slot) : State()
        data class InLesson(val now: Slot, val next: Slot?) : State()
        data class Break(val next: Slot, val prevEnd: Int) : State()
    }

    private fun state(slots: List<Slot>, nowMin: Int): State {
        if (slots.isEmpty()) return State.None
        val first = slots.first()
        if (nowMin < first.start - 50) return State.None // too early: nothing on the lock screen yet
        if (nowMin < first.start) return State.Before(first)
        for ((i, s) in slots.withIndex()) {
            if (nowMin in s.start until s.end) return State.InLesson(s, slots.getOrNull(i + 1))
            val next = slots.getOrNull(i + 1)
            if (next != null && nowMin >= s.end && nowMin < next.start) return State.Break(next, s.end)
        }
        return State.None
    }

    private fun hm(m: Int) = String.format("%02d:%02d", m / 60, m % 60)

    // ------------------------------------------------------------- notification

    fun refresh(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        val cal = Calendar.getInstance()
        val weekday = ((cal.get(Calendar.DAY_OF_WEEK) + 5) % 7) + 1 // Mon = 1
        val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val slots = if (enabled(ctx)) day(ctx, weekday) else emptyList()
        val st = state(slots, nowMin)
        if (st is State.None) {
            nm.cancel(NOTE_ID)
        } else {
            nm.notify(NOTE_ID, build(ctx, st, slots, cal))
        }
        schedule(ctx, slots, nowMin, cal)
    }

    private fun ensureChannel(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CHANNEL) != null) return
        val ch = NotificationChannel(CHANNEL, "Ders akışı", NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = "Şu anki ders ve kalan süre (kilit ekranı, Now Bar)"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        nm.createNotificationChannel(ch)
    }

    private fun atMinute(cal: Calendar, m: Int): Long {
        val c = cal.clone() as Calendar
        c.set(Calendar.HOUR_OF_DAY, m / 60)
        c.set(Calendar.MINUTE, m % 60)
        c.set(Calendar.SECOND, 0)
        c.set(Calendar.MILLISECOND, 0)
        return c.timeInMillis
    }

    private fun short(name: String): String = if (name.length <= 9) name else name.take(8).trimEnd() + "."

    private fun build(ctx: Context, st: State, slots: List<Slot>, cal: Calendar): Notification {
        ensureChannel(ctx)
        val open = PendingIntent.getActivity(
            ctx, 1, Intent(ctx, TimetableActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val (title, text, target, chip) = when (st) {
            is State.Before -> Quad("Birazdan: ${st.next.name}", "${st.next.period}. ders · ${hm(st.next.start)}", st.next.start, hm(st.next.start))
            is State.InLesson -> Quad(
                st.now.name,
                (st.next?.let { "Sonra: ${it.name} · " } ?: "Son ders · ") + "bitiş ${hm(st.now.end)}",
                st.now.end,
                short(st.now.name),
            )
            is State.Break -> Quad(if (st.next.start - st.prevEnd >= 30) "Öğle arası" else "Teneffüs", "Sıradaki: ${st.next.name} · ${hm(st.next.start)}", st.next.start, short(st.next.name))
            State.None -> Quad("", "", 0, "")
        }
        val b = Notification.Builder(ctx, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(true)
            .setWhen(atMinute(cal, target))
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(open)
            .addAction(Notification.Action.Builder(null, "Programı aç", open).build())

        if (Build.VERSION.SDK_INT >= 36) {
            // Live Update: progress through the school day, one segment per lesson or break.
            val dayStart = slots.first().start
            val dayEnd = slots.last().end
            val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
            val style = Notification.ProgressStyle().setStyledByProgress(false)
            var t = dayStart
            for (s in slots) {
                if (s.start > t) style.addProgressSegment(Notification.ProgressStyle.Segment(s.start - t).setColor(Color.parseColor("#9A8FA0")))
                style.addProgressSegment(Notification.ProgressStyle.Segment(s.end - s.start).setColor(Color.parseColor("#F4A27A")))
                t = s.end
            }
            style.setProgress((nowMin - dayStart).coerceIn(0, dayEnd - dayStart))
            b.setStyle(style)
            // Notification.EXTRA_REQUEST_PROMOTED_ONGOING (the setter is newer than SDK 36's stubs).
            b.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
            b.setShortCriticalText(chip)
        }
        return b.build()
    }

    /**
     * A 5-minute sample Live Update, so the system lists Planner among the apps
     * with live notifications (One UI shows an app there only after it posted one).
     */
    fun test(ctx: Context) {
        ensureChannel(ctx)
        val cal = Calendar.getInstance()
        val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val today = ((cal.get(Calendar.DAY_OF_WEEK) + 5) % 7) + 1
        val slots = day(ctx, today).ifEmpty { day(ctx, 1) }
        val name = slots.firstOrNull { it.end > nowMin }?.name ?: slots.firstOrNull()?.name ?: "Matematik"
        val demo = Slot(1, name, nowMin, nowMin + 5)
        val n = build(ctx, State.InLesson(demo, null), listOf(demo), cal)
        val b = Notification.Builder.recoverBuilder(ctx, n)
            .setContentTitle("Deneme · $name")
            .setContentText("Planner ders akışı böyle görünecek · 5 dk")
            .setTimeoutAfter(5 * 60_000L)
        ctx.getSystemService(NotificationManager::class.java).notify(NOTE_ID, b.build())
    }

    fun openPromotionSettings(ctx: Context) {
        val tries = listOf(
            Intent("android.settings.APP_NOTIFICATION_PROMOTION_SETTINGS"),
            Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS),
        )
        for (i in tries) {
            i.putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, ctx.packageName)
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                ctx.startActivity(i)
                return
            } catch (e: Exception) {
            }
        }
    }

    private data class Quad(val a: String, val b: String, val c: Int, val d: String)

    /** Wakes up at the next bell (or at 50 minutes before the first lesson, or tomorrow). */
    private fun schedule(ctx: Context, slots: List<Slot>, nowMin: Int, cal: Calendar) {
        val am = ctx.getSystemService(AlarmManager::class.java)
        val pi = PendingIntent.getBroadcast(
            ctx, REQ_TICK, Intent(ctx, LessonReceiver::class.java).setAction("com.formulasea.planner.LESSON_TICK"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        am.cancel(pi)
        if (!enabled(ctx)) return
        val marks = slots.flatMap { listOf(it.start, it.end) }.toMutableList()
        if (slots.isNotEmpty()) marks.add(slots.first().start - 50)
        val next = marks.filter { it > nowMin }.minOrNull()
        val at = if (next != null) {
            atMinute(cal, next)
        } else {
            // Tomorrow 05:00; refresh then works out that day's first wake-up.
            val c = cal.clone() as Calendar
            c.add(Calendar.DAY_OF_YEAR, 1)
            atMinute(c, 5 * 60)
        }
        if (am.canScheduleExactAlarms()) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        } else {
            am.setWindow(AlarmManager.RTC_WAKEUP, at, 60_000, pi)
        }
    }
}

class LessonReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        LessonLive.refresh(context)
    }
}

/** Today's (or any day's) timetable, shown over the lock screen without unlocking. */
class TimetableActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setShowWhenLocked(true)
        setContentView(TimetableView(this))
    }
}

private class TimetableView(ctx: Context) : View(ctx) {
    private val days = (1..5).map { LessonLive.day(ctx, it) }
    private val dayNames = listOf("Pzt", "Sal", "Çar", "Per", "Cum")
    private val today = Calendar.getInstance().let { ((it.get(Calendar.DAY_OF_WEEK) + 5) % 7) + 1 }
    private val nowMin = Calendar.getInstance().let { it.get(Calendar.HOUR_OF_DAY) * 60 + it.get(Calendar.MINUTE) }
    private val dp = resources.displayMetrics.density

    private val bg = Color.parseColor("#1E1622")
    private val ink = Color.parseColor("#F3ECF4")
    private val muted = Color.parseColor("#AC98B1")
    private val accent = Color.parseColor("#F4A27A")
    private val cell = Color.parseColor("#37283F")
    private val cellToday = Color.parseColor("#4A3354")

    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val text = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { color = ink; textSize = 12.5f * dp }
    private val head = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        color = muted; textSize = 12f * dp; typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
    }
    private val title = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        color = ink; textSize = 24f * dp; typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }

    init {
        setOnClickListener { (context as? Activity)?.finish() }
    }

    override fun onDraw(c: Canvas) {
        c.drawColor(bg)
        val pad = 16 * dp
        val top = 64 * dp
        c.drawText("Ders programı", pad, top - 20 * dp, title)
        val rows = days.maxOfOrNull { d -> d.maxOfOrNull { it.period } ?: 0 } ?: 0
        if (rows == 0) {
            c.drawText("Program henüz girilmedi.", pad, top + 20 * dp, text)
            return
        }
        val labelW = 26 * dp
        val colW = (width - pad * 2 - labelW) / 5f
        val headH = 26 * dp
        val rowH = ((height - top - headH - pad * 2) / rows).coerceAtMost(64 * dp)
        for (d in 0 until 5) {
            val x = pad + labelW + d * colW
            head.color = if (d + 1 == today) accent else muted
            c.drawText(dayNames[d], x + 6 * dp, top + 16 * dp, head)
        }
        head.color = muted
        val r = RectF()
        for (p in 1..rows) {
            val y = top + headH + (p - 1) * rowH
            c.drawText("$p", pad, y + rowH / 2 + 4 * dp, head)
            for (d in 0 until 5) {
                val slot = days[d].firstOrNull { it.period == p }
                val x = pad + labelW + d * colW
                r.set(x + 2 * dp, y + 2 * dp, x + colW - 2 * dp, y + rowH - 2 * dp)
                val isNow = d + 1 == today && slot != null && nowMin in slot.start until slot.end
                fill.color = when {
                    isNow -> accent
                    d + 1 == today -> cellToday
                    else -> cell
                }
                c.drawRoundRect(r, 7 * dp, 7 * dp, fill)
                if (slot != null) {
                    text.color = if (isNow) bg else ink
                    val label = TextUtils.ellipsize(slot.name, text, r.width() - 10 * dp, TextUtils.TruncateAt.END).toString()
                    c.drawText(label, r.left + 5 * dp, r.centerY() + 4 * dp, text)
                }
            }
        }
        c.drawText("Kapatmak için dokun", pad, height - pad, head)
    }
}
