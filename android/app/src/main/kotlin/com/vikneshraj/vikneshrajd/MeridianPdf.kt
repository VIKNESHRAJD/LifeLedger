package com.vikneshraj.vikneshrajd

import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

object MeridianPdf {
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    fun register(bus: BinaryMessenger) {
        MethodChannel(bus, "lifeledger/meridian_pdf").setMethodCallHandler { call, result ->
            if (call.method != "build") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val period = call.argument<String>("period") ?: ""
            val lines = call.argument<List<String>>("lines") ?: emptyList()
            if (lines.size > 100010) {
                result.error("SIZE", "Statement too large", null)
                return@setMethodCallHandler
            }
            executor.execute {
                try {
                    val bytes = build(period, lines)
                    main.post { result.success(bytes) }
                } catch (e: Exception) {
                    main.post { result.error("PDF", "Could not generate statement", null) }
                }
            }
        }
    }

    private fun build(period: String, lines: List<String>): ByteArray {
        val pdf = PdfDocument()
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val navy = Color.rgb(23, 39, 58)
        val teal = Color.rgb(19, 103, 112)
        var number = 0
        var page: PdfDocument.Page? = null
        var y = 0f
        fun text(value: String, x: Float, top: Float, size: Float, color: Int, bold: Boolean = false) {
            paint.color = color
            paint.textSize = size
            paint.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            page!!.canvas.drawText(value, x, top, paint)
        }
        fun finish() {
            if (page != null) {
                text("LifeLedger  /  Personal records", 36f, 815f, 9f, navy)
                text("Page $number", 505f, 815f, 9f, navy)
                pdf.finishPage(page!!)
                page = null
            }
        }
        fun start() {
            finish()
            number++
            page = pdf.startPage(PdfDocument.PageInfo.Builder(595, 842, number).create())
            paint.color = navy
            page!!.canvas.drawRect(0f, 0f, 595f, 86f, paint)
            text("M E R I D I A N", 36f, 35f, 23f, Color.WHITE, true)
            text("Financial statement  /  INR", 36f, 60f, 13f, Color.WHITE)
            y = 112f
        }
        fun wrap(value: String, size: Float, color: Int, bold: Boolean = false) {
            paint.textSize = size
            paint.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            for (segment in value.split('\n')) {
                var rest = segment.replace(Regex("[\\r\\t]"), " ")
                if (rest.isEmpty()) { y += size + 6; continue }
                while (rest.isNotEmpty()) {
                    if (y > 780f) start()
                    paint.textSize = size
                    paint.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                    var count = paint.breakText(rest, true, 523f, null).coerceAtLeast(1)
                    if (count < rest.length && Character.isHighSurrogate(rest[count - 1])) count = (count - 1).coerceAtLeast(1)
                    text(rest.substring(0, count), 36f, y, size, color, bold)
                    y += size + 6
                    rest = rest.substring(count)
                }
            }
        }
        try {
            start()
            wrap(period, 11f, navy)
            y += 12
            for (line in lines) {
                val heading = line in listOf("SUMMARY", "CATEGORY BREAKDOWN", "TRANSACTIONS")
                if (heading) { y += 10; if (y > 750f) start() }
                wrap(line, if (heading) 13f else 11f, if (heading) teal else navy, heading)
                if (!heading) y += 3
            }
            finish()
            return ByteArrayOutputStream().use { output ->
                pdf.writeTo(output)
                output.toByteArray()
            }
        } finally {
            finish()
            pdf.close()
        }
    }
}
