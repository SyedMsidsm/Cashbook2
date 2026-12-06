package com.abulhasan.cashbook.widgets

import android.content.Context
import android.view.View
import android.widget.RemoteViews
import com.abulhasan.cashbook.R
import com.abulhasan.cashbook.backup.BackupState
import java.time.LocalDate
import java.time.ZoneId

// Group 3: transfer, cash, search and names, backup, the bin, repeats and
// files (W15 to W28).

/** A widget that is only a button, or a row of them. */
abstract class ButtonWidget(layout: Int, private vararg val taps: Pair<Int, String>) :
    CashWidget(layout) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        for ((view, what) in taps) views.opens(context, view, what)
    }
}

/** W15 */
class TransferButtonWidget :
    ButtonWidget(R.layout.widget_transfer_button, R.id.widget_root to "transfer")

/** W17 */
class CashButtonWidget : ButtonWidget(R.layout.widget_cash_button, R.id.widget_root to "cash")

/** W19 */
class SearchWidget : ButtonWidget(R.layout.widget_search_bar, R.id.widget_root to "search")

/** W27: this month, as a PDF; the app asks which dates, after the PIN. */
class PdfButtonWidget : ButtonWidget(R.layout.widget_pdf_button, R.id.widget_root to "pdf")

/** W28 */
class FilesWidget : ButtonWidget(
    R.layout.widget_files,
    R.id.widget_pdf to "pdf",
    R.id.widget_excel to "excel",
    R.id.widget_import to "import",
)

/** W16: the two accounts of the newest transfer, one tap from another. */
class UsualTransferWidget : CashWidget(R.layout.widget_transfer) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val transfer = MoreData.transfer(WidgetStore.read(context))
        views.setTextViewText(
            R.id.widget_words1,
            if (transfer == null) "Transfer between accounts"
            else "${transfer.fromName} → ${transfer.toName}",
        )
        val what = transfer?.let { "transfer:${it.from}:${it.to}" } ?: "transfer"
        views.opens(context, R.id.widget_root, what)
        views.opens(context, R.id.widget_action, what)
    }
}

/** The three rows that the list widgets share. */
private class Slot(
    val box: Int,
    val words: Int,
    val under: Int,
    val moneyIn: Int,
    val moneyOut: Int,
)

private val slots = listOf(
    Slot(R.id.widget_row1, R.id.widget_words1, R.id.widget_time1, R.id.widget_in1, R.id.widget_out1),
    Slot(R.id.widget_row2, R.id.widget_words2, R.id.widget_time2, R.id.widget_in2, R.id.widget_out2),
    Slot(R.id.widget_row3, R.id.widget_words3, R.id.widget_time3, R.id.widget_in3, R.id.widget_out3),
)

private fun RemoteViews.rows(rows: List<MoreData.Row>) {
    for ((i, slot) in slots.withIndex()) {
        val row = rows.getOrNull(i)
        setViewVisibility(slot.box, if (row == null) View.GONE else View.VISIBLE)
        if (row == null) continue
        setTextViewText(slot.words, row.words)
        setTextViewText(slot.under, row.under)
        // One green and one red text, so the colour follows the theme.
        setTextViewText(if (row.income) slot.moneyIn else slot.moneyOut, row.amount)
        setViewVisibility(slot.moneyIn, if (row.income) View.VISIBLE else View.GONE)
        setViewVisibility(slot.moneyOut, if (row.income) View.GONE else View.VISIBLE)
    }
}

/** "Nothing here" in place of the rows. */
private fun RemoteViews.empty(none: Boolean, words: String) {
    setViewVisibility(R.id.widget_none, if (none) View.VISIBLE else View.GONE)
    setTextViewText(R.id.widget_none, words)
}

/** W18: the last cash count. */
class CashCountWidget : CashWidget(R.layout.widget_cash) {
    private val notes = listOf(
        Triple(R.id.widget_row1, R.id.widget_words1, R.id.widget_amount1),
        Triple(R.id.widget_row2, R.id.widget_words2, R.id.widget_amount2),
        Triple(R.id.widget_row3, R.id.widget_words3, R.id.widget_amount3),
    )

    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val cash = MoreData.cash(WidgetStore.read(context), LocalDate.now(), ZoneId.systemDefault())
        views.setTextViewText(R.id.widget_label, cash.counted)
        for ((i, row) in notes.withIndex()) {
            val (box, words, amount) = row
            val note = cash.notes.getOrNull(i)
            views.setViewVisibility(box, if (note == null) View.GONE else View.VISIBLE)
            if (note == null) continue
            views.setTextViewText(words, note.words)
            views.setTextViewText(amount, note.amount)
        }
        val more = cash.notes.size - notes.size
        views.setViewVisibility(R.id.widget_more, if (more > 0) View.VISIBLE else View.GONE)
        views.setTextViewText(R.id.widget_more, "and $more more")
        views.empty(cash.notes.isEmpty(), "Nothing counted")
        views.setTextViewText(R.id.widget_balance, cash.total)
        views.opens(context, R.id.widget_root, "cash")
    }
}

