package com.vikneshraj.vikneshrajd

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

object AetherVault {
    private const val alias = "lifeledger.aether.v1"
    @Synchronized private fun key(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        check(create)
        return KeyGenerator.getInstance("AES", "AndroidKeyStore").run {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build())
            generateKey()
        }
    }
    fun register(bus: BinaryMessenger) {
        MethodChannel(bus, "lifeledger/aether", io.flutter.plugin.common.StandardMethodCodec.INSTANCE, bus.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                try {
                    val value = call.argument<String>("value")!!
                    val aad = call.argument<String>("domain")!!.toByteArray()
                    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                    when (call.method) {
                        "seal" -> {
                            cipher.init(Cipher.ENCRYPT_MODE, key(true))
                            check(cipher.iv.size == 12)
                            cipher.updateAAD(aad)
                            result.success(Base64.encodeToString(cipher.iv + cipher.doFinal(value.toByteArray()), Base64.NO_WRAP))
                        }
                        "open" -> {
                            val bytes = Base64.decode(value, Base64.NO_WRAP)
                            require(bytes.size >= 28)
                            cipher.init(Cipher.DECRYPT_MODE, key(false), GCMParameterSpec(128, bytes, 0, 12))
                            cipher.updateAAD(aad)
                            result.success(String(cipher.doFinal(bytes, 12, bytes.size - 12), Charsets.UTF_8))
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("VAULT", "Protected content unavailable on this device", null)
                }
            }
    }
}
