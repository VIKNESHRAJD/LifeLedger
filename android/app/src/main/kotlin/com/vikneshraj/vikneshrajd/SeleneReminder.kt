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
import android.os.Build
import java.util.Calendar

class SeleneReminder : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "lifeledger_private_checkin"
        private const val DAILY = 4521
        private const val FORECAST = 4522
        private const val ACTION = "com.vikneshraj.vikneshrajd.PRIVATE_CHECKIN"
        private fun prefs(c: Context) = c.getSharedPreferences("lifeledger_selene_reminders", Context.MODE_PRIVATE)
        private fun alarm(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        private fun manager(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        private fun pending(c: Context, id: Int) = PendingIntent.getBroadcast(c, id,
            Intent(c, SeleneReminder::class.java).setAction(ACTION).putExtra("kind", id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        private fun allowed(c: Context): Boolean {
            if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
            if (Build.VERSION.SDK_INT >= 24 && !manager(c).areNotificationsEnabled()) return false
            if (Build.VERSION.SDK_INT >= 26 && manager(c).getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
            return true
        }
        private fun channel(c: Context) {
            if (Build.VERSION.SDK_INT >= 26) manager(c).createNotificationChannel(
                NotificationChannel(CHANNEL, "Private check-ins", NotificationManager.IMPORTANCE_DEFAULT))
        }
        fun status(c: Context): Map<String, Any> {
            val p = prefs(c)
            return mapOf("allowed" to allowed(c), "daily" to p.getBoolean("daily", false),
                "hour" to p.getInt("hour", 20), "minute" to p.getInt("minute", 0),
                "forecast" to p.getLong("forecast", 0L))
        }
        private fun schedule(c: Context, id: Int) {
            alarm(c).cancel(pending(c, id))
            val p = prefs(c)
            val now = System.currentTimeMillis()
            val time = if (id == DAILY) {
                if (!p.getBoolean("daily", false)) return
                Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, p.getInt("hour", 20))
                    set(Calendar.MINUTE, p.getInt("minute", 0))
                    set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
                    if (timeInMillis <= now) add(Calendar.DAY_OF_YEAR, 1)
                }.timeInMillis
            } else p.getLong("forecast", 0L)
            if (time <= now) return
            if (Build.VERSION.SDK_INT >= 23) alarm(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, pending(c,id))
            else alarm(c).set(AlarmManager.RTC_WAKEUP,time,pending(c,id))
        }
        fun updateDaily(c: Context, enabled: Boolean, hour: Int, minute: Int): Map<String, Any> {
            require(hour in 0..23 && minute in 0..59)
            check(prefs(c).edit().putBoolean("daily",enabled).putInt("hour",hour).putInt("minute",minute).commit())
            channel(c)
            schedule(c,DAILY)
            if (!enabled) manager(c).cancel(DAILY)
            return status(c)
        }
        fun updateForecast(c: Context, time: Long): Map<String, Any> {
            require(time == 0L || time > System.currentTimeMillis())
            check(prefs(c).edit().putLong("forecast",time).commit())
            channel(c)
            schedule(c,FORECAST)
            if (time == 0L) manager(c).cancel(FORECAST)
            return status(c)
        }
    }
    override fun onReceive(c: Context, intent: Intent) {
        if (intent.action != ACTION) {
            schedule(c, DAILY); schedule(c, FORECAST)
            return
        }
        val id = intent.getIntExtra("kind", -1)
        val p = prefs(c)
        if (id == DAILY) {
            if (!p.getBoolean("daily",false)) return
            schedule(c,DAILY)
        } else if (id == FORECAST) {
            val time = p.getLong("forecast",0L)
            if (time == 0L || time > System.currentTimeMillis()) return
            if (!p.edit().putLong("forecast",0L).commit()) return
        } else return
        if (!allowed(c)) return
        channel(c)
        val launch = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return
        val tap = PendingIntent.getActivity(c,id,launch,PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, CHANNEL) else Notification.Builder(c)
        try {
            manager(c).notify(id,builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("LifeLedger").setContentText("You have a private check-in.")
                .setContentIntent(tap).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE).build())
        } catch (_: SecurityException) {}
    }
}
