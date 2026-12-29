package com.formulasea.planner

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.ChronoUnit

object Widgets {
    /** Redraws every widget on the home screen. */
    fun update(ctx: Context) {
        val m = AppWidgetManager.getInstance(ctx) ?: return
        for (w in listOf(TodayWidget(), CountdownWidget(), TytWidget(), WeekWidget(), NextWidget())) {
            val ids = m.getAppWidgetIds(ComponentName(ctx, w.javaClass))
            if (ids.isNotEmpty()) w.draw(ctx, m, ids)
        }
    }
}

private fun RemoteViews.say(id: Int, text: String, color: Int) {
    setTextViewText(id, text)
    setTextColor(id, color)
}

private fun RemoteViews.show(id: Int, on: Boolean) = setViewVisibility(id, if (on) View.VISIBLE else View.GONE)

private fun RemoteViews.icon(id: Int, res: Int, color: Int) {
    setImageViewResource(id, res)
    setColorStateList(id, "setImageTintList", ColorStateList.valueOf(color))
}

/** Every widget reads the saved plan and picks "today" by itself, so it stays right after midnight. */
abstract class PlannerWidget : HomeWidgetProvider() {
    abstract val layout: Int
    abstract fun fill(ctx: Context, v: RemoteViews, plan: Plan?, p: Pal, today: LocalDate)
    open fun background(p: Pal) = p.card

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) =
        draw(context, appWidgetManager, appWidgetIds)

    fun draw(ctx: Context, m: AppWidgetManager, ids: IntArray) {
        try {
            m.updateAppWidget(ids, views(ctx))
        } catch (e: Exception) {
            // Keep the last good drawing rather than crash.
        }
    }

    fun views(ctx: Context): RemoteViews {
        val plan = Plan.load(ctx)
        val p = Pal.of(plan)
        val v = RemoteViews(ctx.packageName, layout)
        v.setInt(R.id.root, "setBackgroundResource", background(p))
        v.setOnClickPendingIntent(R.id.root, HomeWidgetLaunchIntent.getActivity(ctx, MainActivity::class.java))
        fill(ctx, v, plan, p, LocalDate.now())
        return v
    }
}

class TodayWidget : PlannerWidget() {
    override val layout = R.layout.widget_today

    override fun fill(ctx: Context, v: RemoteViews, plan: Plan?, p: Pal, today: LocalDate) {
        val tasks = plan?.tasks(today) ?: emptyList()
        val mins = plan?.minimum(today) ?: emptyList()
        val open = tasks.filter { !it.done }
        val first = open.firstOrNull()
        val finished = plan?.lit(today) == true
        val carried = plan?.carried(today) ?: 0

        v.say(R.id.kicker, if (first != null) "Günün işi" else "${dayLong[today.dayOfWeek.value - 1]} ${today.dayOfMonth}", p.accent)
        v.show(R.id.carried, carried > 0)
        v.say(R.id.carried, "dünden $carried iş", p.warn)
        v.say(
            R.id.title,
            when {
                first != null -> first.title
                finished -> "Bugün bitti"
                tasks.isNotEmpty() -> "İşler bitti, minimum kaldı"
                else -> "Bugün yalnızca minimum"
            },
            p.ink,
        )
        val next = open.getOrNull(1)
        v.show(R.id.row1, next != null)
        if (next != null) {
            v.icon(R.id.icon1, subjectIcon(next.key), p.tone(next.key))
            v.say(R.id.text1, next.title, p.ink2)
        }
        v.show(R.id.row2, mins.isNotEmpty())
        val met = mins.count { it.done }
        val all = met == mins.size
        v.icon(R.id.icon2, if (all) R.drawable.ic_s_check else R.drawable.ic_s_target, if (all) p.ok else p.sl)
        v.say(R.id.text2, if (all) "Minimum tamam" else "Minimum $met / ${mins.size}", if (all) p.ok else p.ink2)

        v.show(R.id.done, first != null)
        if (first != null) {
            v.setColorStateList(R.id.done, "setBackgroundTintList", ColorStateList.valueOf(p.ink))
            v.setTextColor(R.id.done, p.onInk)
            v.setOnClickPendingIntent(R.id.done, NowBar.tap(ctx, "done", today, first.id, 0))
        }
        val art = first?.art?.takeIf { it.isNotEmpty() } ?: "lantern"
        // The topic drawings are upright, with the object in the upper half.
        val pic = if ('-' in art) Art.picture(ctx, art, 118, 176, 1.4f, .24f) else Art.picture(ctx, art, 118, 176)
        if (pic != null) v.setImageViewBitmap(R.id.art, pic)
    }
}

class CountdownWidget : PlannerWidget() {
    override val layout = R.layout.widget_countdown
    override fun background(p: Pal) = R.drawable.w_bg_night

