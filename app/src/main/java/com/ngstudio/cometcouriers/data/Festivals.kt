package com.ngstudio.cometcouriers.data

import java.util.Calendar

/**
 * Regional Festival Calendar (docs/MASTER_PLAN_V2.md N19; docs/FESTIVALS.md). Decorations only: they never gate
 * progress, carry no religious figures, and Settings › "Festival decorations" turns them off.
 * Dates of lunar festivals move every year and are approximate: TODO(owner) confirm each year before release.
 */
object Festivals {
    data class Festival(val key: String, val name: String, val greeting: String)

    val all = listOf(
        Festival("uttarayan", "Uttarayan", "Happy Uttarayan! The sky is full of kites."),
        Festival("holi", "Holi", "Happy Holi! Colours everywhere."),
        Festival("eid", "Eid", "Eid Mubarak! The market is lit up."),
        Festival("onam", "Onam", "Happy Onam! Flower carpets along the lanes."),
        Festival("diwali", "Diwali", "Happy Diwali! Lamps along every lane."),
        Festival("christmas", "Christmas", "Merry Christmas! Stars over the market."),
    )

    /** (year, month 1-12, day) of the main day; the window runs [before] days earlier to [after] days later. */
    private data class Window(val key: String, val y: Int, val m: Int, val d: Int, val before: Int, val after: Int)

    private val windows = listOf(
        // fixed dates, every year (year 0 = any)
        Window("uttarayan", 0, 1, 14, 2, 2),
        Window("christmas", 0, 12, 25, 5, 6),
        // lunar dates (approximate — TODO(owner): verify)
        Window("diwali", 2026, 11, 8, 3, 2), Window("diwali", 2027, 10, 29, 3, 2), Window("diwali", 2028, 10, 17, 3, 2),
        Window("holi", 2027, 3, 22, 2, 1), Window("holi", 2028, 3, 11, 2, 1),
        Window("eid", 2027, 3, 10, 1, 2), Window("eid", 2028, 2, 27, 1, 2),
        Window("onam", 2027, 9, 12, 3, 1), Window("onam", 2028, 8, 31, 3, 1),
    )

    /** The festival on this date ("" for none). */
    fun activeKey(cal: Calendar = Calendar.getInstance()): String {
        val y = cal.get(Calendar.YEAR)
        val today = dayNumber(y, cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))
        for (w in windows) {
            val wy = if (w.y == 0) y else w.y
            val main = dayNumber(wy, w.m, w.d)
            if (today in (main - w.before)..(main + w.after)) return w.key
        }
        return ""
    }

    fun byKey(key: String): Festival? = all.firstOrNull { it.key == key }

    private fun dayNumber(y: Int, m: Int, d: Int): Long {
        val c = Calendar.getInstance()
        c.clear()
        c.set(y, m - 1, d)
        return c.timeInMillis / 86_400_000L
    }

    /** Debug preview (Settings › Debug tools): forces a festival on the stage. */
    var preview: String? = null

    fun current(s: SaveData): String = if (!s.settings.festivals) "" else (preview ?: activeKey())
}
