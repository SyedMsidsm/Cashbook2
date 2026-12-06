package com.abulhasan.cashbook.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.abulhasan.cashbook.MainActivity
import com.abulhasan.cashbook.R
import java.time.LocalDate

/** What the app saved for the widgets, kept inside the app. */
object WidgetStore {
    private fun prefs(context: Context) =
        context.getSharedPreferences("widgets", Context.MODE_PRIVATE)

    fun read(context: Context): String? = prefs(context).getString("data", null)

    fun save(context: Context, data: String) {
        prefs(context).edit().putString("data", data).apply()
    }

    // Which account each one-account widget (W8) was set to.
    fun chosen(context: Context, widget: Int): Int =
        prefs(context).getInt("account_$widget", -1)

    fun choose(context: Context, widget: Int, account: Int) {
        prefs(context).edit().putInt("account_$widget", account).apply()
    }

    fun forget(context: Context, widget: Int) {
        prefs(context).edit().remove("account_$widget").apply()
    }
}

/**
 * One home screen widget. A tap only opens the app, which shows nothing until
 * the PIN. Android redraws each one every half hour, so a new day or month
 * shows without the app.
 */
abstract class CashWidget(private val layout: Int) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val shown = WidgetData.shown(WidgetStore.read(context), LocalDate.now())
        for (id in ids) {
            val views = RemoteViews(context.packageName, layout)
            draw(context, views, shown, id)
            manager.updateAppWidget(id, views)
        }
    }

    protected abstract fun draw(
        context: Context,
        views: RemoteViews,
        shown: WidgetData.Shown,
        id: Int,
    )

    /** A tap on [view] opens the app and asks it for [what]. */
    internal fun RemoteViews.opens(context: Context, view: Int, what: String) {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_VIEW)
            // Makes each kind of tap its own, or Android would mix them up.
            .setData(Uri.parse("cashbook://widget/$what"))
            .putExtra(EXTRA_OPEN, what)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        setOnClickPendingIntent(
            view,
            PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            ),
        )
    }

    /** The Income and Expense buttons, where a widget has them. */
    protected fun RemoteViews.addButtons(context: Context) {
        opens(context, R.id.widget_income, "income")
        opens(context, R.id.widget_expense, "expense")
    }

    companion object {
        const val EXTRA_OPEN = "open"

        private val all = listOf(
            AddButtonsWidget::class.java,
            AddBarWidget::class.java,
            AddRoundWidget::class.java,
            BalanceWidget::class.java,
            TotalsWidget::class.java,
            TodayWidget::class.java,
            LatestWidget::class.java,
            AccountWidget::class.java,
            AccountsWidget::class.java,
            SummaryWidget::class.java,
            SummaryButtonWidget::class.java,
            MonthWidget::class.java,
            WeekWidget::class.java,
            DateWidget::class.java,
            TransferButtonWidget::class.java,
            UsualTransferWidget::class.java,
            CashButtonWidget::class.java,
            CashCountWidget::class.java,
            SearchWidget::class.java,
            NamesWidget::class.java,
            BackupStatusWidget::class.java,
            BackupBarWidget::class.java,
            BinButtonWidget::class.java,
            BinSoonWidget::class.java,
            NextRepeatWidget::class.java,
            RepeatsWidget::class.java,
            PdfButtonWidget::class.java,
            FilesWidget::class.java,
        )

        /** Draws again every widget he has put on a home screen. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            for (type in all) {
                val ids = manager.getAppWidgetIds(ComponentName(context, type))
                if (ids.isNotEmpty()) {
                    type.getDeclaredConstructor().newInstance().onUpdate(context, manager, ids)
                }
            }
        }
    }
}

/** W1: Income and Expense. */
class AddButtonsWidget : CashWidget(R.layout.widget_add_buttons) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.addButtons(context)
    }
}

/** W2: Income, Expense and Search. */
class AddBarWidget : CashWidget(R.layout.widget_add_bar) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.addButtons(context)
        views.opens(context, R.id.widget_search, "search")
    }
}

/** W3: one button for a new entry; Income or Expense is chosen there. */
class AddRoundWidget : CashWidget(R.layout.widget_add_round) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.opens(context, R.id.widget_root, "income")
    }
}

/** W4: this month's balance. */
class BalanceWidget : CashWidget(R.layout.widget_balance) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.setTextViewText(R.id.widget_account, shown.account)
        views.setTextViewText(R.id.widget_label, "${shown.monthName} balance")
        views.setTextViewText(R.id.widget_balance, shown.month.balance)
        views.opens(context, R.id.widget_root, "home")
    }
}

/** W5: this month's totals, with Income and Expense. */
class TotalsWidget : CashWidget(R.layout.widget_totals) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.setTextViewText(R.id.widget_account, shown.account)
        views.setTextViewText(R.id.widget_label, shown.monthName)
        views.setTextViewText(R.id.widget_in, shown.month.income)
        views.setTextViewText(R.id.widget_out, shown.month.expense)
        views.setTextViewText(R.id.widget_balance, shown.month.balance)
        views.opens(context, R.id.widget_root, "home")
        views.addButtons(context)
    }
}

/** W6: what came in and went out today. */
class TodayWidget : CashWidget(R.layout.widget_today) {
    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.setTextViewText(R.id.widget_in, shown.today.income)
        views.setTextViewText(R.id.widget_out, shown.today.expense)
        views.setTextViewText(R.id.widget_label, WidgetData.countWords(shown.count))
        views.opens(context, R.id.widget_root, "home")
    }
}

/** W7: today's newest entries, with Income and Expense. */
class LatestWidget : CashWidget(R.layout.widget_latest) {
    private val rows = listOf(
        listOf(R.id.widget_row1, R.id.widget_words1, R.id.widget_time1, R.id.widget_in1, R.id.widget_out1),
        listOf(R.id.widget_row2, R.id.widget_words2, R.id.widget_time2, R.id.widget_in2, R.id.widget_out2),
        listOf(R.id.widget_row3, R.id.widget_words3, R.id.widget_time3, R.id.widget_in3, R.id.widget_out3),
    )

    override fun draw(context: Context, views: RemoteViews, shown: WidgetData.Shown, id: Int) {
        views.setTextViewText(R.id.widget_label, WidgetData.countWords(shown.count))
        for ((i, row) in rows.withIndex()) {
            val (box, words, time, moneyIn, moneyOut) = row
            val entry = shown.latest.getOrNull(i)
            views.setViewVisibility(box, if (entry == null) View.GONE else View.VISIBLE)
            if (entry == null) continue
            views.setTextViewText(words, entry.words)
            views.setTextViewText(time, entry.time)
            // One green and one red text, so the colour follows the theme.
            val used = if (entry.income) moneyIn else moneyOut
            views.setTextViewText(used, entry.amount)
            views.setViewVisibility(moneyIn, if (entry.income) View.VISIBLE else View.GONE)
            views.setViewVisibility(moneyOut, if (entry.income) View.GONE else View.VISIBLE)
        }
        views.opens(context, R.id.widget_root, "home")
        views.addButtons(context)
    }
}