    override fun fill(ctx: Context, v: RemoteViews, plan: Plan?, p: Pal, today: LocalDate) {
        fun left(n: Long) = if (n <= 0) "Bugün" else if (n == 1L) "Yarın" else "$n gün"
        val exam = plan?.nextExam(today)
        val due = plan?.nextDeadline(today)
        val art: String
        if (exam != null) {
            v.setTextViewText(R.id.days, left(ChronoUnit.DAYS.between(today, exam.date)))
            v.setTextViewText(R.id.title, exam.name)
            art = exam.art
        } else if (due != null) {
            v.setTextViewText(R.id.days, if (due.second.isBefore(today)) "Bu hafta" else left(ChronoUnit.DAYS.between(today, due.second)))
            v.setTextViewText(R.id.title, due.first)
            art = "lantern"
        } else {
            v.setTextViewText(R.id.days, "–")
            v.setTextViewText(R.id.title, "Sınav yok")
            art = "lantern"
        }
        Art.picture(ctx, art, 180, 116)?.let { v.setImageViewBitmap(R.id.art, it) }
    }
}

class TytWidget : PlannerWidget() {
    override val layout = R.layout.widget_tyt

    override fun fill(ctx: Context, v: RemoteViews, plan: Plan?, p: Pal, today: LocalDate) {
        val goals = (plan?.minimum(today) ?: emptyList()).filter { it.kind == "goal" }
        val target = goals.sumOf { it.target }
        val count = goals.sumOf { it.count }
        val met = goals.isNotEmpty() && goals.all { it.done }
        v.setImageViewBitmap(R.id.ring, Art.ring(ctx, 88, if (target <= 0) 0f else count / target.toFloat(), if (met) p.ok else p.accent, p.line))
        v.say(R.id.count, "$count", p.ink)
        v.say(
            R.id.label,
            if (target <= 0) "Bugün soru yok" else if (met) "$target soru bitti" else if (count == 0) "Bugün $target soru" else "$target sorudan ${Tr.possessive(count)} bitti",
            if (met) p.ok else p.muted,
        )
    }
}

class WeekWidget : PlannerWidget() {
    override val layout = R.layout.widget_week

    override fun fill(ctx: Context, v: RemoteViews, plan: Plan?, p: Pal, today: LocalDate) {
        val lamps = intArrayOf(R.id.lamp0, R.id.lamp1, R.id.lamp2, R.id.lamp3, R.id.lamp4, R.id.lamp5, R.id.lamp6)
        val names = intArrayOf(R.id.d0, R.id.d1, R.id.d2, R.id.d3, R.id.d4, R.id.d5, R.id.d6)
        val numbers = intArrayOf(R.id.n0, R.id.n1, R.id.n2, R.id.n3, R.id.n4, R.id.n5, R.id.n6)
        v.setColorStateList(R.id.rope, "setImageTintList", ColorStateList.valueOf(p.sl))
        val monday = today.with(DayOfWeek.MONDAY)
        for (i in 0..6) {
            val d = monday.plusDays(i.toLong())
            v.setImageViewResource(lamps[i], if (!d.isAfter(today) && plan?.lit(d) == true) R.drawable.lantern_lit else R.drawable.lantern_dim)
            v.say(names[i], dayShort[i], if (d == today) p.accent else p.muted)
            v.say(numbers[i], "${d.dayOfMonth}", if (d == today) p.accent else p.ink)
        }
    }
}

class NextWidget : PlannerWidget() {
    override val layout = R.layout.widget_next

    override fun fill(ctx: Context, v: RemoteViews, plan: Plan?, p: Pal, today: LocalDate) {
        val now = nowMinutes()
        val slots = Timetable.day(ctx, today.dayOfWeek.value)
        val i = slots.indexOfFirst { now < it.end }
        val key: String
        if (i >= 0) {
            val s = slots[i]
            key = s.key
            val next = slots.getOrNull(i + 1)
            if (now >= s.start) {
                v.say(R.id.title, "Şimdi ${s.name}, ${Tr.dative(s.end)} kadar", p.ink)
                v.say(R.id.sub, next?.let { "Sonra ${it.name}, ${Tr.hm(it.start)}" } ?: "Son ders", p.muted)
            } else {
                v.say(R.id.title, (if (i == 0) "İlk ders" else "Sonra") + " ${s.name}, ${Tr.hm(s.start)}", p.ink)
                v.say(R.id.sub, if (i == 0) "Bugün ${slots.size} ders, ${Tr.dative(slots.last().end)} kadar" else "Şimdi ara", p.muted)
            }
        } else {
            val tomorrow = today.plusDays(1)
            val tasks = plan?.tasks(tomorrow) ?: emptyList()
            val first = tasks.firstOrNull { !it.done }
            key = first?.key ?: "diger"
            v.say(R.id.title, "Yarın: " + (first?.title ?: "yalnızca minimum"), p.ink)
            val lessons = Timetable.day(ctx, tomorrow.dayOfWeek.value)
            v.say(
                R.id.sub,
                listOfNotNull(
                    if (tasks.size > 1) "${tasks.size} iş" else null,
                    lessons.firstOrNull()?.let { "ilk ders ${it.name}, ${Tr.hm(it.start)}" } ?: "okul yok",
                ).joinToString(", ").replaceFirstChar { if (it == 'i') "İ" else it.uppercase() },
                p.muted,
            )
        }
        v.icon(R.id.icon, subjectIcon(key), p.tone(key))
        v.setColorStateList(R.id.arrow, "setImageTintList", ColorStateList.valueOf(p.muted))
    }
}
