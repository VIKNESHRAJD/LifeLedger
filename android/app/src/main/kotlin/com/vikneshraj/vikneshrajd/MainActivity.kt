package com.vikneshraj.vikneshrajd

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import android.view.WindowManager
import android.provider.OpenableColumns
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val vaultCode = 4213
    private var voiceBridge: VoiceBridge? = null

    override fun onPause() {
        voiceBridge?.cancel()
        super.onPause()
    }

    override fun onDestroy() {
        voiceBridge?.close()
        voiceBridge = null
        super.onDestroy()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        voiceBridge?.close()
        voiceBridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }
    private var pending: MethodChannel.Result? = null
    private var payload: ByteArray? = null
    private val saveCode = 4211
    private val openCode = 4212
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voiceBridge?.close()
        voiceBridge = VoiceBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        MeridianPdf.register(flutterEngine.dartExecutor.binaryMessenger)
        SeleneBridge.register(this, flutterEngine.dartExecutor.binaryMessenger)
        AetherVault.register(flutterEngine.dartExecutor.binaryMessenger)
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/luna").setMethodCallHandler { call, result ->
            if (android.os.Build.VERSION.SDK_INT < 23) {
                result.error("LUNA_UNSUPPORTED", "Secure Luna storage requires Android 6 or later", null)
            } else {
                try {
                    when (call.method) {
                        "read" -> result.success(LunaVault.read(this))
                        "write" -> {
                            val raw = call.arguments as? String ?: throw IllegalArgumentException("Expected journal data")
                            LunaVault.write(this, raw)
                            result.success(null)
                        }
                        "clear" -> {
                            LunaVault.clear(this)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("LUNA_STORAGE", "Secure cycle storage operation failed", null)
                }
            }
        }

        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/moments").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(MomentsReminderReceiver.status(this))
                    "update" -> {
                        val active = call.argument<Boolean>("enabled") ?: false
                        val hour = call.argument<Number>("hour")?.toInt() ?: 20
                        val minute = call.argument<Number>("minute")?.toInt() ?: 0
                        result.success(MomentsReminderReceiver.update(this, active, hour, minute))
                    }
                    "permission" -> {
                        if (android.os.Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED &&
                            shouldShowRequestPermissionRationale(android.Manifest.permission.POST_NOTIFICATIONS)) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 4311)
                        } else if (android.os.Build.VERSION.SDK_INT >= 26) {
                            startActivity(android.content.Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName))
                        } else {
                            startActivity(android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:" + packageName)))
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("MOMENTS_REMINDER", "Could not update daily reminder", null)
            }
        }

        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/scholar_reminders").setMethodCallHandler { call, result ->
            if (call.method != "update") { result.notImplemented() }
            else {
                try {
                    val due = call.argument<Number>("due")?.toLong() ?: 0L
                    val done = call.argument<Boolean>("done") ?: false
                    val message = ScholarReminderReceiver.update(this, call.argument<String>("id") ?: "", due, call.argument<String>("repeat") ?: "Never", done)
                    if (!done && due > System.currentTimeMillis() && android.os.Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 4290)
                    }
                    result.success(message)
                } catch (e: Exception) { result.error("SCHOLAR_REMINDER", "Unable to schedule task reminder", null) }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/receipt_ocr").setMethodCallHandler { call, result ->
            if (call.method == "recognize") ReceiptOcr.recognize(this, call.arguments as? ByteArray, result)
            else result.notImplemented()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/report_pdf").setMethodCallHandler { call, result ->
            if (call.method != "generate") {
                result.notImplemented()
            } else {
                val arguments = call.arguments as? Map<*, *>
                if (arguments == null) {
                    result.error("REPORT", "Invalid report arguments", null)
                } else {
                    Thread {
                        try {
                            val bytes = ReportPdf.generate(arguments)
                            runOnUiThread { result.success(bytes) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("REPORT", "Unable to generate report", null) }
                        }
                    }.start()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/automation").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(AutomationReceiver.status(this))
                    "permission" -> {
                        if (android.os.Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),4254)
                        } else {
                            if (android.os.Build.VERSION.SDK_INT >= 26) {
                                startActivity(android.content.Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(android.provider.Settings.EXTRA_APP_PACKAGE,packageName))
                            } else {
                                startActivity(android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:" + packageName)))
                            }
                        }
                        result.success(null)
                    }
                    "configure" -> {
                        val due = call.argument<Boolean>("due") ?: false
                        val frequency = call.argument<String>("frequency") ?: "off"
                        val hour = call.argument<Int>("hour") ?: 9
                        if ((due || frequency != "off") && !AutomationReceiver.allowed(this)) {
                            result.error("NOTIFICATION_PERMISSION","Allow notifications and try saving again.",null)
                        } else {
                            AutomationReceiver.configure(this,due,frequency,hour)
                            result.success(AutomationReceiver.status(this))
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) { result.error("AUTOMATION","Could not complete automation operation.",null) }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/privacy").setMethodCallHandler { call, result ->
            if (call.method != "status") {
                result.notImplemented()
            } else {
                try {
                    val keyguard = getSystemService(android.content.Context.KEYGUARD_SERVICE) as android.app.KeyguardManager
                    result.success(mapOf(
                        "deviceSecure" to keyguard.isDeviceSecure,
                        "secureWindow" to ((window.attributes.flags and android.view.WindowManager.LayoutParams.FLAG_SECURE) != 0),
                        "backupDisabled" to ((applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_ALLOW_BACKUP) == 0),
                        "cleartextBlocked" to (if (android.os.Build.VERSION.SDK_INT >= 23) !android.security.NetworkSecurityPolicy.getInstance().isCleartextTrafficPermitted else null)
                    ))
                } catch (e: Exception) {
                    result.error("PRIVACY_STATUS", "Privacy status unavailable", null)
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/reminders").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "enable" -> {
                        if (android.os.Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 4204)
                            result.success("Permission requested. After granting it, tap Enable again.")
                        } else if (!DailyReviewReceiver.allowed(this)) {
                            result.success("Notifications are disabled. Enable them in Android Settings first.")
                        } else {
                            DailyReviewReceiver.enable(this)
                            result.success("Daily review enabled for approximately 9 AM. Android may delay it.")
                        }
                    }
                    "disable" -> { DailyReviewReceiver.disable(this); result.success("Daily review disabled.") }
                    "status" -> result.success(if (DailyReviewReceiver.enabled(this)) "Daily review enabled; notifications allowed: " + DailyReviewReceiver.allowed(this) else "Daily review disabled.")
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("REMINDER", e.message, null) }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lifeledger/documents").setMethodCallHandler { call, result ->
            if (pending != null) { result.error("BUSY", "A file dialog is already open", null); return@setMethodCallHandler }
            try {
                when (call.method) {
                    "save" -> {
                        val bytes = call.argument<ByteArray>("bytes") ?: error("Missing bytes")
                        val name = call.argument<String>("name") ?: error("Missing name")
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        pending = result; payload = bytes
                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE); type = mime; putExtra(Intent.EXTRA_TITLE, name)
                        }, saveCode)
                    }
                    "openVault" -> {
                        pending = result
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE); type = "*/*"
                        }, vaultCode)
                    }
                    "open" -> {
                        pending = result
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE); type = "*/*"
                        }, openCode)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { pending = null; payload = null; result.error("PICKER", e.message, null) }
        }
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != saveCode && requestCode != openCode && requestCode != vaultCode) return
        val reply = pending ?: return
        val bytes = payload
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            pending = null; payload = null
            reply.success(if (requestCode == saveCode) false else null); return
        }
        val uri = data.data!!
        Thread {
            try {
                val answer: Any = if (requestCode == saveCode) {
                    val content = bytes ?: error("No file content")
                    contentResolver.openOutputStream(uri, "wt")?.use { it.write(content) } ?: error("Unable to write file")
                    true
                } else {
                    val content = contentResolver.openInputStream(uri)?.use { stream ->
                        val out = java.io.ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        var count: Int
                        while (stream.read(buffer).also { count = it } != -1) {
                            if (out.size() + count > (if (requestCode == vaultCode) 4 else 20) * 1024 * 1024) error("Selected file exceeds the size limit")
                            out.write(buffer, 0, count)
                        }
                        out.toByteArray()
                    } ?: error("Unable to read file")
                    if (requestCode == vaultCode) {
                        val name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                            if (cursor.moveToFirst()) cursor.getString(0) else null
                        } ?: "document.bin"
                        mapOf("name" to name, "bytes" to content)
                    } else content
                }
                runOnUiThread { pending = null; payload = null; reply.success(answer) }
            } catch (e: Exception) {
                runOnUiThread { pending = null; payload = null; reply.error("FILE", e.message, null) }
            }
        }.start()
    }
}
