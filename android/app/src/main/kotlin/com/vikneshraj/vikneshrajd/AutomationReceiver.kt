package com.vikneshraj.vikneshrajd

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import org.json.JSONObject

class AutomationReceiver : BroadcastReceiver() {
    companion object {
        private const val ACTION = "lifeledger.automation.RUN"
        private const val CHANNEL = "lifeledger_automation"
        private const val ALARM = 4250
        private const val DUE = 4251
        private const val BACKUP = 4252
        private fun prefs(c: Context) = c.getSharedPreferences("lifeledger_automation", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        private fun alarm(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        private fun pending(c: Context) = PendingIntent.getBroadcast(c, ALARM, Intent(c, AutomationReceiver::class.java).setAction(ACTION), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        private fun active(c: Context) = prefs(c).getBoolean("due",false) || prefs(c).getString("frequency","off") != "off"
        fun allowed(c: Context): Boolean {
            if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return false
            if (Build.VERSION.SDK_INT >= 24 && !manager(c).areNotificationsEnabled()) return false
            if (Build.VERSION.SDK_INT >= 26 && manager(c).getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
            return true
        }
        @Synchronized private fun schedule(c: Context) {
            alarm(c).cancel(pending(c))
            if (!active(c)) { prefs(c).edit().remove("next").apply(); return }
            val next = AutomationPolicy.next(System.currentTimeMillis(),prefs(c).getInt("hour",9))
            alarm(c).set(AlarmManager.RTC_WAKEUP,next,pending(c))
            prefs(c).edit().putLong("next",next).apply()
        }
        @Synchronized fun configure(c: Context, due: Boolean, frequency: String, hour: Int) {
            require(frequency in AutomationPolicy.frequencies && hour in 0..23)
            prefs(c).edit().putBoolean("due",due).putString("frequency",frequency).putInt("hour",hour).apply()
            if (!due) manager(c).cancel(DUE)
            if (frequency == "off") manager(c).cancel(BACKUP)
            schedule(c)
        }
        fun status(c: Context): Map<String,Any> = prefs(c).let { p -> mapOf(
            "due" to p.getBoolean("due",false), "frequency" to (p.getString("frequency","off") ?: "off"),
            "hour" to p.getInt("hour",9), "allowed" to allowed(c), "next" to p.getLong("next",0),
            "last" to p.getLong("last",0), "outcome" to (p.getString("outcome","No background check yet") ?: "No background check yet"),
            "lastBackupNotice" to (p.getString("lastBackupNotice","") ?: "")) }
        // Read current records, not a stale notification snapshot. Never write to the ledger.
        private fun dueCounts(c: Context, today: String): Map<String,Int> {
            val path = c.getDatabasePath("lifeledger_v1.db")
            check(path.isFile) { "Ledger not initialised" }
            val result = mutableMapOf<String,Int>()
            SQLiteDatabase.openDatabase(path.absolutePath,null,SQLiteDatabase.OPEN_READONLY or SQLiteDatabase.NO_LOCALIZED_COLLATORS).use { db ->
                db.rawQuery("SELECT payload FROM organiser LIMIT 10001",null).use { rows ->
                    var scanned = 0
                    while (rows.moveToNext()) {
                        check(++scanned <= 10000) { "Review limit exceeded" }
                        val item = JSONObject(rows.getString(0)); val kind = item.getString("kind")
                        if (AutomationPolicy.due(kind,item.getInt("done") != 0,item.getString("date"),today)) result[kind] = (result[kind] ?: 0)+1
                    }
                }
                db.rawQuery("SELECT COUNT(*) FROM rules WHERE next_date <= ?",arrayOf(today)).use { rows ->
                    if (rows.moveToFirst()) result["Recurring"] = rows.getInt(0)
                }
            }
            return result
        }
        private fun notify(c: Context, id: Int, title: String, text: String): Boolean {
            if (!allowed(c)) return false
            val nm = manager(c)
            if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(NotificationChannel(CHANNEL,"LifeLedger automation",NotificationManager.IMPORTANCE_DEFAULT))
            val launch = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return false
            val tap = PendingIntent.getActivity(c,id,launch,PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c,CHANNEL) else Notification.Builder(c)
            return try {
                nm.notify(id,b.setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle(title).setContentText(text).setContentIntent(tap).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE).build()); true
            } catch (_: SecurityException) { false }
        }
        @Synchronized private fun runCheck(c: Context) {
            val p = prefs(c); val now = System.currentTimeMillis(); val today = AutomationPolicy.day(now)
            if (!active(c)) return
            val outcomes = mutableListOf<String>()
            if (!allowed(c)) outcomes.add("Notifications blocked by Android") else {
                if (p.getBoolean("due",false) && p.getString("lastDueNotice","") != today) {
                    try {
                        val counts = dueCounts(c,today)
                        val count = counts.values.sum()
                        if (count == 0) { outcomes.add("No due records at check time"); manager(c).cancel(DUE) }
                        else if (notify(c,DUE,"LifeLedger · Due review","Open LifeLedger to review due tasks, payments and recurring entries.")) {
                            p.edit().putString("lastDueNotice",today).apply(); outcomes.add("Due review notification posted")
                        } else outcomes.add("Due notification not posted")
                    } catch (_: Exception) { outcomes.add("Ledger review unavailable; will retry at next check") }
                } else if (p.getBoolean("due",false)) outcomes.add("Due reminder already posted today")
                val frequency = p.getString("frequency","off") ?: "off"
                if (AutomationPolicy.backupDue(frequency,p.getString("lastBackupNotice",null),now)) {
                    if (notify(c,BACKUP,"LifeLedger · Backup review","Open LifeLedger to create your encrypted backup.")) {
                        p.edit().putString("lastBackupNotice",today).apply(); outcomes.add("Backup reminder posted (no upload)")
                    } else outcomes.add("Backup reminder not posted")
                } else if (frequency != "off") outcomes.add("Backup reminder not due")
            }
            p.edit().putLong("last",now).putString("outcome",outcomes.joinToString("; ")).apply()
        }
    }
    override fun onReceive(c: Context, intent: Intent) {
        if (intent.action in setOf(Intent.ACTION_BOOT_COMPLETED,Intent.ACTION_MY_PACKAGE_REPLACED,Intent.ACTION_TIMEZONE_CHANGED,Intent.ACTION_TIME_CHANGED)) { schedule(c); return }
        if (intent.action != ACTION || !active(c)) return
        // Re-arm before reading. Inexact alarm can be delayed by Android.
        schedule(c)
        val pendingResult = goAsync(); val app = c.applicationContext
        Thread { try { runCheck(app) } finally { pendingResult.finish() } }.start()
    }
}
