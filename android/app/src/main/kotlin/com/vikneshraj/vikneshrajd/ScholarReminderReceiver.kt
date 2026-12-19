package com.vikneshraj.vikneshrajd

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import org.json.JSONObject
import java.util.Calendar

/** Inexact, opt-in task alarms; intentionally never bypass DND. */
class ScholarReminderReceiver : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "lifeledger_scholar_tasks"
        private const val ACTION = "com.vikneshraj.vikneshrajd.SCHOLAR_TASK"
        private fun prefs(c: Context) = c.getSharedPreferences("lifeledger_scholar_alarms", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        private fun alarm(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        private fun pending(c: Context, id: String) = PendingIntent.getBroadcast(
            c, 0, Intent(c, ScholarReminderReceiver::class.java).setAction(ACTION)
                .setData(Uri.parse("lifeledger://scholar-task/$id")), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        private fun next(due: Long, repeat: String): Long {
            if (due > System.currentTimeMillis()) return due
            if (repeat != "Daily" && repeat != "Weekly") return 0
            val cal = Calendar.getInstance().apply { timeInMillis = due }
            val interval = if (repeat == "Weekly") 7 else 1
            while (cal.timeInMillis <= System.currentTimeMillis()) cal.add(Calendar.DAY_OF_YEAR, interval)
            return cal.timeInMillis
        }
        private fun schedule(c: Context, id: String, entry: JSONObject) {
            val due = next(entry.getLong("due"), entry.getString("repeat"))
            if (due <= 0) { prefs(c).edit().remove(id).apply(); return }
            val intent = pending(c, id)
            if (Build.VERSION.SDK_INT >= 23) alarm(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, intent)
            else alarm(c).set(AlarmManager.RTC_WAKEUP, due, intent)
        }
        fun update(c: Context, id: String, due: Long, repeat: String, done: Boolean): String {
            require(id.matches(Regex("[0-9a-f]{32}")))
            require(repeat in listOf("Never", "Daily", "Weekly"))
            alarm(c).cancel(pending(c, id)); manager(c).cancel(id, 1)
            if (done || due <= 0) { prefs(c).edit().remove(id).apply(); return "" }
            val entry = JSONObject().put("due", due).put("repeat", repeat)
            prefs(c).edit().putString(id, entry.toString()).apply()
            schedule(c, id, entry)
            if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)
                return "Reminder stored. Allow notifications to receive it."
            if (Build.VERSION.SDK_INT >= 24 && !manager(c).areNotificationsEnabled()) return "Reminder stored, but notifications are disabled."
            if (due <= System.currentTimeMillis() && repeat == "Never") return "This reminder time has already passed."
            return "Reminder scheduled. Android may delay delivery."
        }
    }
    override fun onReceive(c: Context, intent: Intent) {
        if (intent.action != ACTION) {
            for ((id, raw) in prefs(c).all) {
                try { if (raw is String) schedule(c, id, JSONObject(raw)) } catch (_: Exception) { }
            }
            return
        }
        val id = intent.data?.lastPathSegment ?: return
        val raw = prefs(c).getString(id, null) ?: return
        try {
            val entry = JSONObject(raw)
            val repeat = entry.getString("repeat")
            // Reschedule after delivery, including when notification permission is denied.
            if (repeat == "Daily" || repeat == "Weekly") {
                val cal = Calendar.getInstance().apply { timeInMillis = entry.getLong("due") }
                val count = if (repeat == "Weekly") 7 else 1
                do { cal.add(Calendar.DAY_OF_YEAR, count) } while (cal.timeInMillis <= System.currentTimeMillis())
                entry.put("due", cal.timeInMillis)
                prefs(c).edit().putString(id, entry.toString()).apply()
                schedule(c, id, entry)
            } else prefs(c).edit().remove(id).apply()
            val nm = manager(c)
            if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(NotificationChannel(CHANNEL, "Task reminders", NotificationManager.IMPORTANCE_DEFAULT))
            if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
            val launch = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return
            val tap = PendingIntent.getActivity(c, 0, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, CHANNEL) else Notification.Builder(c)
            nm.notify(id, 1, builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("LifeLedger · Task reminder").setContentText("Open LifeLedger to review your task.")
                .setContentIntent(tap).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE).build())
        } catch (_: Exception) { }
    }
}
