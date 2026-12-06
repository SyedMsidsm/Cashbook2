package com.abulhasan.cashbook

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import com.abulhasan.cashbook.backup.BackupState
import com.abulhasan.cashbook.widgets.CashWidget
import com.abulhasan.cashbook.widgets.WidgetData
import com.abulhasan.cashbook.widgets.WidgetStore
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import java.util.concurrent.TimeUnit

/**
 * When each notification is due (n2, n4, n6, n8, n11, n12, n13), from what the
 * app saved for the widgets. Nothing here has an amount. Pure, so it is tested.
 */
object NoticeRules {
    data class Due(val kind: String, val key: String, val title: String, val text: String, val open: String)

    private const val MORNING = 9 * 60
    private const val EVENING = 21 * 60

    fun isOn(saved: String?, kind: String): Boolean = try {
        val on = JSONObject(saved ?: "{}").optJSONObject("notify")?.optJSONArray("on")
        (0 until (on?.length() ?: 0)).any { on!!.getString(it) == kind }
    } catch (e: Exception) {
        false
    }

    /** Names of the accounts below zero; null if the app did not say. */
    fun below(saved: String?): Set<String>? = try {
        val names = JSONObject(saved ?: "{}").optJSONArray("below")
        names?.let { a -> (0 until a.length()).map { a.getString(it) }.toSet() }
    } catch (e: Exception) {
        null
    }

    /**
     * [fired] is what was last sent, by kind (the key of that send). [seenBelow]
     * is who was below zero at the last look; null on the very first look.
     */
    fun due(
        saved: String?,
        now: LocalDateTime,
        backedUpAt: Long,
        connected: Boolean,
        fired: Map<String, String>,
        seenBelow: Set<String>?,
    ): List<Due> {
        val data = try {
            JSONObject(saved ?: return emptyList())
        } catch (e: Exception) {
            return emptyList()
        }
        val notify = data.optJSONObject("notify") ?: return emptyList()
        val on = notify.optJSONArray("on")?.let { a -> (0 until a.length()).map { a.getString(it) } } ?: emptyList()
        val today = now.toLocalDate()
        val minute = now.hour * 60 + now.minute
        val day = today.toString()
        val out = mutableListOf<Due>()

        fun once(kind: String, key: String, make: () -> Due?) {
            if (kind in on && fired[kind] != key) make()?.let { out.add(it) }
        }
        fun at(start: Int) = minute in start until start + 180
        fun inDay() = minute in MORNING until EVENING

        // n2: three days without a copy in Drive. Again after another 3 days.
        if ("n2" in on && connected && backedUpAt > 0 && inDay()) {
            val since = ChronoUnit.DAYS.between(Instant.ofEpochMilli(backedUpAt).atZone(ZoneId.systemDefault()).toLocalDate(), today)
            val last = fired["n2"]?.let { runCatching { LocalDate.parse(it) }.getOrNull() }
            if (since >= 3 && (last == null || ChronoUnit.DAYS.between(last, today) >= 3)) {
                out.add(Due("n2", day, "No backup for 3 days", "Connect to the internet, then back up.", "backup"))
            }
        }
        // n4: nothing written today yet.
        if (at(notify.optInt("reminder", 21 * 60))) {
            once("n4", day) {
                if (WidgetData.shown(saved, today).count == 0) {
                    Due("n4", day, "Did you write today’s entries?", "It takes a minute.", "income")
                } else null
            }
        }
        // n6: a repeat falls due tomorrow.
        if (inDay()) {
            once("n6", day) {
                val days = data.optJSONArray("repeatDays")
                val tomorrow = today.plusDays(1).toString()
                val words = (0 until (days?.length() ?: 0)).map { days!!.getJSONObject(it) }
                    .firstOrNull { it.optString("next") == tomorrow }?.optString("words")
                words?.let { Due("n6", day, "Due tomorrow", "$it repeats tomorrow.", "repeats") }
            }
        }
        // n8: entries in the bin are erased within 3 days; once for each group.
        if (inDay()) {
            val dates = data.optJSONArray("binDates")
            val soon = (0 until (dates?.length() ?: 0)).mapNotNull { runCatching { LocalDate.parse(dates!!.getString(it)) }.getOrNull() }
                .filter { !it.isBefore(today) && !it.isAfter(today.plusDays(3)) }
            if (soon.isNotEmpty()) {
                val first = soon.min()
                once("n8", "$first/${soon.size}") {
                    val days = ChronoUnit.DAYS.between(today, first)
                    val when_ = if (days == 0L) "today" else if (days == 1L) "in 1 day" else "in $days days"
                    val what = if (soon.size == 1) "1 entry will be" else "${soon.size} entries will be"
                    Due("n8", "$first/${soon.size}", "$what erased $when_", "Open the bin to keep them.", "bin")
                }
            }
        }
        // n11: the 1st of the month.
        if (today.dayOfMonth == 1 && inDay()) {
            once("n11", "${today.year}-${today.monthValue}") {
                val month = today.minusMonths(1).month.getDisplayName(java.time.format.TextStyle.FULL, Locale.ENGLISH)
                Due("n11", "${today.year}-${today.monthValue}", "$month is over", "Your month summary is ready.", "summary")
            }
        }
        // n12: count the cash.
        if (at(notify.optInt("cash", 20 * 60))) {
            once("n12", day) { Due("n12", day, "Count your cash", "Check it against the cash book.", "cash") }
        }
        // n13: an account has just gone below zero.
        val now13 = below(saved)
        if ("n13" in on && now13 != null && seenBelow != null) {
            val fresh = (now13 - seenBelow).sorted()
            if (fresh.isNotEmpty()) {
                out.add(Due("n13", fresh.joinToString(), "${fresh.joinToString(" and ")} went below zero", "Check the latest entries.", "home"))
            }
        }
        return out
    }
}

