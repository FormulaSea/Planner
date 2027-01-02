package com.formulasea.planner

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalTime

/** One lesson with its bell times, in minutes after midnight. */
data class Lesson(val period: Int, val name: String, val key: String, val start: Int, val end: Int)

/** The timetable, as the app last sent it. */
object Timetable {
    private const val PREFS = "planner_lessons"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** [keys] is a JSON map from lesson name to subject key. */
    fun save(ctx: Context, json: String?, keys: String?, enabled: Boolean) {
        prefs(ctx).edit().putString("json", json ?: "").putString("keys", keys ?: "").putBoolean("enabled", enabled).apply()
    }

    /**
     * A timetable.json read from the repo by [Remote]. Keeps the subject keys and the
     * lock-screen switch the app sent; names it has not seen yet get "diger".
     */
    fun replace(ctx: Context, raw: String): Boolean {
        val j = try { JSONObject(raw) } catch (e: Exception) { return false }
        if (j.optJSONObject("days") == null || j.optJSONObject("bells") == null) return false
        if (raw == prefs(ctx).getString("json", "")) return false
        prefs(ctx).edit().putString("json", raw).apply()
        return true
    }

    /** Whether the lessons may be shown on the lock screen. */
    fun onLockScreen(ctx: Context) = prefs(ctx).getBoolean("enabled", false)

    private fun read(ctx: Context, name: String): JSONObject? = try {
        prefs(ctx).getString(name, "")?.takeIf { it.isNotBlank() }?.let { JSONObject(it) }
    } catch (e: Exception) {
        null
    }

    private fun minutes(hhmm: String): Int? {
        val p = hhmm.trim().split(":")
        if (p.size != 2) return null
        return (p[0].toIntOrNull() ?: return null) * 60 + (p[1].toIntOrNull() ?: return null)
    }

    /** Lessons of one weekday (1 = Monday). */
    fun day(ctx: Context, weekday: Int): List<Lesson> {
        val j = read(ctx, "json") ?: return emptyList()
        val keys = read(ctx, "keys")
        val names = j.optJSONObject("days")?.optJSONArray("$weekday") ?: return emptyList()
        val all = j.optJSONObject("bells") ?: return emptyList()
        val bells = all.optJSONArray("$weekday") ?: all.optJSONArray("default") ?: return emptyList()
        val out = mutableListOf<Lesson>()
        for (i in 0 until names.length()) {
            val name = names.optString(i, "").trim()
            if (name.isEmpty() || name == "-") continue
            val b = bells.optJSONArray(i) ?: continue
            val s = minutes(b.optString(0, "")) ?: continue
            val e = minutes(b.optString(1, "")) ?: continue
            out.add(Lesson(i + 1, name, keys?.optString(name)?.takeIf { it.isNotEmpty() } ?: "diger", s, e))
        }
        return out
    }
}

/**
 * The plan as the app last saved it (lib/widget_bridge.dart), read by the widgets and the
 * Now Bar. A tap there changes this copy at once and waits in a list for the app.
 */
class Plan private constructor(private val j: JSONObject) {
    companion object {
        private const val PREFS = "HomeWidgetPreferences" // home_widget's own file
        private const val QUEUE = "planner_actions"

        fun load(ctx: Context): Plan? = try {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("snapshot", null)?.let { Plan(JSONObject(it)) }
        } catch (e: Exception) {
            null
        }

        /** Applies one tap: done, tomorrow, count, tick or review. */
        @Synchronized
        fun act(ctx: Context, type: String, date: String, id: String, n: Int) {
            val q = ctx.getSharedPreferences(QUEUE, Context.MODE_PRIVATE)
            val list = try { JSONArray(q.getString("list", "[]")) } catch (e: Exception) { JSONArray() }
            list.put(JSONObject().put("type", type).put("date", date).put("id", id).put("n", n))
            q.edit().putString("list", list.toString()).commit()
            val p = load(ctx) ?: return
            p.apply(type, date, id, n)
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("snapshot", p.j.toString()).commit()
        }

        /** Gives the waiting taps to the app and forgets them. */
        @Synchronized
        fun take(ctx: Context): String {
            val q = ctx.getSharedPreferences(QUEUE, Context.MODE_PRIVATE)
            val s = q.getString("list", "[]") ?: "[]"
            q.edit().remove("list").commit()
            return s
        }
    }

