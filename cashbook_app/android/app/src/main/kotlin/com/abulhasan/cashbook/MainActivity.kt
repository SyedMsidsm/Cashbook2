package com.abulhasan.cashbook

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.provider.DocumentsContract
import android.speech.RecognizerIntent
import com.abulhasan.cashbook.backup.DriveChannel
import com.abulhasan.cashbook.widgets.CashWidget
import com.abulhasan.cashbook.widgets.WidgetStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

// FlutterFragmentActivity is needed by the fingerprint prompt (local_auth).
class MainActivity : FlutterFragmentActivity() {
    private var pendingSpeech: MethodChannel.Result? = null
    private val drive by lazy { DriveChannel(this) }
    private var pendingSave: Pair<File, MethodChannel.Result>? = null
    private var lookedForUpdate = false

    // What a home screen widget's tap asked for, until the app takes it.
    private var widgetTap: String? = null

    private fun keepTap(from: Intent) {
        widgetTap = from.getStringExtra(CashWidget.EXTRA_OPEN) ?: widgetTap
        // Taken once: turning the screen must not do it again.
        from.removeExtra(CashWidget.EXTRA_OPEN)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        keepTap(intent)
    }

    // Whether the phone's start-up screen has gone, and who is waiting to hear.
    private var startScreenGone = Build.VERSION.SDK_INT < 31
    private var waitingForStart: MethodChannel.Result? = null

    // Once each time the app starts, so that "No" is not asked again at once.
    override fun onResume() {
        super.onResume()
        Notices.visible = true
        if (lookedForUpdate) return
        lookedForUpdate = true
        UpdateCheck.run(this)
    }

    override fun onPause() {
        Notices.visible = false
        super.onPause()
    }

    // The microphone on the Notes box: the phone's own speech-to-text screen.
    // The phone does the listening, so the app needs no microphone permission.
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not when Android reopens the app from the recent apps list.
        if (savedInstanceState == null &&
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        ) {
            keepTap(intent)
        }
        // The intro waits for this. The start-up screen is the same plain blue,
        // so it is simply taken away.
        if (Build.VERSION.SDK_INT >= 31) {
            splashScreen.setOnExitAnimationListener { screen ->
                screen.remove()
                startScreenGone = true
                waitingForStart?.success(null)
                waitingForStart = null
            }
        }
        // His cash book is not shown on the phone's recent-apps screen.
        if (Build.VERSION.SDK_INT >= 33) {
            setRecentsScreenshotEnabled(false)
        } else {
            // Older Android has only this, which also blocks screenshots.
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cashbook/widgets")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        WidgetStore.save(this, call.arguments as String)
                        NoticeSchedule.start(this)
                        CashWidget.refreshAll(this)
                        result.success(null)
                    }
                    "list" -> {
                        val manager = android.appwidget.AppWidgetManager.getInstance(this)
                        result.success(
                            manager.installedProviders
                                .filter { it.provider.packageName == packageName }
                                .sortedBy { it.provider.className }
                                .map {
                                    mapOf(
                                        "id" to it.provider.className,
                                        "title" to it.loadLabel(packageManager),
                                        "about" to (it.loadDescription(this)?.toString() ?: ""),
                                    )
                                },
                        )
                    }
                    "add" -> {
                        // The phone asks him to confirm and picks the place.
                        val manager = android.appwidget.AppWidgetManager.getInstance(this)
                        val name = android.content.ComponentName(this, call.arguments as String)
                        result.success(
                            manager.isRequestPinAppWidgetSupported &&
                                manager.requestPinAppWidget(name, null, null),
                        )
                    }
                    "notice" -> {
                        val a = call.arguments as List<*>
                        Notices.post(this, a[0] as String, a[1] as String, a[2] as String, "home")
                        result.success(null)
                    }
                    "askNotices" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                            android.content.pm.PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 77)
                        }
                        result.success(null)
                    }
                    "takeTap" -> {
                        result.success(widgetTap)
                        widgetTap = null
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cashbook/start")
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "gone" -> result.notImplemented()
                    startScreenGone -> result.success(null)
                    else -> waitingForStart = result
                }
            }
        // Google Drive backup: the only part of the app that uses the internet.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DriveChannel.NAME)
            .setMethodCallHandler(drive)
        // "Save a copy": the phone's own Save screen, which offers the phone's
        // storage and Google Drive. It needs no storage permission.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cashbook/files")
            .setMethodCallHandler { call, result ->
                if (call.method == "version") {
                    val info = packageManager.getPackageInfo(packageName, 0)
                    result.success("${info.versionName} (${info.longVersionCode})")
                    return@setMethodCallHandler
                }
                if (call.method != "save") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                pendingSave?.second?.success(false)
                pendingSave = File(call.argument<String>("path")!!) to result
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/zip")
                    .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                try {
                    startActivityForResult(intent, SAVE_CODE)
                } catch (e: ActivityNotFoundException) {
                    pendingSave = null
                    result.error("unavailable", "No way to save files on this phone", null)
                }
            }
        // The PDF export, made away from the screen's thread.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cashbook/pdf")
            .setMethodCallHandler { call, result ->
                if (call.method != "make") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val page = call.argument<Map<*, *>>("page")!!
                val file = File(call.argument<String>("path")!!)
                thread {
                    try {
                        PdfTable.write(page, file)
                        runOnUiThread { result.success(null) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("pdf", e.message, null) }
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cashbook/speech")
            .setMethodCallHandler { call, result ->
                if (call.method != "listen") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                pendingSpeech?.success(null)
                pendingSpeech = result
                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                    .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                    .putExtra(RecognizerIntent.EXTRA_LANGUAGE, call.argument<String>("locale") ?: "en-IN")
                try {
                    startActivityForResult(intent, SPEECH_CODE)
                } catch (e: ActivityNotFoundException) {
                    pendingSpeech = null
                    result.error("unavailable", "No voice typing on this phone", null)
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (drive.onActivityResult(requestCode, resultCode, data)) return
        if (requestCode == SAVE_CODE) {
            val (source, result) = pendingSave ?: return
            pendingSave = null
            val target = data?.data
            if (resultCode != Activity.RESULT_OK || target == null) {
                result.success(false)
                return
            }
            thread {
                try {
                    contentResolver.openOutputStream(target, "wt")!!.use { out ->
                        source.inputStream().use { it.copyTo(out) }
                    }
                    runOnUiThread { result.success(true) }
                } catch (e: Exception) {
                    // Half a backup must not look like a good one.
                    try {
                        DocumentsContract.deleteDocument(contentResolver, target)
                    } catch (ignored: Exception) {
                    }
                    runOnUiThread { result.error("save", e.message, null) }
                }
            }
            return
        }
        if (requestCode == SPEECH_CODE) {
            val words = if (resultCode == Activity.RESULT_OK) {
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            } else null
            pendingSpeech?.success(words)
            pendingSpeech = null
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    private companion object {
        const val SPEECH_CODE = 7788
        const val SAVE_CODE = 7789
    }
}
