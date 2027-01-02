package com.formulasea.planner

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import java.time.LocalDate
import java.time.ZoneId

/**
 * One card through the day as a Live Update (Android 16), which One UI shows in the
 * Now Bar: the lesson with its countdown, and in the evening the task of the day, then
 * what is left of the minimum, then "Bugün bitti" for five minutes.
 */
object NowBar {
    private const val PREFS = "planner_nowbar"
    private const val LESSONS = "lessons_live"
    private const val EVENING = "evening_live"
    private const val REQ_TICK = 7302
    private const val DONE_FOR = 5 * 60_000L

    private const val ACC = 0xFFF4A27A.toInt()
    private const val OK = 0xFF74CFA0.toInt()
    private const val REST = 0xFF43454F.toInt()
    private const val PAST = 0xFF7A5A4A.toInt()

    private val ids = mapOf("lesson" to 7301, "task" to 7311, "min" to 7312, "done" to 7313)

    private class Act(val label: String, val intent: PendingIntent)

    private class Card(
        val kind: String,
        val tag: String, // swiping the card away hides it until this changes
        val icon: Int,
        val title: String,
        val text: String,
        val segments: List<Int>,
        val position: Float, // in segments
        val lit: Boolean,
        val open: PendingIntent,
        val until: Long? = null,
        val chip: String? = null,
        val color: Int = ACC,
        val actions: List<Act> = emptyList(),
        val timeout: Long? = null,
    )

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun at(d: LocalDate, minutes: Int): Long =
        d.atTime(minutes / 60, minutes % 60).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()

    // ------------------------------------------------------------- what to show

    fun refresh(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        val today = LocalDate.now()
        val now = nowMinutes()
        val plan = Plan.load(ctx)
        val slots = Timetable.day(ctx, today.dayOfWeek.value)
        noteDone(ctx, plan, today)
        val card = (if (Timetable.onLockScreen(ctx)) lesson(ctx, slots, today, now) else null)
            ?: (if (plan?.nowBar == true) evening(ctx, plan, today, now) else null)
        for ((kind, id) in ids) if (kind != card?.kind) nm.cancel(id)
        if (card != null) {
            if (prefs(ctx).getString("gone_${card.kind}", null) == card.tag) nm.cancel(ids.getValue(card.kind))
            else nm.notify(ids.getValue(card.kind), build(ctx, card))
        }
        schedule(ctx, plan, slots, today, now)
    }

