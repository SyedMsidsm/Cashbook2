package com.abulhasan.cashbook.backup

import org.junit.Assert.assertEquals
import org.junit.Test

class PhoneFolderTest {
    private fun names(days: Int) = (1..days).map { "cashbook-backup-202612%02d-0200.zip".format(it) }

    @Test fun lastSevenNightsAreKept() {
        assertEquals(listOf("cashbook-backup-20261203-0200.zip", "cashbook-backup-20261202-0200.zip", "cashbook-backup-20261201-0200.zip").sorted(), PhoneFolder.tooOld(names(10)).sorted())
        assertEquals(emptyList<String>(), PhoneFolder.tooOld(names(7)))
    }

    @Test fun otherFilesInTheFolderAreNeverRemoved() {
        val mixed = names(9) + listOf("holiday.jpg", "notes.txt")
        assertEquals(2, PhoneFolder.tooOld(mixed).size)
        assertEquals(false, PhoneFolder.tooOld(mixed).contains("holiday.jpg"))
    }
}
