package com.abulhasan.cashbook.backup

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import com.abulhasan.cashbook.MainActivity
import com.abulhasan.cashbook.R
import com.abulhasan.cashbook.NoticeRules
import com.abulhasan.cashbook.Notices
import com.abulhasan.cashbook.widgets.WidgetStore
import com.abulhasan.cashbook.widgets.CashWidget
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Scope
import com.google.android.gms.tasks.Tasks
import java.io.File
import java.time.ZonedDateTime
import java.util.concurrent.ExecutionException
import java.util.concurrent.TimeUnit

/** Google's permission to use his Drive, for files this app made only. */
object DriveAccess {
    const val SCOPE = "https://www.googleapis.com/auth/drive.file"

    val request: AuthorizationRequest
        get() = AuthorizationRequest.builder().setRequestedScopes(listOf(Scope(SCOPE))).build()

    fun problemOf(error: Throwable?): Problem {
        val api = error as? ApiException ?: (error as? ExecutionException)?.cause as? ApiException
        return if (api?.statusCode == CommonStatusCodes.NETWORK_ERROR) Problem.NO_INTERNET else Problem.SIGN_IN
    }

    /** A fresh key without asking him anything. Blocks. */
    fun silentToken(context: Context): String {
        val result = try {
            Tasks.await(Identity.getAuthorizationClient(context).authorize(request), 60, TimeUnit.SECONDS)
        } catch (e: Exception) {
            throw DriveException(problemOf(e), e.message ?: "no permission")
        }
        if (result.hasResolution()) throw DriveException(Problem.SIGN_IN, "he has to allow it again")
        return result.accessToken ?: throw DriveException(Problem.SIGN_IN, "no key")
    }

    fun store(context: Context) = DriveStore({ silentToken(context) })
}

/** What the Settings screen shows, kept on the phone. */
class BackupState(context: Context) {
    private val saved = context.getSharedPreferences("drive_backup", Context.MODE_PRIVATE)

    var connected: Boolean
        get() = saved.getBoolean("connected", false)
        set(value) = saved.edit().putBoolean("connected", value).apply()
    var account: String?
        get() = saved.getString("account", null)
        set(value) = saved.edit().putString("account", value).apply()
    var lastSuccess: Long
        get() = saved.getLong("last_success", 0)
        set(value) = saved.edit().putLong("last_success", value).apply()

    /**
     * When Drive was last known to hold the cash book: a backup, or a night
     * with nothing new to send. For the backup widgets.
     */
    var checked: Long
        get() = saved.getLong("checked", 0)
        set(value) = saved.edit().putLong("checked", value).apply()

    /** Where the nightly backup goes: "drive", "phone" or "both". */
    var target: String
        get() = saved.getString("target", "drive") ?: "drive"
        set(value) = saved.edit().putString("target", value).apply()

    /** The folder on the phone he picked (a tree address), if any. */
    var folder: String?
        get() = saved.getString("folder", null)
        set(value) = saved.edit().putString("folder", value).apply()

    var phoneSuccess: Long
        get() = saved.getLong("phone_success", 0)
        set(value) = saved.edit().putLong("phone_success", value).apply()

    var phoneProblem: Boolean
        get() = saved.getBoolean("phone_problem", false)
        set(value) = saved.edit().putBoolean("phone_problem", value).apply()

    /** The mark of the last copy saved on the phone. */
    var phoneSent: String?
        get() = saved.getString("phone_sent", null)
        set(value) = saved.edit().putString("phone_sent", value).apply()

    /** Whether a night's backup goes anywhere at all. */
    val nightly: Boolean
        get() = (connected && target != "phone") || (folder != null && target != "drive")

    /** What went wrong the last time, until a backup works again. */
    var problem: String?
        get() = saved.getString("problem", null)
        set(value) = saved.edit().putString("problem", value).apply()

    /** The mark of the last copy that reached Drive. */
    var sent: String?
        get() = saved.getString("sent", null)
        set(value) = saved.edit().putString("sent", value).apply()

    /** The copy of the cash book that the night job sends. */
    var snapshot: String?
        get() = saved.getString("snapshot", null)
        set(value) = saved.edit().putString("snapshot", value).apply()

    /** Learns which account is connected, if not known yet. Blocks. */
    fun learnAccount(drive: DriveStore) {
        if (account != null) return
        try {
            account = drive.email()
        } catch (e: DriveException) {
            // Only the address on show is missing; try again another time.
        }
    }

    fun asMap(): Map<String, Any?> = mapOf(
        "connected" to connected,
        "account" to account,
        "lastSuccess" to lastSuccess.takeIf { it > 0 },
        "problem" to problem,
    )

