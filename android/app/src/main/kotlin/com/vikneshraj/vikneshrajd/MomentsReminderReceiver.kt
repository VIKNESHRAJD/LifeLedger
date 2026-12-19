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

class MomentsReminderReceiver : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "lifeledger_moments_daily"
        private const val ACTION = "com.vikneshraj.vikneshrajd.MOMENTS_CHECK_IN"
        private const val ID = 4310
        private fun prefs(c: Context) = c.getSharedPreferences("lifeledger_moments_reminder", Context.MODE_PRIVATE)
        private fun alarm(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        private fun manager(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        private fun pending(c: Context) = PendingIntent.getBroadcast(c, ID,
            Intent(c, MomentsReminderReceiver::class.java).setAction(ACTION),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        private fun enabled(c: Context) = prefs(c).getBoolean("enabled", false)
        private fun hour(c: Context) = prefs(c).getInt("hour", 20)
        private fun minute(c: Context) = prefs(c).getInt("minute", 0)
        private fun allowed(c: Context): Boolean {
            if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
            if (Build.VERSION.SDK_INT >= 24 && !manager(c).areNotificationsEnabled()) return false
            if (Build.VERSION.SDK_INT >= 26 && manager(c).getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
            return true
        }
        fun status(c: Context): Map<String, Any> = mapOf(
            "enabled" to enabled(c), "allowed" to allowed(c), "hour" to hour(c), "minute" to minute(c))
        private fun schedule(c: Context) {
            alarm(c).cancel(pending(c))
            if (!enabled(c)) return
            val now = System.currentTimeMillis()
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour(c)); set(Calendar.MINUTE, minute(c))
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= now) add(Calendar.DAY_OF_YEAR, 1)
            }
            if (Build.VERSION.SDK_INT >= 23) alarm(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, pending(c))
            else alarm(c).set(AlarmManager.RTC_WAKEUP, next.timeInMillis, pending(c))
        }
        fun update(c: Context, active: Boolean, h: Int, m: Int): Map<String, Any> {
            require(h in 0..23 && m in 0..59)
            val saved = prefs(c).edit().putBoolean("enabled", active).putInt("hour", h).putInt("minute", m).commit()
            check(saved)
            if (Build.VERSION.SDK_INT >= 26 && active) {
                manager(c).createNotificationChannel(NotificationChannel(CHANNEL, "Daily journal check-in", NotificationManager.IMPORTANCE_DEFAULT))
            }
            if (!active) manager(c).cancel(ID)
            schedule(c)
            return status(c)
        }
    }
    override fun onReceive(c: Context, intent: Intent) {
        if (!enabled(c)) return
        if (intent.action != ACTION) {
            schedule(c)
            return
        }
        schedule(c)
        if (!allowed(c)) return
        val nm = manager(c)
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(NotificationChannel(CHANNEL, "Daily journal check-in", NotificationManager.IMPORTANCE_DEFAULT))
        val launch = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return
        val tap = PendingIntent.getActivity(c, ID, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, CHANNEL) else Notification.Builder(c)
        try {
            nm.notify(ID, builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("LifeLedger · Moments")
                .setContentText("How was your day? Take a moment to reflect.")
                .setContentIntent(tap).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE).build())
        } catch (_: SecurityException) { }
    }
}
