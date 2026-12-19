package com.vikneshraj.vikneshrajd

import android.app.Activity
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

object SeleneBridge {
    private fun prefs(a: Activity) = a.getSharedPreferences("lifeledger_selene_privacy", android.content.Context.MODE_PRIVATE)
    private fun enabled(a: Activity) = prefs(a).getBoolean("lock",false)
    private fun available(a: Activity): Boolean {
        if (Build.VERSION.SDK_INT < 30) return false
        val manager = a.getSystemService(BiometricManager::class.java) ?: return false
        return manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.DEVICE_CREDENTIAL) == BiometricManager.BIOMETRIC_SUCCESS
    }
    private fun verify(a: Activity, change: Boolean?, result: MethodChannel.Result) {
        if (!available(a)) { result.error("UNAVAILABLE","Configure a supported device screen lock first",null); return }
        if (Build.VERSION.SDK_INT < 30) { result.success(false); return }
        val prompt = BiometricPrompt.Builder(a)
            .setTitle("Unlock private space")
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.DEVICE_CREDENTIAL)
            .build()
        prompt.authenticate(CancellationSignal(),a.mainExecutor,object: BiometricPrompt.AuthenticationCallback(){
            override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult) {
                if (change != null && !prefs(a).edit().putBoolean("lock",change).commit()) {
                    result.error("SAVE","Unable to save privacy preference",null); return
                }
                result.success(true)
            }
            override fun onAuthenticationError(code: Int, text: CharSequence) { result.success(false) }
        })
    }
    fun register(a: Activity,bus: BinaryMessenger) {
        MethodChannel(bus,"lifeledger/selene_elite").setMethodCallHandler { call,result ->
            try {
                when(call.method) {
                    "privacy" -> result.success(mapOf("locked" to enabled(a),"available" to available(a)))
                    "unlock" -> if (enabled(a)) verify(a,null,result) else result.success(true)
                    "setLock" -> verify(a,call.argument<Boolean>("enabled") ?: throw IllegalArgumentException(),result)
                    "status" -> result.success(SeleneReminder.status(a))
                    "daily" -> result.success(SeleneReminder.updateDaily(a,call.argument<Boolean>("enabled")?:false,
                        call.argument<Number>("hour")?.toInt()?:20,call.argument<Number>("minute")?.toInt()?:0))
                    "forecast" -> result.success(SeleneReminder.updateForecast(a,call.argument<Number>("time")?.toLong()?:0L))
                    "permission" -> {
                        if (Build.VERSION.SDK_INT >= 33 && a.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                            a.requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),4523)
                        } else {
                            a.startActivity(android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:"+a.packageName)))
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) { result.error("SELENE","Private feature unavailable",null) }
        }
    }
}