    /** Backs up now and notes how it went. Blocks. Returns what went wrong, or null. */
    fun backUp(drive: DriveStore, file: File): Problem? {
        // Read first: the app may swap the copy while this one is going up.
        val mark = BackupRules.markOf(file)
        return try {
            BackupRules.backUp(drive, file, ZonedDateTime.now())
            sent = mark
            learnAccount(drive)
            lastSuccess = System.currentTimeMillis()
            checked = lastSuccess
            problem = null
            null
        } catch (e: DriveException) {
            problem = e.problem.code
            e.problem
        }
    }
}

object NightlySchedule {
    private const val NAME = "nightly-backup"

    fun start(context: Context) {
        val request = PeriodicWorkRequestBuilder<NightlyWorker>(24, TimeUnit.HOURS)
            .setInitialDelay(BackupRules.delayUntilNext(ZonedDateTime.now()).toMillis(), TimeUnit.MILLISECONDS)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.MINUTES)
            .build()
        WorkManager.getInstance(context)
            .enqueueUniquePeriodicWork(NAME, ExistingPeriodicWorkPolicy.UPDATE, request)
    }

    fun stop(context: Context) {
        WorkManager.getInstance(context).cancelUniqueWork(NAME)
    }
}

/** The night job: sends the latest copy of the cash book, without opening the app. */
class NightlyWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        val result = send()
        // The backup widgets say how the night went. A widget that cannot be
        // drawn must not undo that.
        try {
            CashWidget.refreshAll(applicationContext)
        } catch (e: Exception) {
            Log.w("NightlyWorker", "The widgets were not redrawn", e)
        }
        return result
    }

    private fun send(): Result {
        val state = BackupState(applicationContext)
        val file = File(state.snapshot ?: return Result.success())
        if (!file.exists()) return Result.success()
        if (state.folder != null && state.target != "drive") sendToPhone(state, file)
        if (!state.connected || state.target == "phone") return Result.success()
        return sendToDrive(state, file)
    }

    /** Tonight's copy in his folder. A problem is told to him, with no retry. */
    private fun sendToPhone(state: BackupState, file: File) {
        val tree = android.net.Uri.parse(state.folder)
        val mark = BackupRules.markOf(file)
        try {
            val here = PhoneFolder.list(applicationContext, tree).isNotEmpty()
            if (mark != null && mark == state.phoneSent && here) {
                state.phoneSuccess = System.currentTimeMillis()
                state.phoneProblem = false
                return
            }
            PhoneFolder.write(applicationContext, tree, file, ZonedDateTime.now())
            state.phoneSent = mark
            state.phoneSuccess = System.currentTimeMillis()
            state.phoneProblem = false
        } catch (e: Exception) {
            state.phoneProblem = true
            Notices.post(
                applicationContext, "n1", "The cash book was not saved on the phone",
                "Open Backup and Restore and choose the folder again.", "backup",
            )
        }
    }

    private fun sendToDrive(state: BackupState, file: File): Result {
        val drive = DriveAccess.store(applicationContext)
        try {
            if (BackupRules.nothingNew(drive, BackupRules.markOf(file), state.sent)) {
                state.problem = null
                state.checked = System.currentTimeMillis()
                Notices.post(applicationContext, "n3", "Backed up", "Your cash book is safe in Google Drive.")
                return Result.success()
            }
        } catch (e: DriveException) {
            // The backup below meets the same problem and reports it.
        }
        val problem = state.backUp(drive, file)
        if (problem == null) {
            Notices.post(applicationContext, "n3", "Backed up", "Your cash book is safe in Google Drive.")
            return Result.success()
        }
        val attempt = runAttemptCount + 1
        if (BackupRules.shouldTell(problem, attempt)) Notice.failed(applicationContext, problem)
        return if (BackupRules.shouldRetry(problem, attempt)) Result.retry() else Result.success()
    }
}

/** The notice shown when a night's backup could not be made. */
object Notice {
    private const val CHANNEL = "backup2"

    private fun text(problem: Problem) = when (problem) {
        Problem.NO_INTERNET -> "No internet. It will try again."
        Problem.SIGN_IN -> "Open the app and connect your Google account again."
        Problem.REFUSED -> "Google Drive did not accept it. Is your Drive full?"
        else -> "Google Drive had a problem. It will try again."
    }

    fun failed(context: Context, problem: Problem) {
        if (!NoticeRules.isOn(WidgetStore.read(context), "n1")) return
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.deleteNotificationChannel("backup") // the old silent one
        manager.createNotificationChannel(Notices.loudChannel("Backup", CHANNEL))
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notice = android.app.Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_notice)
            .setContentTitle("The cash book was not backed up")
            .setContentText(text(problem))
            .setStyle(android.app.Notification.BigTextStyle().bigText(text(problem)))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        manager.notify(1, notice)
    }
}
