package com.formulasea.planner

import android.app.Activity
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.GestureDetector
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import java.time.LocalDate

/** The timetable over the lock screen, without unlocking: one day at a time. */
class TimetableActivity : Activity() {
    private val dp by lazy { resources.displayMetrics.density }
    private val p by lazy { Pal.of(Plan.load(this)) }
    private val regular by lazy { Art.font(this, "Regular") }
    private val semi by lazy { Art.font(this, "SemiBold") }
    private val today get() = LocalDate.now().dayOfWeek.value
    private var shown = 1
    private lateinit var scroll: ScrollView
    private lateinit var kicker: TextView
    private lateinit var chips: LinearLayout
    private lateinit var list: LinearLayout
    private val clock = Handler(Looper.getMainLooper())
    private val tick = object : Runnable {
        override fun run() {
            draw()
            clock.postDelayed(this, 60_000 - System.currentTimeMillis() % 60_000)
        }
    }

    private fun px(v: Int) = (v * dp).toInt()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setShowWhenLocked(true)
        window.setDecorFitsSystemWindows(false)
        val root = FrameLayout(this).apply { setBackgroundColor(p.bg) }
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(px(16), px(16), px(16), px(8)) }
        kicker = text(14, p.muted)
        col.addView(kicker)
        col.addView(text(28, p.ink, true).apply { text = "Ders programı" })
        chips = LinearLayout(this)
        col.addView(chips, LinearLayout.LayoutParams(MATCH_PARENT, px(44)).apply { topMargin = px(14); bottomMargin = px(12) })
        list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        scroll = ScrollView(this).apply { isVerticalScrollBarEnabled = false; addView(list) }
        col.addView(scroll, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        col.addView(text(12, p.muted).apply {
            text = "Kilit açılmadan görünür. Kapatmak için aşağı kaydır."
            gravity = Gravity.CENTER
            setPadding(0, px(10), 0, px(10))
        }, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        root.addView(col, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        root.setOnApplyWindowInsetsListener { v, insets ->
            val b = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            v.setPadding(b.left, b.top, b.right, b.bottom)
            insets
        }
        setContentView(root)
        val light = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
        window.insetsController?.setSystemBarsAppearance(if (p.dark) 0 else light, light)
        shown = if (Timetable.day(this, today).isEmpty()) (1..6).firstOrNull { Timetable.day(this, it).isNotEmpty() } ?: 1 else today
    }

    override fun onStart() {
        super.onStart()
        tick.run()
    }

    override fun onStop() {
        clock.removeCallbacks(tick)
        super.onStop()
    }

    private val swipe by lazy {
        GestureDetector(this, object : GestureDetector.SimpleOnGestureListener() {
            override fun onFling(a: MotionEvent?, b: MotionEvent, vx: Float, vy: Float): Boolean {
                val dy = b.rawY - (a?.rawY ?: return false)
                if (scroll.scrollY == 0 && dy > 90 * dp && vy > 600 * dp && vy > kotlin.math.abs(vx)) finish()
                return false
            }
        })
    }

    override fun dispatchTouchEvent(e: MotionEvent): Boolean {
        swipe.onTouchEvent(e)
        return super.dispatchTouchEvent(e)
    }

    private fun text(size: Int, color: Int, bold: Boolean = false) = TextView(this).apply {
        textSize = size.toFloat()
        setTextColor(color)
        typeface = if (bold) semi else regular
    }

    private fun round(color: Int, r: Int) = GradientDrawable().apply { setColor(color); cornerRadius = r * dp }

    private fun draw() {
        val slots = Timetable.day(this, shown)
        val now = nowMinutes()
        val live = shown == today
        kicker.text = dayLong[shown - 1] + if (slots.isEmpty()) "" else ", ${Tr.dative(slots.last().end)} kadar"

        chips.removeAllViews()
        val days = if (Timetable.day(this, 7).isEmpty()) 1..6 else 1..7
        for (d in days) {
            chips.addView(text(14, if (d == shown) p.onInk else if (d == today) p.accent else p.muted, d == shown || d == today).apply {
                text = dayShort[d - 1]
                contentDescription = dayLong[d - 1]
                isSelected = d == shown
                gravity = Gravity.CENTER
                background = round(if (d == shown) p.ink else Color.TRANSPARENT, 12)
                setOnClickListener { shown = d; scroll.scrollTo(0, 0); draw() }
            }, LinearLayout.LayoutParams(0, MATCH_PARENT, 1f).apply { marginStart = if (d == 1) 0 else px(4) })
        }

        list.removeAllViews()
        if (slots.isEmpty()) {
            list.addView(text(16, p.muted).apply { text = "Bu gün ders yok."; setPadding(px(14), px(14), 0, 0) })
            return
        }
        var i = 0
        while (i < slots.size) {
            var j = i // the last of the same lessons in a row
            while (j + 1 < slots.size && slots[j + 1].name == slots[i].name && slots[j + 1].start - slots[j].end < 30) j++
            if (i > 0 && slots[i].start - slots[i - 1].end >= 30) list.addView(lunch(slots[i].start))
            list.addView(row(slots[i], slots[j].end, j - i + 1, live, now))
            i = j + 1
        }
    }

    private fun row(s: Lesson, end: Int, count: Int, live: Boolean, now: Int): View {
        val isNow = live && now in s.start until end
        val past = live && now >= end
        val r = LinearLayout(this).apply {
            gravity = Gravity.CENTER_VERTICAL
            setPadding(px(14), px(8), px(14), px(8))
            minimumHeight = px(52)
            if (isNow) background = round(p.s2, 14)
        }
        r.addView(text(14, if (isNow) p.accent else p.muted, isNow).apply {
            text = Tr.hm(s.start)
            fontFeatureSettings = "tnum"
        }, LinearLayout.LayoutParams(px(48), WRAP_CONTENT))
        r.addView(ImageView(this).apply {
            setImageResource(subjectIcon(s.key))
            imageTintList = ColorStateList.valueOf(if (past) p.line2 else p.tone(s.key))
        }, LinearLayout.LayoutParams(px(20), px(20)).apply { marginEnd = px(12) })
        r.addView(text(16, if (past) p.muted else p.ink, isNow).apply { text = s.name }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
        val right = if (isNow) "${end - now} dk kaldı" else if (count > 1) "$count ders" else ""
        if (right.isNotEmpty()) {
            r.addView(text(14, if (isNow) p.accent else p.muted, isNow).apply { text = right; setPadding(px(10), 0, 0, 0) })
        }
        return r.apply { layoutParams = LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = px(2) } }
    }

    private fun lunch(until: Int): View = LinearLayout(this).apply {
        gravity = Gravity.CENTER_VERTICAL
        setPadding(px(14), px(8), px(14), px(8))
        fun rule() = addView(View(context).apply { setBackgroundColor(p.line) }, LinearLayout.LayoutParams(0, px(1).coerceAtLeast(1), 1f))
        rule()
        addView(text(12, p.muted).apply { text = "Öğle arası, ${Tr.dative(until)} kadar"; setPadding(px(12), 0, px(12), 0) })
        rule()
    }
}