/** Shows notifications. Each says only "Unlock to see this" on the lock screen. */
object Notices {
    @Volatile var visible = false

    // A channel's sound and vibration cannot be changed once it exists, so the
    // loud one has a new name ("reminders" had neither on his phone).
    const val LOUD = "reminders2"

    fun quietChannel() = NotificationChannel("quiet", "Quiet notices", NotificationManager.IMPORTANCE_LOW)

    /** Pops up, with the phone's notification sound and a buzz. */
    fun loudChannel(name: String, id: String = LOUD) =
        NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH).apply {
            setSound(
                android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_NOTIFICATION),
                android.media.AudioAttributes.Builder()
                    .setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 300, 200, 300)
        }

    private val numbers = (1..13).associate { "n$it" to it } + ("test" to 14)
    // Only the ones that tell him of something he did not see happen.
    private val onlyAway = setOf("n9", "n10")

    /** True only if the notification was really handed to the phone. */
    fun post(context: Context, kind: String, title: String, text: String, open: String = "home"): Boolean {
        val saved = WidgetStore.read(context)
        // "test" is the button in Settings: it always shows.
        if (kind != "test" && !NoticeRules.isOn(saved, kind)) return skipped(kind, "switched off")
        if (kind in onlyAway && visible) return skipped(kind, "app is open")
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return skipped(kind, "no permission")
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.deleteNotificationChannel("reminders") // the old silent one
        val quiet = kind == "n3"
        val channel = if (quiet) "quiet" else LOUD
        manager.createNotificationChannel(if (quiet) quietChannel() else loudChannel("Reminders and notices"))
        val number = numbers[kind] ?: return skipped(kind, "unknown kind")
        val intent = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_VIEW)
            .setData(Uri.parse("cashbook://widget/$open"))
            .putExtra(CashWidget.EXTRA_OPEN, open)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(
            context, 100 + number, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val hidden = Notification.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_notice)
            .setContentTitle("Cash Book")
            .setContentText("Unlock to see this")
            .build()
        manager.notify(
            100 + number,
            Notification.Builder(context, channel)
                .setSmallIcon(R.drawable.ic_notice)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setPublicVersion(hidden)
                .setContentIntent(tap)
                .setAutoCancel(true)
                .build(),
        )
        Log.i("NoticeWorker", "$kind shown")
        return true
    }

    private fun skipped(kind: String, why: String): Boolean {
        Log.i("NoticeWorker", "$kind not shown: $why")
        return false
    }
}

/** A look every 15 minutes at what is due. Nothing leaves the phone. */
class NoticeWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        try {
            look(applicationContext)
        } catch (e: Exception) {
            Log.w("NoticeWorker", "Could not look", e)
        }
        return Result.success()
    }

    private fun look(context: Context) {
        val saved = WidgetStore.read(context) ?: return
        val prefs = context.getSharedPreferences("notices", Context.MODE_PRIVATE)
        val fired = NoticeRules.run { (1..13).associate { "n$it" to (prefs.getString("fired_n$it", null) ?: "") } }
        val seen = prefs.getStringSet("below", null)
        val backup = BackupState(context)
        val now = LocalDateTime.now()
        val due = NoticeRules.due(saved, now, maxOf(backup.checked, backup.lastSuccess), backup.connected, fired, seen)
        // No amounts or names in this line: only the switches, the times and what is due.
        Log.i(
            "NoticeWorker",
            "at $now, notify=${runCatching { JSONObject(saved).optJSONObject("notify") }.getOrNull()}, " +
                "today=${WidgetData.shown(saved, now.toLocalDate()).count}, due=${due.map { it.kind }}, sent=$fired",
        )
        for (d in due) {
            // Marked as sent only if it really was, so it is tried again.
            if (Notices.post(context, d.kind, d.title, d.text, d.open)) {
                prefs.edit().putString("fired_${d.kind}", d.key).apply()
            }
        }
        NoticeRules.below(saved)?.let { prefs.edit().putStringSet("below", it).apply() }
        if (NoticeRules.isOn(saved, "n7") && prefs.getString("update_day", "") != now.toLocalDate().toString()) {
            prefs.edit().putString("update_day", now.toLocalDate().toString()).apply()
            UpdateCheck.inBackground(context)?.let {
                if (prefs.getString("update_told", "") != it) {
                    Notices.post(context, "n7", "A new version is ready", "Open Cash Book to install it.")
                    prefs.edit().putString("update_told", it).apply()
                }
            }
        }
    }
}

object NoticeSchedule {
    fun start(context: Context) {
        val request = PeriodicWorkRequestBuilder<NoticeWorker>(15, TimeUnit.MINUTES).build()
        WorkManager.getInstance(context)
            .enqueueUniquePeriodicWork("notices", ExistingPeriodicWorkPolicy.KEEP, request)
    }
}