    class Task(val id: String, val title: String, val key: String, val art: String, val done: Boolean) {
        /** "Fizik D.4 · İndüksiyon" → "Fizik D.4". */
        val short get() = title.substringBefore(" · ")
    }

    class Min(val kind: String, val name: String, val count: Int, val target: Int, val done: Boolean)

    class Exam(val name: String, val date: LocalDate, val key: String, val art: String)

    val theme: String get() = j.optString("theme")
    val nowBar: Boolean get() = j.optBoolean("nowBar")
    val minimumOn: Boolean get() = j.optBoolean("minimumOn", true)
    val minimumTime: Int get() = j.optInt("minimumTime", 21 * 60 + 30)

    fun taskTime(d: LocalDate): Int {
        val w = d.dayOfWeek.value
        return j.optJSONObject("taskTimes")?.optInt(if (w <= 3) "mw" else if (w <= 5) "tf" else "we", 1050) ?: 1050
    }

    private fun day(date: String) = j.optJSONObject("days")?.optJSONObject(date)

    private fun list(a: JSONArray?) = if (a == null) emptyList() else (0 until a.length()).mapNotNull { a.optJSONObject(it) }

    fun tasks(d: LocalDate) = list(day("$d")?.optJSONArray("tasks")).map {
        Task(it.optString("id"), it.optString("title"), it.optString("key", "diger"), it.optString("art"), it.optBoolean("done"))
    }

    fun note(d: LocalDate): String = day("$d")?.optString("note") ?: ""

    fun minimum(d: LocalDate) = list(day("$d")?.optJSONArray("min")).map {
        Min(it.optString("kind"), it.optString("name"), it.optInt("count"), it.optInt("target"), it.optBoolean("done"))
    }

    /** Tasks and minimum both finished: the day's lantern is lit. */
    fun lit(d: LocalDate) = day("$d") != null && tasks(d).all { it.done } && minimum(d).all { it.done }

    /** Unfinished tasks of the last days. */
    fun carried(today: LocalDate): Int =
        if (!j.optBoolean("carry", true)) 0 else (1..14).sumOf { i -> tasks(today.minusDays(i.toLong())).count { !it.done } }

    fun nextExam(today: LocalDate): Exam? = list(j.optJSONArray("exams")).mapNotNull {
        val d = runCatching { LocalDate.parse(it.optString("date")) }.getOrNull() ?: return@mapNotNull null
        Exam(it.optString("name"), d, it.optString("key"), it.optString("art"))
    }.filter { !it.date.isBefore(today) }.minByOrNull { it.date }

    /** The nearest deadline: title, first and last day. */
    fun nextDeadline(today: LocalDate): Triple<String, LocalDate, LocalDate>? = list(j.optJSONArray("deadlines")).mapNotNull {
        val a = runCatching { LocalDate.parse(it.optString("start")) }.getOrNull() ?: return@mapNotNull null
        Triple(it.optString("title"), a, runCatching { LocalDate.parse(it.optString("end")) }.getOrNull() ?: a)
    }.filter { !it.third.isBefore(today) }.minByOrNull { it.second }

    private fun apply(type: String, date: String, id: String, n: Int) {
        val d = day(date) ?: return
        val tasks = d.optJSONArray("tasks") ?: JSONArray()
        val mins = list(d.optJSONArray("min"))
        when (type) {
            "done" -> list(tasks).firstOrNull { it.optString("id") == id }?.put("done", true)
            "tomorrow" -> {
                val i = (0 until tasks.length()).firstOrNull { tasks.optJSONObject(it)?.optString("id") == id } ?: return
                val t = tasks.getJSONObject(i)
                tasks.remove(i)
                day("${LocalDate.parse(date).plusDays(1)}")?.optJSONArray("tasks")?.put(t)
            }
            "count" -> mins.firstOrNull { it.optString("kind") == "goal" && it.optString("name") == id }?.let {
                val c = (it.optInt("count") + n).coerceAtLeast(0)
                it.put("count", c).put("done", c >= it.optInt("target"))
            }
            "tick" -> mins.firstOrNull { it.optString("kind") == "tick" && it.optString("name") == id }?.put("done", true)
            "review" -> mins.firstOrNull { it.optString("kind") == "review" }?.put("done", true)
        }
    }
}

