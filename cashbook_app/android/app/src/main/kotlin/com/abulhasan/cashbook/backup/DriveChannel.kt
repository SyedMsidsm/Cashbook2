package com.abulhasan.cashbook.backup

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import com.google.android.gms.auth.api.identity.AuthorizationResult
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.auth.api.identity.RevokeAccessRequest
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/** What the Settings screen asks of Google Drive. */
class DriveChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object {
        const val NAME = "cashbook/drive"
        private const val CONSENT_CODE = 7790
        private const val NOTICE_CODE = 7791
        private const val FOLDER_CODE = 7792
    }

    private val state = BackupState(activity.applicationContext)
    private val client get() = Identity.getAuthorizationClient(activity)

    /** Waiting for the phone's folder chooser. */
    private var picking: MethodChannel.Result? = null

    /** Waiting for Google's own permission screen. */
    private var connecting: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(state.asMap())
            "connect" -> connect(call.argument<String>("snapshot")!!, result)
            "disconnect" -> disconnect(result)
            "backupNow" -> background(result) {
                val file = File(call.argument<String>("snapshot")!!)
                state.backUp(DriveAccess.store(activity.applicationContext), file)?.let {
                    throw DriveException(it, it.code)
                }
                null
            }
            "list" -> background(result) {
                val drive = DriveAccess.store(activity.applicationContext)
                drive.list(drive.ensureFolder()).map {
                    mapOf("id" to it.id, "size" to it.size, "created" to it.created)
                }
            }
            "download" -> background(result) {
                DriveAccess.store(activity.applicationContext)
                    .download(call.argument<String>("id")!!, File(call.argument<String>("path")!!))
                null
            }
            "phoneStatus" -> result.success(
                mapOf(
                    "target" to state.target,
                    "folder" to state.folder?.let { PhoneFolder.nameOf(android.net.Uri.parse(it)) },
                    "last" to state.phoneSuccess.takeIf { it > 0 },
                    "problem" to state.phoneProblem,
                ),
            )
            "setTarget" -> {
                state.target = call.argument<String>("target")!!
                call.argument<String>("snapshot")?.let { state.snapshot = it }
                val app = activity.applicationContext
                if (state.nightly) NightlySchedule.start(app) else NightlySchedule.stop(app)
                result.success(null)
            }
            "pickFolder" -> {
                call.argument<String>("snapshot")?.let { state.snapshot = it }
                picking?.success(false)
                picking = result
                try {
                    activity.startActivityForResult(
                        Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                        ),
                        FOLDER_CODE,
                    )
                } catch (e: ActivityNotFoundException) {
                    picking = null
                    result.error("folder", "No folder chooser on this phone", null)
                }
            }
            "phoneBackupNow" -> background(result) {
                val tree = android.net.Uri.parse(state.folder ?: throw java.io.IOException("No folder"))
                val file = File(call.argument<String>("snapshot")!!)
                try {
                    PhoneFolder.write(activity.applicationContext, tree, file, java.time.ZonedDateTime.now())
                } catch (e: Exception) {
                    state.phoneProblem = true
                    throw DriveException(Problem.REFUSED, e.message ?: "folder")
                }
                state.phoneSent = BackupRules.markOf(file)
                state.phoneSuccess = System.currentTimeMillis()
                state.phoneProblem = false
                null
            }
            "phoneList" -> background(result) {
                val tree = android.net.Uri.parse(state.folder ?: throw java.io.IOException("No folder"))
                PhoneFolder.list(activity.applicationContext, tree).map {
                    mapOf("id" to it.id, "size" to it.size, "created" to java.time.Instant.ofEpochMilli(it.modified).toString())
                }
            }
            "phoneDownload" -> background(result) {
                val tree = android.net.Uri.parse(state.folder ?: throw java.io.IOException("No folder"))
                PhoneFolder.copyTo(activity.applicationContext, tree, call.argument<String>("id")!!, File(call.argument<String>("path")!!))
                null
            }
            "batterySettings" -> {
                try {
                    activity.startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
            }
            else -> result.notImplemented()
        }
    }

    /** Runs [work] off the screen's thread; a Drive problem comes back as its code. */
    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        thread {
            try {
                val value = work()
                activity.runOnUiThread { result.success(value) }
            } catch (e: DriveException) {
                activity.runOnUiThread { result.error(e.problem.code, e.message, null) }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error(Problem.SERVER.code, e.message, null) }
            }
        }
    }

    private fun connect(snapshot: String, result: MethodChannel.Result) {
        connecting?.success(false)
        connecting = result
        state.snapshot = snapshot
        client.authorize(DriveAccess.request)
            .addOnSuccessListener { answer ->
                if (!answer.hasResolution()) {
                    connected(answer)
                    return@addOnSuccessListener
                }
                try {
                    // Google's own screen: he chooses the account and allows it.
                    activity.startIntentSenderForResult(
                        answer.pendingIntent!!.intentSender, CONSENT_CODE, null, 0, 0, 0,
                    )
                } catch (e: Exception) {
                    failed(Problem.SIGN_IN, e.message)
                }
            }
            .addOnFailureListener { failed(DriveAccess.problemOf(it), it.message) }
    }

    private fun connected(answer: AuthorizationResult) {
        state.connected = true
        state.sent = null
        @Suppress("DEPRECATION")
        state.account = answer.toGoogleSignInAccount()?.email
        state.problem = null
        NightlySchedule.start(activity.applicationContext)
        // So that a failed night's backup can be shown to him.
        if (Build.VERSION.SDK_INT >= 33 &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTICE_CODE)
        }
        val waiting = connecting
        connecting = null
        // Which account it is, before the screen is told.
        thread {
            state.learnAccount(DriveAccess.store(activity.applicationContext))
            activity.runOnUiThread { waiting?.success(true) }
        }
    }

    private fun failed(problem: Problem, message: String?) {
        connecting?.error(problem.code, message, null)
        connecting = null
    }

    /** True if [requestCode] was Google's permission screen. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == FOLDER_CODE) {
            val tree = data?.data
            val waiting = picking
            picking = null
            if (resultCode != Activity.RESULT_OK || tree == null) {
                waiting?.success(false)
                return true
            }
            activity.contentResolver.takePersistableUriPermission(
                tree,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
            )
            state.folder = tree.toString()
            state.phoneSent = null
            state.phoneProblem = false
            NightlySchedule.start(activity.applicationContext)
            waiting?.success(true)
            return true
        }
        if (requestCode != CONSENT_CODE) return false
        if (resultCode != Activity.RESULT_OK || data == null) {
            // He closed it.
            connecting?.success(false)
            connecting = null
            return true
        }
        try {
            connected(client.getAuthorizationResultFromIntent(data))
        } catch (e: Exception) {
            failed(DriveAccess.problemOf(e), e.message)
        }
        return true
    }

    /** Takes the permission back, so that connecting again asks which account. */
    private fun disconnect(result: MethodChannel.Result) {
        thread {
            // Taking the permission back needs the account's address.
            state.learnAccount(DriveAccess.store(activity.applicationContext))
            activity.runOnUiThread { forget(result) }
        }
    }

    private fun forget(result: MethodChannel.Result) {
        val account = state.account
        state.connected = false
        state.sent = null
        state.account = null
        state.problem = null
        state.lastSuccess = 0
        if (!state.nightly) NightlySchedule.stop(activity.applicationContext)
        if (account == null) {
            result.success(null)
            return
        }
        client.revokeAccess(
            RevokeAccessRequest.builder()
                .setAccount(android.accounts.Account(account, "com.google"))
                .setScopes(listOf(com.google.android.gms.common.api.Scope(DriveAccess.SCOPE)))
                .build(),
        )
            // Already gone, or no internet: connecting still starts afresh.
            .addOnCompleteListener { result.success(null) }
    }
}
