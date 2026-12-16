package com.vikneshraj.vikneshrajd

import java.util.Calendar
import java.util.Locale
import java.text.SimpleDateFormat

object AutomationPolicy {
    val frequencies = setOf("off", "daily", "weekly", "monthly")
    fun day(now: Long): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(now)
    fun next(now: Long, hour: Int): Long = Calendar.getInstance().apply {
        timeInMillis = now
        set(Calendar.HOUR_OF_DAY, hour.coerceIn(0,23)); set(Calendar.MINUTE,0)
        set(Calendar.SECOND,0); set(Calendar.MILLISECOND,0)
        if (timeInMillis <= now) add(Calendar.DAY_OF_YEAR,1)
    }.timeInMillis
    fun backupDue(frequency: String, last: String?, now: Long): Boolean {
        if (frequency !in frequencies || frequency == "off") return false
        val today = day(now)
        if (last == null) return true
        if (last > today) return false
        if (frequency == "daily") return last != today
        val formatter = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { isLenient = false }
        val date = try { formatter.parse(last) } catch (_: Exception) { null } ?: return true
        val due = Calendar.getInstance().apply {
            time = date
            if (frequency == "weekly") add(Calendar.DAY_OF_YEAR,7) else add(Calendar.MONTH,1)
        }
        return day(due.timeInMillis) <= today
    }
    fun due(kind: String, done: Boolean, date: String, today: String): Boolean =
        !done && kind in setOf("Task","Event","Bill","Subscription") &&
        date.matches(Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}")) && date <= today
}