fun nowMinutes(): Int = LocalTime.now().let { it.hour * 60 + it.minute }

val dayShort = listOf("Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz")
val dayLong = listOf("Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar")

/** Turkish endings, written after numbers the way they are read aloud (as in lib/dates.dart). */
object Tr {
    private val ones = listOf("sıfır", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz")
    private val tens = listOf("", "on", "yirmi", "otuz", "kırk", "elli", "altmış", "yetmiş", "seksen", "doksan")

    fun hm(m: Int) = String.format(java.util.Locale.ROOT, "%02d:%02d", m / 60, m % 60)

    private fun word(n: Int) = when {
        n == 0 -> ones[0]
        n % 10 != 0 -> ones[n % 10]
        n % 100 != 0 -> tens[n % 100 / 10]
        n % 1000 != 0 -> "yüz"
        else -> "bin"
    }

    private fun timeWord(m: Int) = word(if (m % 60 == 0) m / 60 else m % 60)
    private fun lastVowel(w: String) = w.last { it in "aıoueiöü" }
    private fun back(w: String) = lastVowel(w) in "aıou"

    /** "10:30’a" */
    fun dative(m: Int): String {
        val w = timeWord(m)
        return "${hm(m)}’${if (w.last() in "aıoueiöü") "y" else ""}${if (back(w)) "a" else "e"}"
    }

    /** "08:10’da" */
    fun locative(m: Int): String {
        val w = timeWord(m)
        return "${hm(m)}’${if (w.last() in "fstkçşhp") "t" else "d"}${if (back(w)) "a" else "e"}"
    }

    /** "30’u", "6’sı": so many of them. */
    fun possessive(n: Int): String {
        val w = word(n)
        val v = when (lastVowel(w)) { 'a', 'ı' -> 'ı'; 'o', 'u' -> 'u'; 'e', 'i' -> 'i'; else -> 'ü' }
        return "$n’${if (w.last() in "aıoueiöü") "s" else ""}$v"
    }

    /** 2 → "İki"; above ten in digits. */
    fun count(n: Int) = listOf("Sıfır", "Bir", "İki", "Üç", "Dört", "Beş", "Altı", "Yedi", "Sekiz", "Dokuz", "On").getOrElse(n) { "$n" }
}

/** The colours of one app theme (lib/theme.dart). */
class Pal(
    val dark: Boolean, val card: Int, val bg: Int, val s2: Int, val line: Int, val line2: Int, val ink: Int, val ink2: Int,
    val muted: Int, val sl: Int, val accent: Int, val onInk: Int, val ok: Int, val warn: Int,
) {
    fun tone(key: String) = ((if (dark) darkTones else lightTones)[key] ?: if (dark) 0xFFAC98B1 else 0xFF6A665E).toInt()

    companion object {
        const val NIGHT = 0xFF0A0F24.toInt()

        private fun p(dark: Boolean, card: Int, vararg c: Long) = Pal(
            dark, card, c[0].toInt(), c[1].toInt(), c[2].toInt(), c[3].toInt(), c[4].toInt(), c[5].toInt(),
            c[6].toInt(), c[7].toInt(), c[8].toInt(), c[9].toInt(), c[10].toInt(), c[11].toInt(),
        )

        private val all = mapOf(
            "light" to p(false, R.drawable.w_bg_light, 0xFFFAF9F7, 0xFFF0EEE9, 0xFFE7E4DD, 0xFFD4D0C7, 0xFF141414, 0xFF34322E, 0xFF6A665E, 0xFF57534C, 0xFFC4410C, 0xFFFAF9F7, 0xFF2E7A4B, 0xFF9A5B0A),
            "ivory" to p(false, R.drawable.w_bg_ivory, 0xFFF3EDE1, 0xFFE9E1D1, 0xFFE1D8C6, 0xFFCDC2AD, 0xFF1E1A15, 0xFF3A342B, 0xFF655C4E, 0xFF5A5245, 0xFFB4471B, 0xFFF3EDE1, 0xFF2F6E3F, 0xFF93530A),
            "midnight" to p(true, R.drawable.w_bg_midnight, 0xFF111110, 0xFF1D1C1A, 0xFF2A2926, 0xFF3B3934, 0xFFF1EEE8, 0xFFD5D1C8, 0xFFA19C92, 0xFFBDB7AC, 0xFFF0894A, 0xFF111110, 0xFF6FCB91, 0xFFE7B24E),
            "plum" to p(true, R.drawable.w_bg_plum, 0xFF1A1120, 0xFF2A1D33, 0xFF37283F, 0xFF4D3959, 0xFFF3ECF4, 0xFFDACDDC, 0xFFAC98B1, 0xFFC6B6CA, 0xFFF4A27A, 0xFF1A1120, 0xFF74CFA0, 0xFFE9B656),
        )

        fun of(p: Plan?) = all[p?.theme] ?: all.getValue("midnight")

        private val lightTones = mapOf("fizik" to 0xFF3B63E0, "kimya" to 0xFF0B8A68, "mat" to 0xFF2A7FD4, "tarih" to 0xFF9A5B1E, "felsefe" to 0xFF0E7490, "gp" to 0xFF2A62C9, "tr" to 0xFFC2335F, "en" to 0xFF7B4AE2)
        private val darkTones = mapOf("fizik" to 0xFF8FA6F5, "kimya" to 0xFF5CC9A9, "mat" to 0xFF7FB6F0, "tarih" to 0xFFD9A46A, "felsefe" to 0xFF5FB9CF, "gp" to 0xFF8AAEF2, "tr" to 0xFFF08FAE, "en" to 0xFFB79BF5)
    }
}

fun subjectIcon(key: String) = when (key) {
    "fizik" -> R.drawable.ic_s_fizik
    "kimya" -> R.drawable.ic_s_kimya
    "mat" -> R.drawable.ic_s_mat
    "tarih" -> R.drawable.ic_s_tarih
    "felsefe" -> R.drawable.ic_s_felsefe
    "gp" -> R.drawable.ic_s_gp
    "tr" -> R.drawable.ic_s_tr
    "en" -> R.drawable.ic_s_en
    else -> R.drawable.ic_s_diger
}

object Art {
    /**
     * One of the app's light drawings, cut to [w] × [h] dp. [zoom] 1 just fills the box;
     * [top] 0..1 says which part of the height stays.
     */
    fun picture(ctx: Context, name: String, w: Int, h: Int, zoom: Float = 1f, top: Float = .5f): Bitmap? {
        val src = open(ctx, name) ?: open(ctx, "default") ?: return null
        val dp = ctx.resources.displayMetrics.density.coerceAtMost(3f)
        val out = Bitmap.createBitmap((w * dp).toInt(), (h * dp).toInt(), Bitmap.Config.ARGB_8888)
        val scale = maxOf(out.width / src.width.toFloat(), out.height / src.height.toFloat()) * zoom
        val cw = out.width / scale
        val ch = out.height / scale
        val x = (src.width - cw) / 2
        val y = (src.height - ch) * top
        Canvas(out).drawBitmap(src, Rect(x.toInt(), y.toInt(), (x + cw).toInt(), (y + ch).toInt()), Rect(0, 0, out.width, out.height), Paint(Paint.FILTER_BITMAP_FLAG))
        return out
    }

    private fun open(ctx: Context, name: String): Bitmap? = try {
        if (!Regex("[a-z0-9-]+").matches(name)) null
        else ctx.assets.open("flutter_assets/assets/lights/$name.webp").use { BitmapFactory.decodeStream(it) }
    } catch (e: Exception) {
        null
    }

    fun ring(ctx: Context, dpSize: Int, part: Float, color: Int, track: Int): Bitmap {
        val dp = ctx.resources.displayMetrics.density
        val px = (dpSize * dp).toInt()
        val b = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
        val c = Canvas(b)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 8 * dp; strokeCap = Paint.Cap.ROUND }
        val r = RectF(4.5f * dp, 4.5f * dp, px - 4.5f * dp, px - 4.5f * dp)
        p.color = track
        c.drawOval(r, p)
        p.color = color
        if (part > 0) c.drawArc(r, -90f, 360 * part.coerceAtMost(1f), false, p)
        return b
    }

    fun font(ctx: Context, weight: String): Typeface = try {
        Typeface.createFromAsset(ctx.assets, "flutter_assets/assets/fonts/Inter-$weight.ttf")
    } catch (e: Exception) {
        Typeface.DEFAULT
    }
}
