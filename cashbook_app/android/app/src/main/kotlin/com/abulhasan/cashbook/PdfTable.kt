package com.abulhasan.cashbook

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import java.io.File

// An A4 PDF table, then any totals: the cash book (Date, Details, Income,
// Expense) or Account Summary. The page says its column widths.
// Android lays out the text, so Urdu and the ₹ sign come out right.
object PdfTable {
    private const val WIDTH = 595
    private const val HEIGHT = 842
    private const val MARGIN = 28f
    private const val PAD = 4f

    private fun paint(size: Float, bold: Boolean = false) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        textSize = size
        color = Color.BLACK
        if (bold) typeface = Typeface.DEFAULT_BOLD
    }

    private val normal = paint(9.5f)
    private val strong = paint(9.5f, true)
    private val titlePaint = paint(15f, true)
    private val small = paint(9f)

    /** [right] is the side of the page the text should sit against. */
    private fun layout(text: String, paint: TextPaint, width: Float, right: Boolean): StaticLayout {
        val rtl = TextDirectionHeuristics.FIRSTSTRONG_LTR.isRtl(text, 0, text.length)
        return StaticLayout.Builder
            .obtain(text, 0, text.length, paint, (width - 2 * PAD).toInt())
            .setTextDirection(if (rtl) TextDirectionHeuristics.RTL else TextDirectionHeuristics.LTR)
            // "Normal" is the side the language starts on.
            .setAlignment(if (right != rtl) Layout.Alignment.ALIGN_OPPOSITE else Layout.Alignment.ALIGN_NORMAL)
            .build()
    }

    private fun draw(canvas: Canvas, text: StaticLayout, x: Float, y: Float) {
        canvas.save()
        canvas.translate(x + PAD, y)
        text.draw(canvas)
        canvas.restore()
    }

    fun write(page: Map<*, *>, file: File) {
        val rtl = page["rtl"] as Boolean
        val header = (page["header"] as List<*>).map { it as String }
        val rows = (page["rows"] as List<*>).map { row -> (row as List<*>).map { it as String } }
        val totals = (page["totals"] as List<*>).map { row -> (row as List<*>).map { it as String } }
        val full = WIDTH - 2 * MARGIN
        val columns = (page["widths"] as List<*>).map { (it as Number).toFloat() }
        val amountsFrom = (page["amountsFrom"] as Number).toInt()

        // In Urdu the columns run from right to left.
        val lefts = FloatArray(columns.size)
        var x = MARGIN
        for (i in if (rtl) columns.indices.reversed() else columns.indices) {
            lefts[i] = x
            x += columns[i]
        }
        // Amounts sit at the end of the line, words at its start.
        fun side(column: Int) = if (column >= amountsFrom) !rtl else rtl

        val shade = Paint().apply { color = Color.rgb(235, 235, 235) }
        val line = Paint().apply { color = Color.rgb(200, 200, 200) }
        val bottom = HEIGHT - MARGIN - 16

        val document = PdfDocument()
        try {
            var number = 0
            var current: PdfDocument.Page? = null
            var y = 0f

            fun finish() {
                val open = current ?: return
                draw(open.canvas, layout("$number", small, full, !rtl), MARGIN, HEIGHT - MARGIN - 6)
                document.finishPage(open)
                current = null
            }

            fun tableRow(canvas: Canvas, cells: List<String>, paint: TextPaint, shaded: Boolean) {
                val laid = cells.mapIndexed { i, text -> layout(text, paint, columns[i], side(i)) }
                val height = laid.maxOf { it.height } + 2 * PAD
                if (shaded) canvas.drawRect(MARGIN, y, MARGIN + full, y + height, shade)
                laid.forEachIndexed { i, text -> draw(canvas, text, lefts[i], y + PAD) }
                y += height
                canvas.drawLine(MARGIN, y, MARGIN + full, y, line)
            }

            fun newPage(): Canvas {
                finish()
                number++
                val open = document.startPage(PdfDocument.PageInfo.Builder(WIDTH, HEIGHT, number).create())
                current = open
                y = MARGIN
                for ((text, paint) in listOf(page["title"] as String to titlePaint, page["subtitle"] as String to small)) {
                    val laid = layout(text, paint, full, rtl)
                    draw(open.canvas, laid, MARGIN, y)
                    y += laid.height + 2
                }
                y += 6
                tableRow(open.canvas, header, strong, true)
                return open.canvas
            }

            var canvas = newPage()
            for (cells in rows) {
                val height = cells.indices.maxOf { layout(cells[it], normal, columns[it], side(it)).height } + 2 * PAD
                // A row taller than a whole page (a very long note) is drawn
                // once and runs off the bottom.
                if (y + height > bottom && y > MARGIN + 80) canvas = newPage()
                tableRow(canvas, cells, normal, false)
            }

            if (totals.isNotEmpty() && y + totals.size * 18 + 12 > bottom) canvas = newPage()
            y += 10
            for ((name, amount) in totals) {
                // The name beside the amount, at the end of the line.
                val nameWidth = 130f
                val amountWidth = 140f
                val amountLeft = if (rtl) MARGIN else MARGIN + full - amountWidth
                val nameLeft = if (rtl) MARGIN + amountWidth else amountLeft - nameWidth
                val a = layout(amount, strong, amountWidth, !rtl)
                val n = layout(name, strong, nameWidth, !rtl)
                draw(canvas, n, nameLeft, y)
                draw(canvas, a, amountLeft, y)
                y += maxOf(a.height, n.height) + 4
            }
            finish()
            file.outputStream().use { document.writeTo(it) }
        } finally {
            document.close()
        }
    }
}
