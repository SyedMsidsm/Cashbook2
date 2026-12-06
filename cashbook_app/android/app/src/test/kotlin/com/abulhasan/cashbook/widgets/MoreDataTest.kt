package com.abulhasan.cashbook.widgets

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime

class MoreDataTest {
    private val zone = ZoneId.of("Asia/Kolkata")
    private val today = LocalDate.of(2026, 12, 1)

    private fun at(day: Int, hour: Int, minute: Int = 0) =
        ZonedDateTime.of(2026, 12, day, hour, minute, 0, 0, zone).toInstant().toEpochMilli()

    private fun saved(show: Boolean) = """{"show":$show,
        "transfer":{"from":1,"fromName":"Shop cash","to":2,"toName":"Home"},
        "cash":{"counted":${at(1, 20, 10)},"total":"₹7,000",
          "lines":[{"note":"₹500","count":"12","amount":"₹6,000"},
                   {"note":"₹200","count":"5","amount":"₹1,000"}]},
        "names":[{"name":"Sales","income":true},{"name":"","income":false},
                 {"name":"Tea","income":false}],
        "binDates":["2026-12-01","2026-12-02","2026-12-07"],
        "bin":[{"words":"Old","income":false,"erased":"2026-12-01","amount":"−₹1"},
               {"words":"Tea","income":false,"erased":"2026-12-02","amount":"−₹150"},
               {"words":"","income":true,"erased":"2026-12-07","amount":"+₹900"}],
        "repeats":[{"words":"Milk","income":false,"next":"2026-12-01","every":"daily","amount":"−₹60"},
                   {"words":"Rent","income":false,"next":"2026-12-02","every":"monthly","amount":"−₹8,000"},
                   {"words":"","income":true,"next":"2026-12-07","every":"weekly","amount":"+₹6,500"}]}"""

    @Test
    fun the_last_transfer() {
        assertEquals(MoreData.Transfer(1, "Shop cash", 2, "Home"), MoreData.transfer(saved(true)))
        assertNull(MoreData.transfer("{}"))
        assertNull(MoreData.transfer("nonsense"))
    }

    @Test
    fun the_cash_count_with_its_time() {
        val cash = MoreData.cash(saved(true), today, zone)
        assertEquals("Counted 8:10 PM", cash.counted)
        assertEquals(MoreData.Note("₹500 notes × 12", "₹6,000"), cash.notes[0])
        assertEquals("₹7,000", cash.total)
        // On another day it says which day.
        assertEquals("Counted 1 Dec", MoreData.cash(saved(true), today.plusDays(1), zone).counted)
    }

    @Test
    fun a_hidden_cash_count_hides_the_counts_too() {
        val cash = MoreData.cash(saved(false), today, zone)
        assertEquals(MoreData.Note("₹500 notes × ••", "₹ ••••"), cash.notes[0])
        assertEquals("₹ ••••", cash.total)
    }

    @Test
    fun names_without_words_are_left_out() {
        assertEquals(listOf("Sales", "Tea"), MoreData.names(saved(true)).map { it.name })
    }

    @Test
    fun the_bin_counts_only_what_is_still_there() {
        val bin = MoreData.bin(saved(true), today)
        // The one erased today has gone.
        assertEquals(2, bin.count)
        assertEquals(listOf("Erased tomorrow", "Erased in 6 days"), bin.soonest.map { it.under })
        assertEquals("Income", bin.soonest[1].words)
        assertEquals(0, MoreData.bin(saved(true), today.plusDays(30)).count)
        assertEquals("−₹ ••••", MoreData.bin(saved(false), today).soonest[0].amount)
    }

    @Test
    fun repeats_say_when() {
        val rows = MoreData.repeats(saved(true), today)
        assertEquals(
            listOf("Due: open Cash Book", "Tomorrow · monthly", "7 Dec · weekly"),
            rows.map { it.under },
        )
        assertEquals("Income", rows[2].words)
        assertEquals("+₹ ••••", MoreData.repeats(saved(false), today)[2].amount)
    }

    private fun backup(
        last: Long,
        checked: Long = last,
        problem: Boolean = false,
        connected: Boolean = true,
        day: LocalDate = today,
    ) = MoreData.backup(connected, last, checked, problem, day, zone)

    @Test
    fun backup_off_or_never_made() {
        assertEquals("Backup is off", backup(at(1, 2), connected = false).title)
        assertEquals("Not backed up yet", backup(0).title)
        assertEquals("The last try failed", backup(0, problem = true).under)
    }

    @Test
    fun a_fresh_backup_is_good() {
        assertEquals(MoreData.Backup(true, "Backed up", "Today, 2:01 AM"), backup(at(1, 2, 1)))
        val later = backup(at(1, 2, 1), day = today.plusDays(2))
        assertEquals(MoreData.Backup(true, "Backed up", "1 Dec, 2:01 AM"), later)
    }

    @Test
    fun three_days_without_one_warns() {
        val old = backup(at(1, 2), day = today.plusDays(3))
        assertEquals(MoreData.Backup(false, "No backup for 3 days", "Last: 1 Dec"), old)
    }

    @Test
    fun a_quiet_week_with_nothing_new_is_still_good() {
        // The night job looked last night and had nothing to send.
        val week = backup(at(1, 2), checked = at(8, 2), day = today.plusDays(7))
        assertTrue(week.good)
        assertEquals("1 Dec, 2:00 AM", week.under)
    }

    @Test
    fun a_failed_night_warns() {
        assertEquals("Backup failed", backup(at(1, 2), problem = true).title)
    }
}
