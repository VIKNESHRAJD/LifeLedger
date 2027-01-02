package com.vikneshraj.vikneshrajd

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import org.json.JSONArray

/** Foreground-only recording. PCM and transcript stay in memory; no cloud ASR fallback. */
internal class VoiceBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "lifeledger/voice")
    private val models = VoiceModels(File(activity.noBackupFilesDir, "tinyasr-v10"))
    private val worker = Executors.newSingleThreadExecutor()
    private var busy = false
    private var closed = false
    private var capture: Capture? = null

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                val mode = call.argument<String>("mode") ?: "en"
                when (call.method) {
                    "status" -> result.success(status())
                    "download" -> {
                        requireEngine()
                        VoiceModels.required(mode)
                        requireIdle()
                        work(result) { models.install(mode); status() }
                    }
                    "clear" -> {
                        requireIdle()
                        work(result) { models.clear(); status() }
                    }
                    "start" -> {
                        requireEngine()
                        requireIdle()
                        if (!models.ready(mode)) throw IllegalStateException("Download the selected models first.")
                        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4352)
                            result.success(false)
                        } else {
                            capture = Capture(mode).also { it.start() }
                            result.success(true)
                        }
                    }
                    "finish" -> finish(result)
                    "cancel" -> { cancel(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("VOICE", safeMessage(e), null)
            } catch (_: LinkageError) {
                result.error("VOICE_UNAVAILABLE", "Native voice engine unavailable on this device.", null)
            }
        }
    }

    private fun status(): Map<String, Boolean> = mapOf(
        "available" to VoiceNative.AVAILABLE,
        "en" to models.ready("en"),
        "ta" to models.ready("ta"),
        "auto" to models.ready("auto")
    )

    private fun requireEngine() {
        if (!VoiceNative.AVAILABLE) throw IllegalStateException("Voice engine requires a supported ARM64 build.")
    }

    private fun requireIdle() {
        if (busy || capture != null) throw IllegalStateException("A voice operation is already active.")
    }

    private fun safeMessage(e: Exception): String =
        if (e is IllegalStateException) e.message ?: "Voice operation failed."
        else "Voice operation failed. Check microphone permission, model integrity and storage."

    private fun work(result: MethodChannel.Result, action: () -> Any?) {
        busy = true
        worker.execute {
            try {
                val value = action()
                activity.runOnUiThread {
                    busy = false
                    if (!closed) result.success(value)
                }
            } catch (e: Exception) {
                activity.runOnUiThread {
                    busy = false
                    if (!closed) result.error("VOICE", safeMessage(e), null)
                }
            } catch (_: LinkageError) {
                activity.runOnUiThread {
                    busy = false
                    if (!closed) result.error("VOICE_UNAVAILABLE", "Voice engine unavailable.", null)
                }
            }
        }
    }

    private fun finish(result: MethodChannel.Result) {
        if (busy) throw IllegalStateException("Voice operation already active.")
        val current = capture ?: throw IllegalStateException("No recording in progress.")
        current.stop = true
        busy = true
        worker.execute {
            var value: Map<String, String>? = null
            var problem: String? = null
            try {
                current.thread.join(3000)
                if (current.thread.isAlive || current.failed || current.count < 1600 || current.cancelled) {
                    throw IllegalStateException("Recording cancelled, too short or unavailable.")
                }
                value = transcribe(current)
            } catch (e: Exception) {
                problem = safeMessage(e)
            } catch (_: LinkageError) {
                problem = "Native voice engine unavailable."
            } finally {
                // If a malfunctioning audio thread is still active, its finally block clears the buffer.
                if (current.thread.isAlive) current.cancelled = true
                if (!current.thread.isAlive) current.samples.fill(0)
                activity.runOnUiThread {
                    busy = false
                    if (capture === current) capture = null
                    if (!closed) {
                        if (current.cancelled || problem != null || value == null) {
                            result.error("VOICE", problem ?: "Recording cancelled.", null)
                        } else {
                            result.success(value)
                        }
                    }
                }
            }
        }
    }

    private fun transcribe(current: Capture): Map<String, String> {
        val scratch = models.scratch()
        try {
            val vad = models.unpack(VoiceModels.VAD, scratch)
            val language = if (current.mode == "auto") {
                val lid = models.unpack(VoiceModels.LID, scratch)
                VoiceNative.detect(lid.readBytes(), vad.readBytes(), current.samples, current.count).also {
                    if (it != "en" && it != "ta") {
                        throw IllegalStateException("Language uncertain. Choose English or Tamil and record again.")
                    }
                }
            } else current.mode
            if (current.cancelled) throw IllegalStateException("Recording cancelled.")
            val pack = if (language == "en") VoiceModels.EN else VoiceModels.TA
            val model = models.unpack(pack, scratch)
            if (current.cancelled) throw IllegalStateException("Recording cancelled.")
            val json = VoiceNative.recognize(model.absolutePath, vad.absolutePath, language, current.samples, current.count)
            val pieces = JSONArray(String(json, Charsets.UTF_8))
            val output = StringBuilder()
            for (i in 0 until pieces.length()) {
                val words = pieces.getJSONArray(i)
                for (j in 0 until words.length()) {
                    val word = words.getJSONObject(j)
                    val text = word.getString("text")
                    if (output.isNotEmpty() && !word.optBoolean("join", false)) output.append(' ')
                    output.append(text)
                }
            }
            val transcript = output.toString().trim()
            if (transcript.isEmpty()) throw IllegalStateException("No speech recognised. Try again.")
            return mapOf("language" to language, "text" to transcript)
        } finally {
            scratch.deleteRecursively()
        }
    }

    fun cancel() {
        val current = capture ?: return
        current.cancelled = true
        current.stop = true
        if (!busy && !current.thread.isAlive) {
            current.samples.fill(0)
            capture = null
        }
    }

    fun close() {
        closed = true
        cancel()
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    private inner class Capture(val mode: String) {
        val samples = ShortArray(30 * 16000)
        @Volatile var count = 0
        @Volatile var stop = false
        @Volatile var cancelled = false
        @Volatile var failed = false
        lateinit var thread: Thread
        @Suppress("MissingPermission") // checked immediately before start in the channel handler
        fun start() {
            val min = AudioRecord.getMinBufferSize(16000, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
            if (min <= 0) throw IllegalStateException("Microphone does not support 16 kHz audio.")
            val recorder = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, 16000,
                AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(min, 4096))
            try {
                if (recorder.state != AudioRecord.STATE_INITIALIZED) throw IllegalStateException("Microphone unavailable.")
                recorder.startRecording()
                if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) throw IllegalStateException("Microphone unavailable.")
                thread = Thread {
                    val deadline = SystemClock.elapsedRealtime() + 30000
                    try {
                        while (!stop && count < samples.size && SystemClock.elapsedRealtime() < deadline) {
                            val n = recorder.read(samples, count, minOf(1600, samples.size - count), AudioRecord.READ_NON_BLOCKING)
                            if (n < 0) { failed = true; break }
                            count += n
                            if (n == 0) Thread.sleep(15)
                        }
                    } catch (_: Exception) {
                        failed = true
                    } finally {
                        try { recorder.stop() } catch (_: Exception) {}
                        recorder.release()
                        if (cancelled) {
                            samples.fill(0)
                            activity.runOnUiThread { if (!busy && capture === this) capture = null }
                        }
                    }
                }.apply { name = "LifeLedgerVoiceCapture"; start() }
            } catch (e: Exception) {
                recorder.release()
                throw e
            }
        }
    }
}