/** W20: a tap on a name starts an entry with it filled in. */
class NamesWidget : CashWidget(R.layout.widget_names) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val names = MoreData.names(WidgetStore.read(context))
        // Income on the top row, expense under it.
        for ((row, income) in listOf(R.id.widget_chips1 to true, R.id.widget_chips2 to false)) {
            views.removeAllViews(row)
            for (name in names.filter { it.income == income }) {
                val layout = if (income) R.layout.widget_chip_in else R.layout.widget_chip_out
                val chip = RemoteViews(context.packageName, layout)
                chip.setTextViewText(R.id.widget_chip, "${if (income) "+" else "−"} ${name.name}")
                chip.opens(
                    context,
                    R.id.widget_chip,
                    "name:${if (income) "in" else "out"}:${name.name}",
                )
                views.addView(row, chip)
            }
        }
        views.opens(context, R.id.widget_root, "home")
    }
}

private fun backupNow(context: Context): MoreData.Backup {
    val state = BackupState(context)
    return MoreData.backup(
        state.connected,
        state.lastSuccess,
        state.checked,
        state.problem != null,
        LocalDate.now(),
        ZoneId.systemDefault(),
    )
}

/** The tick, or the warning. */
private fun RemoteViews.mark(good: Boolean) {
    setViewVisibility(R.id.widget_good, if (good) View.VISIBLE else View.GONE)
    setViewVisibility(R.id.widget_bad, if (good) View.GONE else View.VISIBLE)
}

/** W21: is the cash book safe? */
class BackupStatusWidget : CashWidget(R.layout.widget_backup) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val backup = backupNow(context)
        views.mark(backup.good)
        views.setTextViewText(R.id.widget_words1, backup.title)
        views.setTextViewText(R.id.widget_time1, backup.under)
        views.opens(context, R.id.widget_root, "backup")
    }
}

/** W22: the same, with a way to Backup and Restore. */
class BackupBarWidget : CashWidget(R.layout.widget_backup_bar) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val backup = backupNow(context)
        views.mark(backup.good)
        views.setTextViewText(R.id.widget_words1, backup.title)
        views.setTextViewText(R.id.widget_time1, backup.under)
        views.opens(context, R.id.widget_root, "backup")
        views.opens(context, R.id.widget_action, "backup")
    }
}

/** W23: how many are in the bin. */
class BinButtonWidget : CashWidget(R.layout.widget_bin_button) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val bin = MoreData.bin(WidgetStore.read(context), LocalDate.now())
        views.setTextViewText(R.id.widget_root, "Bin · ${bin.count}")
        views.opens(context, R.id.widget_root, "bin")
    }
}

/** W24: what will be erased soonest. Restoring stays inside the app. */
class BinSoonWidget : CashWidget(R.layout.widget_bin) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val bin = MoreData.bin(WidgetStore.read(context), LocalDate.now())
        views.rows(bin.soonest)
        views.empty(bin.soonest.isEmpty(), "Nothing has been deleted")
        views.opens(context, R.id.widget_root, "bin")
    }
}

/** W25: the next repeat. */
class NextRepeatWidget : CashWidget(R.layout.widget_next_repeat) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val next = MoreData.repeats(WidgetStore.read(context), LocalDate.now()).firstOrNull()
        views.setTextViewText(R.id.widget_words1, next?.words ?: "No repeats")
        views.setTextViewText(R.id.widget_time1, next?.under ?: "")
        val used = if (next?.income == true) R.id.widget_in1 else R.id.widget_out1
        views.setTextViewText(used, next?.amount ?: "")
        views.setViewVisibility(R.id.widget_in1, if (next?.income == true) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_out1, if (next?.income == false) View.VISIBLE else View.GONE)
        views.opens(context, R.id.widget_root, "repeats")
    }
}

/** W26: the repeats coming up. */
class RepeatsWidget : CashWidget(R.layout.widget_repeats) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val repeats = MoreData.repeats(WidgetStore.read(context), LocalDate.now())
        views.rows(repeats)
        views.empty(repeats.isEmpty(), "No repeat entries")
        views.opens(context, R.id.widget_root, "repeats")
    }
}
