package com.vikneshraj.vikneshrajd

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

class DailyReviewReceiver : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "lifeledger_daily_review"
        private const val ACTION = "lifeledger.daily_review"
        fun enabled(c: Context) = c.getSharedPreferences("lifeledger_review", Context.MODE_PRIVATE).getBoolean("enabled", false)
        fun allowed(c: Context): Boolean {
            val manager = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return false
            if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return false
            if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
            return true
        }
        private fun pending(c: Context) = PendingIntent.getBroadcast(c, 4200, Intent(c, DailyReviewReceiver::class.java).setAction(ACTION), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        fun schedule(c: Context) {
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 9); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
            }
            val alarm = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarm.setInexactRepeating(AlarmManager.RTC_WAKEUP, next.timeInMillis, AlarmManager.INTERVAL_DAY, pending(c))
        }
        fun enable(c: Context) {
            schedule(c)
            c.getSharedPreferences("lifeledger_review", Context.MODE_PRIVATE).edit().putBoolean("enabled", true).apply()
        }
        fun disable(c: Context) {
            c.getSharedPreferences("lifeledger_review", Context.MODE_PRIVATE).edit().putBoolean("enabled", false).apply()
            (c.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending(c))
            (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(4200)
        }
    }
    override fun onReceive(c: Context, intent: Intent) {
        if (!enabled(c)) return
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == Intent.ACTION_MY_PACKAGE_REPLACED || intent.action == Intent.ACTION_TIMEZONE_CHANGED || intent.action == Intent.ACTION_TIME_CHANGED) { schedule(c); return }
        if (intent.action != ACTION || !allowed(c)) return
        val manager = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(CHANNEL, "Daily review", NotificationManager.IMPORTANCE_DEFAULT))
        val launch = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return
        val tap = PendingIntent.getActivity(c, 4201, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, CHANNEL) else Notification.Builder(c)
        try {
            manager.notify(4200, builder.setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle("LifeLedger · Daily review").setContentText("Review your tasks, bills and subscriptions.").setContentIntent(tap).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE).build())
        } catch (_: SecurityException) { /* Notification permission may have changed. */ }
    }
}
