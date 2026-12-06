package com.abulhasan.cashbook.widgets

import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale

/**
 * The rest of what the widgets show (W15 to W28), picked from what the app
 * saved. Days left and days since are worked out here, on the day shown; no
 * amount is ever added up here.
 */
object MoreData {
    private const val DOTS = "₹ ••••"

    /** A line with words, a smaller line under them and an amount. */
    data class Row(val words: String, val under: String, val amount: String, val income: Boolean)

    data class Transfer(val from: Int, val fromName: String, val to: Int, val toName: String)

    data class Note(val words: String, val amount: String)

    data class Cash(val counted: String, val notes: List<Note>, val total: String)

    data class Name(val name: String, val income: Boolean)

    data class Bin(val count: Int, val soonest: List<Row>)

    /** How the Drive backup stands. [good] decides the tick or the warning. */
    data class Backup(val good: Boolean, val title: String, val under: String)

    private fun read(saved: String?) = try {
        JSONObject(saved ?: "{}")
    } catch (e: Exception) {
        JSONObject()
    }

    private fun JSONArray?.objects(): List<JSONObject> =
        (0 until (this?.length() ?: 0)).map { this!!.getJSONObject(it) }

    private fun day(date: LocalDate, pattern: String = "d MMM") =
        date.format(DateTimeFormatter.ofPattern(pattern, Locale.US))

    private fun amount(data: JSONObject, from: JSONObject, income: Boolean): String {
        val hidden = (if (income) "+" else "−") + DOTS
        return if (data.optBoolean("show", false)) from.optString("amount", hidden) else hidden
    }

    private fun words(from: JSONObject) = from.optString("words")
        .ifEmpty { if (from.optBoolean("income")) "Income" else "Expense" }

    fun transfer(saved: String?): Transfer? =
        read(saved).optJSONObject("transfer")?.let {
            Transfer(it.optInt("from"), it.optString("fromName"), it.optInt("to"), it.optString("toName"))
        }

    fun cash(saved: String?, today: LocalDate, zone: ZoneId): Cash {
        val data = read(saved)
        val show = data.optBoolean("show", false)
        val cash = data.optJSONObject("cash")
        val at = cash?.optLong("counted", 0) ?: 0
        val counted = if (at > 0) {
            val then = Instant.ofEpochMilli(at).atZone(zone)
            "Counted " + if (then.toLocalDate() == today) {
                then.format(DateTimeFormatter.ofPattern("h:mm a", Locale.US))
            } else {
                day(then.toLocalDate())
            }
        } else {
            ""
        }
        val notes = cash?.optJSONArray("lines").objects().map {
            val count = if (show) it.optString("count", "••") else "••"
            Note(
                "${it.optString("note")} notes × $count",
                if (show) it.optString("amount", DOTS) else DOTS,
            )
        }
        val total = if (show) cash?.optString("total", "₹0") ?: "₹0" else DOTS
        return Cash(counted, notes, total)
    }

    fun names(saved: String?): List<Name> =
        read(saved).optJSONArray("names").objects()
            .map { Name(it.optString("name"), it.optBoolean("income")) }
            .filter { it.name.isNotEmpty() }

    /** What is still in the bin on [today]: an entry past its date has gone. */
    fun bin(saved: String?, today: LocalDate): Bin {
        val data = read(saved)
        val dates = data.optJSONArray("binDates")
        val count = (0 until (dates?.length() ?: 0))
            .count { LocalDate.parse(dates!!.getString(it)).isAfter(today) }
        val soonest = data.optJSONArray("bin").objects().mapNotNull {
            val erased = LocalDate.parse(it.getString("erased"))
            val days = ChronoUnit.DAYS.between(today, erased)
            if (days <= 0) return@mapNotNull null
            val under = if (days == 1L) "Erased tomorrow" else "Erased in $days days"
            Row(words(it), under, amount(data, it, it.optBoolean("income")), it.optBoolean("income"))
        }
        return Bin(count, soonest)
    }

    /**
     * The repeats coming up. One whose day has come while the app stayed closed
     * says so: it is added when the app is next opened.
     */
    fun repeats(saved: String?, today: LocalDate): List<Row> {
        val data = read(saved)
        return data.optJSONArray("repeats").objects().map {
            val next = LocalDate.parse(it.getString("next"))
            val whenWords = when (ChronoUnit.DAYS.between(today, next)) {
                in Long.MIN_VALUE..0L -> "Due: open Cash Book"
                1L -> "Tomorrow · ${it.optString("every")}"
                else -> "${day(next)} · ${it.optString("every")}"
            }
            Row(words(it), whenWords, amount(data, it, it.optBoolean("income")), it.optBoolean("income"))
        }
    }

    /**
     * [checked] is the last time Drive was known to hold the cash book: a
     * backup, or a night with nothing new to send.
     */
    fun backup(
        connected: Boolean,
        lastSuccess: Long,
        checked: Long,
        problem: Boolean,
        today: LocalDate,
        zone: ZoneId,
    ): Backup {
        if (!connected) return Backup(false, "Backup is off", "Connect Google Drive")
        if (lastSuccess <= 0) {
            return Backup(false, "Not backed up yet", if (problem) "The last try failed" else "")
        }
        val sent = Instant.ofEpochMilli(lastSuccess).atZone(zone)
        val safe = Instant.ofEpochMilli(maxOf(lastSuccess, checked)).atZone(zone).toLocalDate()
        val days = ChronoUnit.DAYS.between(safe, today)
        val last = "Last: ${day(sent.toLocalDate())}"
        if (problem) return Backup(false, "Backup failed", last)
        if (days >= 3) return Backup(false, "No backup for $days days", last)
        val time = sent.format(DateTimeFormatter.ofPattern("h:mm a", Locale.US))
        val sentDay = if (sent.toLocalDate() == today) "Today" else day(sent.toLocalDate())
        return Backup(true, "Backed up", "$sentDay, $time")
    }
}
