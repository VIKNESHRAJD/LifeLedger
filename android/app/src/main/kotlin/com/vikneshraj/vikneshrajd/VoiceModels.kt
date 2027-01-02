package com.vikneshraj.vikneshrajd

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.net.URL
import java.security.MessageDigest
import java.util.zip.GZIPInputStream
import javax.net.ssl.HttpsURLConnection

/** Models only. The installer never receives audio, transcripts or account data. */
internal class VoiceModels(private val directory: File) {
    internal data class Pack(val name: String, val sha: String, val packedLimit: Long, val rawLimit: Long)

    companion object {
        private const val REVISION = "444b8ff30da9237f4b0e9532bf483d158dde40cb"
        private const val BASE = "https://huggingface.co/TelegramMessenger/TinyASR/resolve/" + REVISION + "/models/"
        private const val MIB = 1024L * 1024L
        val EN = Pack("en-ru-uk.tzf", "5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53", 40*MIB, 80*MIB)
        val TA = Pack("ta-te-kn-ml.tzf", "650a602c38c3472f0edc7aed79419fa059dc1b8887dc2e49e2333503add04853", 45*MIB, 80*MIB)
        val VAD = Pack("silero_vad.onnx", "4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13", 4*MIB, 8*MIB)
        val LID = Pack("tinylid.bin", "40237963d6012b31ac8a62a3efe887f0a1a1a07ed6dd99bf0b3e48b739029876", 6*MIB, 16*MIB)
        fun required(mode: String): List<Pack> = when (mode) {
            "en" -> listOf(VAD, EN)
            "ta" -> listOf(VAD, TA)
            "auto" -> listOf(VAD, EN, TA, LID)
            else -> throw IllegalArgumentException("Unknown voice language")
        }
    }

    private fun file(pack: Pack) = File(directory, pack.name + ".gz")
    private fun present(pack: Pack): Boolean = file(pack).let {
        it.isFile && it.length() in 1L..pack.packedLimit
    }
    fun ready(mode: String): Boolean = required(mode).all(::present)

    private fun hash(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().buffered().use { stream ->
            val buffer = ByteArray(65536)
            while (true) {
                val n = stream.read(buffer)
                if (n < 0) break
                digest.update(buffer, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
    }
    private fun verified(pack: Pack): Boolean = present(pack) && hash(file(pack)) == pack.sha

    fun install(mode: String) {
        if (!directory.isDirectory && !directory.mkdirs()) throw IOException("Model storage unavailable")
        for (pack in required(mode)) {
            if (!verified(pack)) download(pack)
        }
    }

    private fun download(pack: Pack) {
        val temp = File.createTempFile("download-", ".part", directory)
        try {
            var url = URL(BASE + pack.name + ".gz")
            var completed = false
            for (step in 0..6) {
                if (url.protocol != "https" || url.userInfo != null) throw IOException("Unsafe model redirect")
                val connection = url.openConnection() as HttpsURLConnection
                try {
                    connection.instanceFollowRedirects = false
                    connection.connectTimeout = 20000
                    connection.readTimeout = 30000
                    connection.setRequestProperty("Accept-Encoding", "identity")
                    val code = connection.responseCode
                    if (code in listOf(301, 302, 303, 307, 308)) {
                        url = URL(url, connection.getHeaderField("Location") ?: throw IOException("Missing redirect"))
                        continue
                    }
                    if (code != 200 || connection.contentLengthLong > pack.packedLimit) {
                        throw IOException("Model download rejected")
                    }
                    connection.inputStream.buffered().use { input ->
                        FileOutputStream(temp).use { output ->
                            copyBounded(input, output, pack.packedLimit)
                            output.fd.sync()
                        }
                    }
                    completed = true
                    break
                } finally {
                    connection.disconnect()
                }
            }
            if (!completed || hash(temp) != pack.sha) throw IOException("Model checksum mismatch")
            // Android's rename(2) replaces a file atomically in the same app-private directory.
            if (!temp.renameTo(file(pack))) throw IOException("Model installation failed")
        } finally {
            temp.delete()
        }
    }

    fun unpack(pack: Pack, target: File): File {
        if (!verified(pack)) throw IOException("Missing or damaged model. Reinstall it.")
        val output = File(target, pack.name)
        GZIPInputStream(file(pack).inputStream().buffered()).use { input ->
            output.outputStream().buffered().use { stream ->
                copyBounded(input, stream, pack.rawLimit)
            }
        }
        return output
    }

    fun scratch(): File {
        if (!directory.isDirectory && !directory.mkdirs()) throw IOException("Model storage unavailable")
        val temp = File.createTempFile("inference-", ".tmp", directory)
        if (!temp.delete() || !temp.mkdir()) throw IOException("Temporary model storage unavailable")
        return temp
    }

    fun clear() {
        if (directory.exists() && !directory.deleteRecursively()) throw IOException("Unable to remove models")
    }

    private fun copyBounded(input: java.io.InputStream, output: java.io.OutputStream, limit: Long) {
        val buffer = ByteArray(65536)
        var size = 0L
        while (true) {
            val n = input.read(buffer)
            if (n < 0) break
            size += n
            if (size > limit) throw IOException("Model size limit exceeded")
            output.write(buffer, 0, n)
        }
        if (size == 0L) throw IOException("Empty model file")
    }
}
