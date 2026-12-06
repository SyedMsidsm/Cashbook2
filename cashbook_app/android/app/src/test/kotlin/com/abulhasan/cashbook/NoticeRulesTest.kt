package com.abulhasan.cashbook

import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Test
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue

class NoticeRulesTest {
    private fun data(on: String, extra: String = "") =
        """{"notify":{"on":[$on],"reminder":1260,"cash":1200},"days":{"2026-12-02":{"count":0}}$extra}"""

    private fun due(
        saved: String,
        at: String,
        fired: Map<String, String> = emptyMap(),
        backed: Long = 0,
        seen: Set<String>? = emptySet(),
    ) = NoticeRules.due(saved, LocalDateTime.parse(at), backed, true, fired, seen)

    @Test fun reminderComesAtItsHourWhenNothingIsWritten() {
        val saved = data("\"n4\"")
        assertEquals(listOf("n4"), due(saved, "2026-12-02T21:05:00").map { it.kind })
        assertTrue(due(saved, "2026-12-02T20:00:00").isEmpty())
        assertTrue(due(saved, "2026-12-03T03:00:00").isEmpty()) // not in the small hours
    }

    @Test fun reminderIsOncePerDayAndSkippedWhenWritten() {
        val saved = data("\"n4\"")
        assertTrue(due(saved, "2026-12-02T21:05:00", mapOf("n4" to "2026-12-02")).isEmpty())
        val written = saved.replace("\"count\":0", "\"count\":2")
        assertTrue(due(written, "2026-12-02T21:05:00").isEmpty())
    }

    @Test fun offMeansNothing() {
        assertTrue(due(data("\"n1\""), "2026-12-02T21:05:00").isEmpty())
    }

    @Test fun noBackupForThreeDays() {
        val saved = data("\"n2\"")
        val now = LocalDateTime.parse("2026-12-05T10:00:00")
        val old = now.minusDays(3).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val recent = now.minusDays(2).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        assertEquals(1, NoticeRules.due(saved, now, old, true, emptyMap(), null).size)
        assertTrue(NoticeRules.due(saved, now, recent, true, emptyMap(), null).isEmpty())
        // Not connected to Drive at all: nothing to say.
        assertTrue(NoticeRules.due(saved, now, old, false, emptyMap(), null).isEmpty())
        // Told 1 day ago: not again yet.
        assertTrue(NoticeRules.due(saved, now, old, true, mapOf("n2" to "2026-12-04"), null).isEmpty())
    }

    @Test fun repeatDueTomorrow() {
        val saved = data("\"n6\"", ""","repeatDays":[{"words":"Shop rent","next":"2026-12-03"}]""")
        val d = due(saved, "2026-12-02T10:00:00").single()
        assertEquals("Shop rent repeats tomorrow.", d.text)
        assertTrue(due(saved, "2026-12-01T10:00:00").isEmpty())
    }

    @Test fun binGroupIsToldOnce() {
        val saved = data("\"n8\"", ""","binDates":["2026-12-04","2026-12-05","2026-12-20"]""")
        val d = due(saved, "2026-12-02T10:00:00").single()
        assertEquals("2 entries will be erased in 2 days", d.title)
        assertTrue(due(saved, "2026-12-02T10:00:00", mapOf("n8" to d.key)).isEmpty())
    }

    @Test fun monthOverOnTheFirstOnly() {
        val saved = data("\"n11\"")
        assertEquals("November is over", due(saved, "2026-12-01T10:00:00").single().title)
        assertTrue(due(saved, "2026-12-02T10:00:00").isEmpty())
    }

    @Test fun belowZeroIsToldWhenNew() {
        val saved = data("\"n13\"", ""","below":["Shop cash"]""")
        assertEquals("Shop cash went below zero", due(saved, "2026-12-02T10:00:00").single().title)
        assertTrue(due(saved, "2026-12-02T10:00:00", seen = setOf("Shop cash")).isEmpty())
        assertTrue(due(saved, "2026-12-02T10:00:00", seen = null).isEmpty()) // first look
    }

    @Test fun cashReminderAtItsHour() {
        assertEquals("n12", due(data("\"n12\""), "2026-12-02T20:30:00").single().kind)
    }

    // The phone's own line from 2 Dec: the reminder was on, at 17:40, nothing written.
    @Test fun reminderFromThePhonesRealData() {
        val saved = """{"notify":{"on":["n1","n2","n5","n7","n4","n6","n3","n9"],"reminder":1060,"cash":1200},"days":{"2026-12-02":{"count":0}}}"""
        assertEquals(listOf("n4"), due(saved, "2026-12-02T17:40:31").map { it.kind })
    }
}
