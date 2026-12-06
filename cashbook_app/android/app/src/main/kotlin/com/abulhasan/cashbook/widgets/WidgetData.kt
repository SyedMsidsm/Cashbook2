package com.abulhasan.cashbook.widgets

import org.json.JSONObject
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/**
 * Picks, from what the app saved (lib/data/widget_data.dart), what is true on
 * [LocalDate]. The amounts arrive already written; nothing is added up here.
 */
object WidgetData {
    private const val DOTS = "₹ ••••"

    data class Line(val words: String, val time: String, val amount: String, val income: Boolean)

    data class Sums(val income: String, val expense: String, val balance: String)

    data class Account(val id: Int, val name: String, val balance: String)

    /** One account's line of Account Summary, for the month on show. */
    data class SummaryLine(val id: Int, val name: String, val income: String, val expense: String)

    data class Shown(
        val account: String,
        val monthName: String,
        val month: Sums,
        val today: Sums,
        val count: Int,
        val latest: List<Line>,
        val accounts: List<Account> = emptyList(),
        val summary: List<SummaryLine> = emptyList(),
        /** Day ("2026-12-01") to "i", "o" or "io": income and expense. */
        val marks: Map<String, String> = emptyMap(),
    )

    fun shown(saved: String?, date: LocalDate): Shown {
        val data = try {
            JSONObject(saved ?: "{}")
        } catch (e: Exception) {
            JSONObject()
        }
        val show = data.optBoolean("show", false)
        val monthKey = date.format(DateTimeFormatter.ofPattern("yyyy-MM", Locale.US))
        val day = data.optJSONObject("days")?.optJSONObject(date.toString())

        // A month or day that was not saved has no entries.
        fun sums(from: JSONObject?) = if (show) {
            Sums(
                from?.optString("in", "+₹0") ?: "+₹0",
                from?.optString("out", "−₹0") ?: "−₹0",
                from?.optString("balance", "₹0") ?: "₹0",
            )
        } else {
            Sums("+$DOTS", "−$DOTS", DOTS)
        }

        val list = data.optJSONArray("accounts")
        val accounts = (0 until (list?.length() ?: 0)).map { i ->
            val a = list!!.getJSONObject(i)
            Account(
                a.optInt("id"),
                a.optString("name"),
                if (show) a.optString("balance", DOTS) else DOTS,
            )
        }
        val monthSummary = data.optJSONObject("summary")?.optJSONObject(monthKey)
        val summary = accounts.map { a ->
            val sums = sums(monthSummary?.optJSONObject("${a.id}"))
            SummaryLine(a.id, a.name, sums.income, sums.expense)
        }
        val marked = data.optJSONObject("marks")
        val marks = marked?.keys()?.asSequence()?.associateWith { marked.optString(it) }.orEmpty()

        val latest = day?.optJSONArray("latest")
        return Shown(
            accounts = accounts,
            summary = summary,
            marks = marks,
            account = data.optString("account").ifEmpty { "Cash Book" },
            monthName = date.format(DateTimeFormatter.ofPattern("MMMM", Locale.US)),
            month = sums(data.optJSONObject("months")?.optJSONObject(monthKey)),
            today = sums(day),
            count = day?.optInt("count") ?: 0,
            latest = (0 until (latest?.length() ?: 0)).map { i ->
                val entry = latest!!.getJSONObject(i)
                val income = entry.optBoolean("income")
                val sign = if (income) "+" else "−"
                Line(
                    words = entry.optString("words").ifEmpty { if (income) "Income" else "Expense" },
                    time = entry.optString("time"),
                    amount = if (show) entry.optString("amount", "$sign$DOTS") else "$sign$DOTS",
                    income = income,
                )
            },
        )
    }

    /** The month's weeks as the app's Calendar shows them: Sunday first. */
    fun monthWeeks(date: LocalDate): List<List<LocalDate?>> {
        val first = date.withDayOfMonth(1)
        // Monday is 1 and Sunday 7, so this is the blanks before the 1st.
        val blanks = first.dayOfWeek.value % 7
        val days = List<LocalDate?>(blanks) { null } +
            (0 until date.lengthOfMonth()).map { first.plusDays(it.toLong()) }
        return days.chunked(7).map { it + List<LocalDate?>(7 - it.size) { null } }
    }

    /** The app's week, Saturday to Friday, with [date] in it. */
    fun weekDays(date: LocalDate): List<LocalDate> {
        val saturday = date.minusDays((date.dayOfWeek.value + 1L) % 7)
        return (0L..6L).map { saturday.plusDays(it) }
    }

    fun countWords(count: Int) = when (count) {
        0 -> "No entries today"
        1 -> "1 entry"
        else -> "$count entries"
    }
}
