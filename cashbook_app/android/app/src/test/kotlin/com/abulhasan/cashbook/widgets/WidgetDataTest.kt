package com.abulhasan.cashbook.widgets

import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.LocalDate

class WidgetDataTest {
    private fun saved(show: Boolean) = """
        {"account":"Shop cash","show":$show,
         "months":{"2026-12":{"in":"+₹90","out":"−₹10","balance":"₹80"}},
         "days":{"2026-12-01":{"in":"+₹90","out":"−₹10","balance":"₹80","count":2,
           "latest":[{"words":"Sales","time":"6:40 PM","income":true,"amount":"+₹90"},
                     {"words":"","time":"4:05 PM","income":false,"amount":"−₹10"}]}}}
    """

    private val day = LocalDate.of(2026, 12, 1)

    @Test
    fun shows_what_was_saved_for_today() {
        val shown = WidgetData.shown(saved(true), day)
        assertEquals("Shop cash", shown.account)
        assertEquals("December", shown.monthName)
        assertEquals(WidgetData.Sums("+₹90", "−₹10", "₹80"), shown.today)
        assertEquals(2, shown.count)
        assertEquals(listOf("+₹90", "−₹10"), shown.latest.map { it.amount })
        // An entry without words is named by its kind.
        assertEquals("Expense", shown.latest[1].words)
    }

    @Test
    fun the_next_day_has_no_entries_but_keeps_the_month() {
        val shown = WidgetData.shown(saved(true), day.plusDays(1))
        assertEquals(WidgetData.Sums("+₹0", "−₹0", "₹0"), shown.today)
        assertEquals(0, shown.count)
        assertEquals(emptyList<WidgetData.Line>(), shown.latest)
        assertEquals("₹80", shown.month.balance)
    }

    @Test
    fun a_new_month_starts_at_zero() {
        val shown = WidgetData.shown(saved(true), LocalDate.of(2027, 1, 1))
        assertEquals("January", shown.monthName)
        assertEquals(WidgetData.Sums("+₹0", "−₹0", "₹0"), shown.month)
    }

    @Test
    fun hidden_amounts_stay_hidden_even_if_some_were_saved() {
        val shown = WidgetData.shown(saved(false), day)
        assertEquals(WidgetData.Sums("+₹ ••••", "−₹ ••••", "₹ ••••"), shown.month)
        assertEquals(shown.month, shown.today)
        assertEquals(listOf("+₹ ••••", "−₹ ••••"), shown.latest.map { it.amount })
    }

    @Test
    fun nothing_saved_or_nonsense_shows_no_amounts() {
        for (saved in listOf(null, "", "not json")) {
            val shown = WidgetData.shown(saved, day)
            assertEquals("Cash Book", shown.account)
            assertEquals("₹ ••••", shown.month.balance)
            assertEquals(0, shown.count)
        }
    }

    @Test
    fun accounts_summary_and_marks_are_read() {
        val saved = """{"account":"A","show":true,
            "accounts":[{"id":1,"name":"Shop","balance":"₹80"},{"id":2,"name":"Home","balance":"₹5"}],
            "summary":{"2026-12":{"1":{"in":"+₹90","out":"−₹10"}}},
            "marks":{"2026-12-01":"io","2026-12-03":"o"}}"""
        val shown = WidgetData.shown(saved, day)
        assertEquals(listOf("₹80", "₹5"), shown.accounts.map { it.balance })
        assertEquals(WidgetData.SummaryLine(1, "Shop", "+₹90", "−₹10"), shown.summary[0])
        // An account with nothing this month.
        assertEquals(WidgetData.SummaryLine(2, "Home", "+₹0", "−₹0"), shown.summary[1])
        assertEquals(mapOf("2026-12-01" to "io", "2026-12-03" to "o"), shown.marks)
    }

    @Test
    fun hidden_accounts_show_no_amounts() {
        val saved = """{"show":false,"accounts":[{"id":1,"name":"Shop","balance":"₹80"}],
            "summary":{"2026-12":{"1":{"in":"+₹90","out":"−₹10"}}}}"""
        val shown = WidgetData.shown(saved, day)
        assertEquals("₹ ••••", shown.accounts[0].balance)
        assertEquals("+₹ ••••", shown.summary[0].income)
    }

    @Test
    fun a_month_starts_its_weeks_on_sunday() {
        // 1 December 2026 is a Tuesday: two blanks before it.
        val weeks = WidgetData.monthWeeks(LocalDate.of(2026, 12, 15))
        assertEquals(5, weeks.size)
        assertEquals(listOf(null, null, 1, 2, 3, 4, 5), weeks[0].map { it?.dayOfMonth })
        assertEquals(listOf(27, 28, 29, 30, 31, null, null), weeks[4].map { it?.dayOfMonth })
        // November 2026 starts on a Sunday; February 2026 fits four weeks.
        assertEquals(1, WidgetData.monthWeeks(LocalDate.of(2026, 11, 1))[0][0]?.dayOfMonth)
        assertEquals(4, WidgetData.monthWeeks(LocalDate.of(2026, 2, 1)).size)
        // August 2026 starts on a Saturday and needs six.
        assertEquals(6, WidgetData.monthWeeks(LocalDate.of(2026, 8, 1)).size)
    }

    @Test
    fun the_week_runs_saturday_to_friday() {
        val week = (28..30).map { LocalDate.of(2026, 11, it) } +
            (1..4).map { LocalDate.of(2026, 12, it) }
        // The same seven days, whichever of them is today.
        for (today in week) assertEquals(week, WidgetData.weekDays(today))
    }

    @Test
    fun counts_in_words() {
        assertEquals("No entries today", WidgetData.countWords(0))
        assertEquals("1 entry", WidgetData.countWords(1))
        assertEquals("5 entries", WidgetData.countWords(5))
    }
}
