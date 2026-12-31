package com.vikneshraj.vikneshrajd

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.TextPaint
import android.text.TextUtils
import java.io.ByteArrayOutputStream
import java.text.NumberFormat
import java.util.Locale

/** Summary-only PDF. All financial data stays on the device. */
object ReportPdf {
    private const val INK = 0xFF10274A.toInt()
    private const val MINT = 0xFFC8E8D8.toInt()
    private const val CORAL = 0xFFF8D5C7.toInt()
    private const val LILAC = 0xFFDCD6F6.toInt()
    private const val PAPER = 0xFFF0F5FC.toInt()
    fun generate(data: Map<*, *>): ByteArray {
        val period = data["period"] as? String ?: error("Missing period")
        require(Regex("^[0-9]{4}(-[0-9]{2})?$").matches(period))
        val buckets = data["buckets"] as? List<*> ?: error("Missing buckets")
        val categories = data["categories"] as? List<*> ?: error("Missing categories")
        require(buckets.size <= 31 && categories.size <= 2000)
        fun number(map: Map<*, *>, key: String): Long = (map[key] as? Number)?.toLong() ?: error("Invalid report value")
        val format = NumberFormat.getNumberInstance(Locale("en", "IN")).apply { minimumFractionDigits = 2; maximumFractionDigits = 2 }
        fun money(paise: Long) = format.format(java.math.BigDecimal.valueOf(paise, 2))
        fun fraction(value: Long, maximum: Long): Float =
            if (maximum <= 0L) 0f else (value.toDouble() / maximum).coerceIn(0.0, 1.0).toFloat()
        val incomeColor = 0xFF047F76.toInt()
        val expenseColor = 0xFFCA4C23.toInt()
        val pdf = PdfDocument()
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG)
        var page: PdfDocument.Page? = null
        var index = 0
        var y = 0f
        fun box(c: Canvas,x: Float,top: Float,w: Float,h: Float,color: Int) { paint.color=color; paint.style=Paint.Style.FILL; c.drawRect(x,top,x+w,top+h,paint) }
        fun text(c: Canvas, value: String, x: Float, baseline: Float, size: Float = 11f, color: Int = INK, bold: Boolean = false, max: Float = 515f) {
            paint.color=color; paint.textSize=size; paint.style=Paint.Style.FILL
            paint.typeface=if(bold) Typeface.create("sans-serif",Typeface.BOLD) else Typeface.create("sans-serif",Typeface.NORMAL)
            c.drawText(TextUtils.ellipsize(value.replace('\n',' ').replace('\r',' '),paint,max,TextUtils.TruncateAt.END).toString(),x,baseline,paint)
        }
        fun finish(){ val p=page ?: return; text(p.canvas,"LifeLedger  /  Private financial report",40f,810f,9f);text(p.canvas,"Page $index",500f,810f,9f,max=55f);pdf.finishPage(p);page=null }
        fun start(){finish();index++;page=pdf.startPage(PdfDocument.PageInfo.Builder(595,842,index).create());val c=page!!.canvas;box(c,0f,0f,595f,95f,INK);text(c,"LIFELEDGER / FINANCIAL EDITION",40f,33f,11f,MINT,true);text(c,"Analytics · $period",40f,68f,25f,Color.WHITE,true);y=120f}
        fun ensure(height: Float){if(y+height>780f)start()}
        fun heading(title: String){ensure(44f);text(page!!.canvas,title,40f,y+15f,16f,INK,true);y+=28f}
        fun line(label:String,value:String,color:Int=PAPER){ensure(25f);val c=page!!.canvas;box(c,40f,y,515f,23f,color);text(c,label,48f,y+16f,11f,max=300f);text(c,value,365f,y+16f,11f,INK,true,max=181f);y+=25f}
        try {
            start()
            line("Income (INR)",money(number(data,"income")),MINT)
            line("Expenses (INR)",money(number(data,"expense")),CORAL)
            line("Net cash flow (INR)",money(number(data,"net")),LILAC)
            line("Recorded entries",number(data,"count").toString())
            line("Days with entries",number(data,"activeDays").toString())
            y+=14f
            heading("Income vs expenses (same scale)")
            val income = number(data,"income")
            val expense = number(data,"expense")
            val maxFlow = maxOf(income, expense, 1L)
            for ((label, value, color) in listOf(Triple("Income", income, incomeColor), Triple("Expenses", expense, expenseColor))) {
                ensure(37f)
                val c = page!!.canvas
                text(c,label,40f,y+12f,11f,INK,true,max=142f)
                text(c,money(value),365f,y+12f,11f,INK,true,max=190f)
                box(c,40f,y+17f,515f,10f,PAPER)
                box(c,40f,y+17f,515f*fraction(value,maxFlow),10f,color)
                y+=36f
            }
            y+=8f
            heading("Cash flow by interval (INR)")
            val peak = buckets.map { it as Map<*, *> }.maxOfOrNull { maxOf(number(it,"income"), number(it,"expense")) }?.coerceAtLeast(1L) ?: 1L
            for (item in buckets) {
                val b=item as? Map<*,*> ?: error("Invalid interval")
                ensure(44f);val c=page!!.canvas
                box(c,40f,y,515f,40f,PAPER)
                text(c,b["key"].toString(),48f,y+15f,11f,INK,true,max=110f)
                text(c,"In: ${money(number(b,"income"))}",168f,y+15f,10f,max=175f)
                text(c,"Out: ${money(number(b,"expense"))}",352f,y+15f,10f,max=195f)
                text(c,"Net: ${money(number(b,"net"))}   /   ${number(b,"count")} entries",48f,y+31f,10f,max=495f)
                box(c,168f,y+18f,173f*fraction(number(b,"income"),peak),5f,incomeColor)
                box(c,352f,y+18f,173f*fraction(number(b,"expense"),peak),5f,expenseColor)
                y+=43f
            }
            y+=12f;heading("Spending by category (INR)")
            if(categories.isEmpty())line("No recorded expenses","0.00")
            val total=number(data,"expense").coerceAtLeast(1L)
            val palette = intArrayOf(0xFF1264CA.toInt(), 0xFF047F76.toInt(), 0xFF9434AF.toInt(), 0xFFC34E21.toInt(), 0xFFAD2674.toInt(), 0xFF776000.toInt(), 0xFF374AB4.toInt(), 0xFF397B18.toInt())
            for((categoryIndex,item) in categories.withIndex()){val cat=item as? Map<*,*> ?: error("Invalid category");val v=number(cat,"value");ensure(39f);val c=page!!.canvas;line(cat["name"].toString(),"${money(v)}  ·  ${String.format(Locale.ROOT, "%.1f%%", fraction(v,total)*100)}");box(c,40f,y,515f,8f,PAPER);box(c,40f,y,515f*fraction(v,total),8f,palette[categoryIndex % palette.size]);y+=13f}
            ensure(46f);text(page!!.canvas,"Recorded entries only. Internal transfers excluded.",40f,y+14f,10f);text(page!!.canvas,"Unencrypted summary; store privately. Zero is not proof of no activity.",40f,y+28f,9f)
            finish()
            return ByteArrayOutputStream().use { out -> pdf.writeTo(out);out.toByteArray() }
        } finally { if(page!=null) finish();pdf.close() }
    }
}
