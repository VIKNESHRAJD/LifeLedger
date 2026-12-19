package com.vikneshraj.vikneshrajd

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Separate, device-bound, authenticated encryption for sensitive Luna records. */
object LunaVault {
    private const val KEY = "lifeledger_luna_v1"
    private const val MAX = 1024 * 1024
    private val header = byteArrayOf(76, 85, 78, 1)
    private fun file(c: Context) = AtomicFile(File(c.noBackupFilesDir, "luna-v1.enc"))
    private fun keys() = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    private fun key(create: Boolean): SecretKey {
        val store = keys()
        val existing = store.getKey(KEY, null)
        if (existing is SecretKey) return existing
        check(create)
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(KEY, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setRandomizedEncryptionRequired(true)
            .build())
        return generator.generateKey()
    }
    @Synchronized fun read(c: Context): String? {
        val f = file(c)
        if (!f.baseFile.exists() && !File(f.baseFile.path + ".bak").exists()) return null
        val bytes = f.openRead().use { stream ->
            check(stream.available() <= MAX + 64)
            stream.readBytes()
        }
        check(bytes.size in 32..(MAX+64) && bytes.copyOfRange(0,4).contentEquals(header))
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(false), GCMParameterSpec(128, bytes.copyOfRange(4,16)))
        cipher.updateAAD(header)
        return cipher.doFinal(bytes.copyOfRange(16,bytes.size)).toString(Charsets.UTF_8)
    }
    @Synchronized fun write(c: Context, raw: String) {
        val bytes = raw.toByteArray(Charsets.UTF_8)
        require(bytes.size <= MAX)
        val f = file(c)
        val exists = f.baseFile.exists() || File(f.baseFile.path + ".bak").exists()
        // Never silently overwrite a store whose key was lost or whose contents are corrupt.
        if (exists) read(c)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key(!exists))
        cipher.updateAAD(header)
        check(cipher.iv.size == 12)
        val payload = header + cipher.iv + cipher.doFinal(bytes)
        val out = f.startWrite()
        try {
            out.write(payload)
            f.finishWrite(out)
        } catch (e: Exception) {
            f.failWrite(out)
            throw e
        }
    }
    @Synchronized fun clear(c: Context) {
        val f = file(c)
        f.delete()
        check(!f.baseFile.exists() && !File(f.baseFile.path + ".bak").exists() && !File(f.baseFile.path + ".new").exists())
        keys().deleteEntry(KEY)
    }
}
