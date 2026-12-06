package com.abulhasan.cashbook.widgets

import android.content.Context
import android.view.View
import android.widget.RemoteViews
import com.abulhasan.cashbook.R
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

// Group 2: accounts, Account Summary and the calendars (W8 to W14).

private fun words(date: LocalDate, pattern: String) =
    date.format(DateTimeFormatter.ofPattern(pattern, Locale.US))

/** W8: one account, chosen when the widget is put on the screen. */
class AccountWidget : CashWidget(R.layout.widget_account) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val account = shown.accounts.firstOrNull { it.id == WidgetStore.chosen(context, id) }
        val gone = if (shown.accounts.isEmpty()) "Open Cash Book" else "Account deleted"
        views.setTextViewText(R.id.widget_account, account?.name ?: gone)
        views.setTextViewText(R.id.widget_balance, account?.balance ?: "")
        views.setViewVisibility(R.id.widget_add, if (account == null) View.GONE else View.VISIBLE)
        views.opens(context, R.id.widget_root, account?.let { "account:${it.id}" } ?: "home")
        if (account != null) views.opens(context, R.id.widget_add, "entry:${account.id}")
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        for (id in ids) WidgetStore.forget(context, id)
    }
}

/** W9: the accounts and their balances; a tap on one opens it. */
class AccountsWidget : CashWidget(R.layout.widget_accounts) {
    private val rows = listOf(
        Triple(R.id.widget_row1, R.id.widget_words1, R.id.widget_amount1),
        Triple(R.id.widget_row2, R.id.widget_words2, R.id.widget_amount2),
        Triple(R.id.widget_row3, R.id.widget_words3, R.id.widget_amount3),
        Triple(R.id.widget_row4, R.id.widget_words4, R.id.widget_amount4),
    )

    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        for ((i, row) in rows.withIndex()) {
            val (box, name, balance) = row
            val account = shown.accounts.getOrNull(i)
            views.setViewVisibility(box, if (account == null) View.GONE else View.VISIBLE)
            if (account == null) continue
            views.setTextViewText(name, account.name)
            views.setTextViewText(balance, account.balance)
            views.opens(context, box, "account:${account.id}")
        }
        val more = shown.accounts.size - rows.size
        views.setViewVisibility(R.id.widget_more, if (more > 0) View.VISIBLE else View.GONE)
        views.setTextViewText(R.id.widget_more, "and $more more")
        views.opens(context, R.id.widget_root, "home")
    }
}

/** W10: each account's month. No grand total, as in the app. */
class SummaryWidget : CashWidget(R.layout.widget_summary) {
    private data class Row(val box: Int, val name: Int, val income: Int, val expense: Int)

    private val rows = listOf(
        Row(R.id.widget_row1, R.id.widget_words1, R.id.widget_in1, R.id.widget_out1),
        Row(R.id.widget_row2, R.id.widget_words2, R.id.widget_in2, R.id.widget_out2),
        Row(R.id.widget_row3, R.id.widget_words3, R.id.widget_in3, R.id.widget_out3),
    )

    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.setTextViewText(R.id.widget_label, shown.monthName)
        for ((i, row) in rows.withIndex()) {
            val line = shown.summary.getOrNull(i)
            views.setViewVisibility(row.box, if (line == null) View.GONE else View.VISIBLE)
            if (line == null) continue
            views.setTextViewText(row.name, line.name)
            views.setTextViewText(row.income, line.income)
            views.setTextViewText(row.expense, line.expense)
        }
        val more = shown.summary.size - rows.size
        views.setViewVisibility(R.id.widget_more, if (more > 0) View.VISIBLE else View.GONE)
        views.setTextViewText(R.id.widget_more, "and $more more")
        views.opens(context, R.id.widget_root, "summary")
    }
}

/** W11: Account Summary, one tap away. */
class SummaryButtonWidget : CashWidget(R.layout.widget_summary_button) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.opens(context, R.id.widget_root, "summary")
    }
}

/**
 * One day of a calendar widget: its number, "+" if money came in and "−" if it
 * went out. Today has its own look. A tap opens that day.
 */
private fun CashWidget.dayCell(
    context: Context,
    date: LocalDate,
    shown: WidgetData.Shown,
    layout: Int,
): RemoteViews {
    val cell = RemoteViews(context.packageName, layout)
    val mark = shown.marks[date.toString()].orEmpty()
    cell.setTextViewText(R.id.widget_day_number, "${date.dayOfMonth}")
    cell.setViewVisibility(R.id.widget_day_in, if ('i' in mark) View.VISIBLE else View.GONE)
    cell.setViewVisibility(R.id.widget_day_out, if ('o' in mark) View.VISIBLE else View.GONE)
    // Read out in words: the signs alone say little.
    val said = listOfNotNull(
        words(date, "d MMMM"),
        "income".takeIf { 'i' in mark },
        "expense".takeIf { 'o' in mark },
    ).joinToString(", ")
    cell.setContentDescription(R.id.widget_day, said)
    cell.opens(context, R.id.widget_day, "day:$date")
    return cell
}

/** W12: this month, Sunday first as in the app's Calendar. */
class MonthWidget : CashWidget(R.layout.widget_month) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val today = LocalDate.now()
        views.setTextViewText(R.id.widget_label, words(today, "MMMM yyyy"))
        views.setTextViewText(R.id.widget_account, shown.account)
        views.removeAllViews(R.id.widget_weeks)
        for (week in WidgetData.monthWeeks(today)) {
            val row = RemoteViews(context.packageName, R.layout.widget_week_row)
            for (date in week) {
                row.addView(
                    R.id.widget_cells,
                    if (date == null) {
                        RemoteViews(context.packageName, R.layout.widget_day_blank)
                    } else {
                        dayCell(
                            context,
                            date,
                            shown,
                            if (date == today) R.layout.widget_day_today else R.layout.widget_day,
                        )
                    },
                )
            }
            views.addView(R.id.widget_weeks, row)
        }
        views.opens(context, R.id.widget_header, "calendar")
        views.opens(context, R.id.widget_root, "home")
    }
}

/** W13: this week, Saturday to Friday as in the app. */
class WeekWidget : CashWidget(R.layout.widget_week) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val today = LocalDate.now()
        views.removeAllViews(R.id.widget_cells)
        for (date in WidgetData.weekDays(today)) {
            val layout = if (date == today) R.layout.widget_weekday_today else R.layout.widget_weekday
            val cell = dayCell(context, date, shown, layout)
            cell.setTextViewText(R.id.widget_day_name, words(date, "EEE"))
            views.addView(R.id.widget_cells, cell)
        }
        views.opens(context, R.id.widget_root, "home")
    }
}

/** W14: today's date and today's balance. */
class DateWidget : CashWidget(R.layout.widget_date) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        val today = LocalDate.now()
        views.setTextViewText(R.id.widget_label, words(today, "EEEE"))
        views.setTextViewText(R.id.widget_number, "${today.dayOfMonth}")
        views.setTextViewText(R.id.widget_month, words(today, "MMMM"))
        views.setTextViewText(R.id.widget_balance, shown.today.balance)
        // "today", not the date: the widget may not have been redrawn yet.
        views.opens(context, R.id.widget_root, "day:today")
    }
}
