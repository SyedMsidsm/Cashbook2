package com.abulhasan.cashbook

import android.app.Activity
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.appdistribution.FirebaseAppDistribution

/**
 * New versions through Firebase App Distribution: when there is one, Google's
 * add-on asks him, downloads it and opens the phone's Install screen. The first
 * time it also asks him to sign in with the Google account that was invited.
 * It sends none of the cash book.
 *
 * shortcut: Google's add-on is a beta made for testers, and it must come out of
 * any build that goes to Google Play.
 */
object UpdateCheck {
    /**
     * For the update notification: the version a newer release has, if there is
     * one and he is already signed in as a tester. Null otherwise. Blocks.
     *
     * shortcut: a trial; Google may not allow this without the app open.
     */
    fun inBackground(context: android.content.Context): String? {
        if (FirebaseApp.getApps(context).isEmpty()) return null
        return try {
            val task = FirebaseAppDistribution.getInstance().checkForNewRelease()
            val release = com.google.android.gms.tasks.Tasks.await(task, 20, java.util.concurrent.TimeUnit.SECONDS)
            val mine = context.packageManager.getPackageInfo(context.packageName, 0).longVersionCode
            if (release != null && release.versionCode > mine) "${release.versionCode}" else null
        } catch (e: Exception) {
            Log.i("UpdateCheck", "No background check: ${e.message}")
            null
        }
    }

    fun run(activity: Activity) {
        // A build made without google-services.json has no Firebase to ask.
        if (FirebaseApp.getApps(activity).isEmpty()) return
        FirebaseAppDistribution.getInstance()
            .updateIfNewReleaseAvailable()
            // No internet, or he said no: the app carries on as it is.
            .addOnFailureListener { Log.i("UpdateCheck", "No update: ${it.message}") }
    }
}
