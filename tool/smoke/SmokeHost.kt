package com.formulasea.planner

import android.app.Activity
import android.os.Bundle
import android.widget.FrameLayout

/** Only in the CI smoke build: draws the widgets as a home screen would. */
class SmokeHost : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val dp = resources.displayMetrics.density
        val box = FrameLayout(this).apply { setBackgroundColor(0xFF8C93A6.toInt()) }
        fun put(w: PlannerWidget, x: Int, y: Int, width: Int, height: Int) {
            box.addView(w.views(this).apply(this, box), FrameLayout.LayoutParams((width * dp).toInt(), (height * dp).toInt()).apply {
                leftMargin = (x * dp).toInt()
                topMargin = (y * dp).toInt()
            })
        }
        put(TodayWidget(), 24, 64, 342, 176)
        put(CountdownWidget(), 24, 256, 163, 163)
        put(TytWidget(), 203, 256, 163, 163)
        put(WeekWidget(), 24, 435, 342, 104)
        put(NextWidget(), 24, 555, 342, 76)
        setContentView(box)
    }
}
