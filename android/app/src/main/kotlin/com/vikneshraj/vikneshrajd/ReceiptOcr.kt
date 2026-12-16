package com.vikneshraj.vikneshrajd

import android.content.Context
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import com.googlecode.tesseract.android.TessBaseAPI
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

internal object ReceiptOcr {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    fun recognize(context: Context, bytes: ByteArray?, result: MethodChannel.Result) {
        if (bytes == null || bytes.isEmpty() || bytes.size > 4 * 1024 * 1024) {
            result.error("OCR_INPUT", "Choose a JPEG or PNG under 4 MiB.", null)
            return
        }
        val app = context.applicationContext
        worker.execute {
            try {
                val root = File(app.filesDir, "receipt_ocr_v1")
                val data = File(root, "tessdata")
                check(data.isDirectory || data.mkdirs())
                for (language in listOf("tam", "eng")) {
                    val model = File(data, "$language.traineddata")
                    if (!model.isFile || model.length() < 100000) {
                        val tmp = File(data, "$language.tmp")
                        app.assets.open("lifeledger_ocr/$language.traineddata").use { input ->
                            tmp.outputStream().use { input.copyTo(it) }
                        }
                        check(tmp.length() > 100000)
                        if (model.exists()) check(model.delete())
                        check(tmp.renameTo(model))
                    }
                }
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                check(bounds.outWidth > 0 && bounds.outHeight > 0)
                var sample = 1
                while (maxOf(bounds.outWidth, bounds.outHeight) / sample > 2400) sample *= 2
                val opts = BitmapFactory.Options().apply { inSampleSize = sample; inPreferredConfig = android.graphics.Bitmap.Config.ARGB_8888 }
                val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts) ?: error("Invalid image")
                try {
                    val tess = TessBaseAPI()
                    try {
                        check(tess.init(root.absolutePath, "tam+eng", TessBaseAPI.OEM_LSTM_ONLY))
                        tess.setPageSegMode(TessBaseAPI.PageSegMode.PSM_AUTO)
                        tess.setImage(bitmap)
                        val text = tess.getUTF8Text().orEmpty().take(24000)
                        main.post { result.success(text) }
                    } finally { tess.recycle() }
                } finally { bitmap.recycle() }
            } catch (_: Exception) {
                main.post { result.error("OCR_TAMIL", "Tamil OCR could not complete. Enter the details manually or retry with a clearer image.", null) }
            } catch (_: LinkageError) {
                main.post { result.error("OCR_NATIVE", "Tamil OCR engine is unavailable on this device.", null) }
            } catch (_: OutOfMemoryError) {
                main.post { result.error("OCR_MEMORY", "Image is too large. Try a smaller photo.", null) }
            }
        }
    }
}