    private fun lesson(ctx: Context, slots: List<Lesson>, today: LocalDate, now: Int): Card? {
        val first = slots.firstOrNull() ?: return null
        if (now < first.start - 50 || now >= slots.last().end) return null
        val page = PendingIntent.getActivity(
            ctx, 1, Intent(ctx, TimetableActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val acts = listOf(Act("Programı aç", page))
        val i = slots.indexOfFirst { now < it.end }
        val s = slots[i]
        if (now >= s.start) {
            val next = slots.getOrNull(i + 1)
            return Card(
                "lesson", "$today ${s.period}", subjectIcon(s.key), s.name,
                "${s.period}. ders, " + (next?.let { "sonra ${it.name} ${Tr.hm(it.start)}" } ?: "son ders"),
                List(slots.size) { if (it < i) PAST else if (it == i) ACC else REST },
                i + (now - s.start) / (s.end - s.start).toFloat(), true, page, until = at(today, s.end), actions = acts,
            )
        }
        if (i == 0) {
            return Card(
                "lesson", "$today sabah", subjectIcon(s.key), s.name, "${s.period}. ders ${Tr.locative(s.start)}, bugün ${slots.size} ders",
                List(slots.size) { REST }, 0f, false, page, until = at(today, s.start), actions = acts,
            )
        }
        return Card(
            "lesson", "$today ara ${s.period}", subjectIcon(s.key),
            if (s.start - slots[i - 1].end >= 30) "Öğle arası" else "Teneffüs", "Sonra ${s.name}, ${Tr.hm(s.start)}",
            List(slots.size) { if (it < i) PAST else REST }, i.toFloat(), true, page, until = at(today, s.start), actions = acts,
        )
    }

    /** Remembers when today was finished, for the last card. */
    private fun noteDone(ctx: Context, plan: Plan?, today: LocalDate) {
        val p = prefs(ctx)
        if (plan == null || !plan.lit(today) || p.getString("doneDay", null) == "$today") return
        p.edit().putString("doneDay", "$today").putLong("doneAt", System.currentTimeMillis()).apply()
    }

    private fun evening(ctx: Context, plan: Plan, today: LocalDate, now: Int): Card? {
        val app = PendingIntent.getActivity(
            ctx, 2, Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val tasks = plan.tasks(today)
        val mins = plan.minimum(today)
        if (plan.lit(today)) {
            val left = prefs(ctx).getLong("doneAt", 0) + DONE_FOR - System.currentTimeMillis()
            if (prefs(ctx).getString("doneDay", null) != "$today" || left <= 0) return null
            val n = tasks.size
            return Card(
                "done", "$today", R.drawable.ic_s_check, "Bugün bitti",
                if (n == 0) "Minimum tamam" else if (n == 1) "Günün işi de, minimum da tamam" else "${Tr.count(n)} iş de, minimum da tamam",
                List(n + mins.size) { OK }, (n + mins.size).toFloat(), true, app, chip = "Bitti", color = OK, timeout = left,
            )
        }
        val left = mins.filter { !it.done }
        if (plan.minimumOn && now >= plan.minimumTime && left.isNotEmpty() && prefs(ctx).getString("gone_min", null) != "$today") {
            val m = left.first()
            val doneN = mins.size - left.size
            val goal = m.kind == "goal"
            return Card(
                "min", "$today", R.drawable.ic_s_target, if (goal) "${m.name} ${m.count} / ${m.target}" else m.name,
                "Minimumdan ${left.size} şey kaldı",
                List(mins.size) { if (it < doneN) OK else if (it == doneN) ACC else REST },
                doneN + (if (goal && m.target > 0) (m.count / m.target.toFloat()).coerceAtMost(1f) else 0f), false, app,
                chip = if (goal) "${m.count}/${m.target}" else "$doneN/${mins.size}",
                actions = if (goal) listOf(5, 10).map { Act("+$it", tap(ctx, "count", today, m.name, it)) }
                else listOf(Act("Bitti", tap(ctx, m.kind, today, m.name, 0))),
            )
        }
        val open = tasks.filter { !it.done }
        if (now < plan.taskTime(today) || open.isEmpty()) return null
        val t = open.first()
        val doneN = tasks.size - open.size
        val word = t.title.split(" ").first().trim(':', ',', '.', '·')
        return Card(
            "task", "$today", subjectIcon(t.key), t.title,
            (if (doneN == 0) "Günün işi" else "Sıradaki iş") + (open.getOrNull(1)?.let { ", sonra ${it.short}" } ?: ""),
            List(tasks.size) { if (it < doneN) OK else REST }, doneN.toFloat(), false, app,
            chip = if (word.length in 2..7) word else "$doneN/${tasks.size}",
            actions = listOf(Act("Bitti", tap(ctx, "done", today, t.id, 0)), Act("Yarına at", tap(ctx, "tomorrow", today, t.id, 0))),
        )
    }

    /** A button that changes the plan without opening the app. */
    fun tap(ctx: Context, type: String, date: LocalDate, id: String, n: Int): PendingIntent = PendingIntent.getBroadcast(
        ctx, 0,
        Intent(ctx, ActionReceiver::class.java).setAction(ActionReceiver.TAP)
            // The address keeps the buttons of different tasks apart.
            .setData(Uri.Builder().scheme("planner").authority(type).appendPath("$date").appendPath(id).appendPath("$n").build()),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    fun swiped(ctx: Context, kind: String, tag: String) {
        prefs(ctx).edit().putString("gone_$kind", tag).apply()
        refresh(ctx)
    }

    // ------------------------------------------------------------- notification

    private fun channels(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(LESSONS, "Ders akışı", NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = "Şu anki ders ve kalan süre (kilit ekranı, Now Bar)"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        })
        nm.createNotificationChannel(NotificationChannel(EVENING, "Günün işi ve minimum", NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = "Akşam Now Bar’da duran kart; bitince kendisi kalkar"
            setShowBadge(false)
        })
    }

    private fun build(ctx: Context, c: Card): Notification {
        channels(ctx)
        val gone = PendingIntent.getBroadcast(
            ctx, 0,
            Intent(ctx, ActionReceiver::class.java).setAction(ActionReceiver.GONE)
                .setData(Uri.Builder().scheme("planner").authority("gone").appendPath(c.kind).appendPath(c.tag).build()),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val b = Notification.Builder(ctx, if (c.kind == "lesson" || c.kind == "done") LESSONS else EVENING)
            .setSmallIcon(c.icon)
            .setColor(c.color)
            .setContentTitle(c.title)
            .setContentText(c.text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(c.open)
            .setDeleteIntent(gone)
        if (c.until != null) b.setShowWhen(true).setWhen(c.until).setUsesChronometer(true).setChronometerCountDown(true)
        else b.setShowWhen(false)
        for (a in c.actions) b.addAction(Notification.Action.Builder(null as Icon?, a.label, a.intent).build())
        if (c.timeout != null) b.setTimeoutAfter(c.timeout)
        if (Build.VERSION.SDK_INT >= 36) {
            val style = Notification.ProgressStyle().setStyledByProgress(false)
            for (s in c.segments) style.addProgressSegment(Notification.ProgressStyle.Segment(100).setColor(s))
            style.setProgress((c.position * 100).toInt().coerceIn(0, c.segments.size * 100))
            style.setProgressTrackerIcon(Icon.createWithResource(ctx, if (c.lit) R.drawable.lantern_lit_mark else R.drawable.lantern_dim_mark))
            b.setStyle(style)
            // Notification.EXTRA_REQUEST_PROMOTED_ONGOING (the setter is newer than SDK 36's stubs).
            b.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
            // Without a text of its own the chip counts down by itself.
            if (c.chip != null) b.setShortCriticalText(c.chip)
        }
        return b.build()
    }

    /**
     * A 5-minute sample, so the system lists Planner among the apps with live
     * notifications (One UI shows an app there only after it posted one).
     */
    fun test(ctx: Context) {
        val today = LocalDate.now()
        val now = nowMinutes()
        val slots = Timetable.day(ctx, today.dayOfWeek.value).ifEmpty { Timetable.day(ctx, 1) }
        val s = slots.firstOrNull { it.end > now } ?: slots.firstOrNull() ?: Lesson(1, "Matematik", "mat", 0, 0)
        val page = PendingIntent.getActivity(ctx, 1, Intent(ctx, TimetableActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE)
        ctx.getSystemService(NotificationManager::class.java).notify(
            ids.getValue("lesson"),
            build(ctx, Card("lesson", "deneme", subjectIcon(s.key), s.name, "Deneme kartı, 5 dakika durur", List(9) { if (it < 2) PAST else if (it == 2) ACC else REST },
                2.2f, true, page, until = System.currentTimeMillis() + 5 * 60_000L, actions = listOf(Act("Programı aç", page)), timeout = 5 * 60_000L)),
        )
    }

    fun openSettings(ctx: Context) {
        val actions = Remote.strings(ctx, "promotionSettings", listOf("android.settings.MANAGE_APP_PROMOTED_NOTIFICATIONS", "android.settings.APP_NOTIFICATION_PROMOTION_SETTINGS"))
        for (action in actions + Settings.ACTION_APP_NOTIFICATION_SETTINGS) {
            try {
                ctx.startActivity(Intent(action).putExtra(Settings.EXTRA_APP_PACKAGE, ctx.packageName).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return
            } catch (e: Exception) {
                // Not on this version: try the next one.
            }
        }
    }

    // ------------------------------------------------------------- waking up

    /** Wakes up at the next moment the card or a widget changes. */
    private fun schedule(ctx: Context, plan: Plan?, slots: List<Lesson>, today: LocalDate, now: Int) {
        val am = ctx.getSystemService(AlarmManager::class.java)
        val pi = PendingIntent.getBroadcast(
            ctx, REQ_TICK, Intent(ctx, LessonReceiver::class.java).setAction("com.formulasea.planner.LESSON_TICK"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        am.cancel(pi)
        if (plan == null && !Timetable.onLockScreen(ctx)) return
        val marks = mutableListOf<Int>()
        for (s in slots) {
            marks.add(s.start)
            marks.add(s.end)
            // The lantern moves along during the lesson.
            if (Timetable.onLockScreen(ctx)) for (m in s.start + 10 until s.end step 10) marks.add(m)
        }
        if (slots.isNotEmpty()) marks.add(slots.first().start - 50)
        // Wake every three hours as well, so Remote can look for a new timetable.
        marks.add((now / 180 + 1) * 180)
        if (plan?.nowBar == true) {
            marks.add(plan.taskTime(today))
            if (plan.minimumOn) marks.add(plan.minimumTime)
        }
        val next = marks.filter { it > now && it < 24 * 60 }.minOrNull()
        val at = if (next != null) at(today, next) else at(today.plusDays(1), 0)
        if (am.canScheduleExactAlarms()) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        else am.setWindow(AlarmManager.RTC_WAKEUP, at, 60_000, pi)
    }
}

/** Bells, midnight, a restart of the phone and an update of the app. */
class LessonReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) UpdateInstaller.finished(context)
        Widgets.update(context)
        NowBar.refresh(context)
        // Then, off the main thread, look for a new timetable or config in the repo.
        val done = goAsync()
        val ctx = context.applicationContext
        Thread {
            try {
                val force = intent.action != "com.formulasea.planner.LESSON_TICK"
                if (Remote.pull(ctx, force)) {
                    Widgets.update(ctx)
                    NowBar.refresh(ctx)
                }
            } finally {
                done.finish()
            }
        }.start()
    }
}

/** Buttons on the Now Bar card and on the widgets. */
class ActionReceiver : BroadcastReceiver() {
    companion object {
        const val TAP = "com.formulasea.planner.TAP"
        const val GONE = "com.formulasea.planner.GONE"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val path = intent.data?.pathSegments ?: return
        when (intent.action) {
            GONE -> if (path.size == 2) NowBar.swiped(context, path[0], path[1])
            TAP -> if (path.size == 3) {
                Plan.act(context, intent.data!!.authority ?: return, path[0], path[1], path[2].toIntOrNull() ?: 0)
                Widgets.update(context)
                NowBar.refresh(context)
                MainActivity.tapped()
            }
        }
    }
}
