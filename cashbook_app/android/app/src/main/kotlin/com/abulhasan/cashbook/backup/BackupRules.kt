package com.abulhasan.cashbook.backup

import java.io.File
import java.time.Duration
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale

/** The backup rules that don't need a phone, so they can be tested on their own. */
object BackupRules {
    /** How many backups are kept in his Drive. */
    const val KEEP = 30
    const val PREFIX = "cashbook-backup-"

    /** The nightly backup runs around 2 at night. */
    const val HOUR = 2

    /** After this many tries in one night even a missing internet is shown to him. */
    const val TELL_AFTER = 3
    const val GIVE_UP_AFTER = 6

    fun fileName(now: ZonedDateTime): String =
        PREFIX + DateTimeFormatter.ofPattern("yyyyMMdd-HHmm", Locale.US).format(now) + ".zip"

    /** From [now] until the next 2:00 (a whole day if it is exactly 2:00). */
    fun delayUntilNext(now: ZonedDateTime): Duration {
        var next = now.toLocalDate().atTime(HOUR, 0).atZone(now.zone)
        if (!next.isAfter(now)) next = now.toLocalDate().plusDays(1).atTime(HOUR, 0).atZone(now.zone)
        return Duration.between(now, next)
    }

    /** Something only he can put right is told at once. */
    fun shouldTell(problem: Problem, attempt: Int): Boolean =
        if (problem == Problem.NO_INTERNET || problem == Problem.SERVER) attempt >= TELL_AFTER else true

    fun shouldRetry(problem: Problem, attempt: Int): Boolean =
        (problem == Problem.NO_INTERNET || problem == Problem.SERVER) && attempt < GIVE_UP_AFTER

    /** What the copy holds, as the app noted it beside the copy. */
    fun markOf(snapshot: File): String? =
        File(snapshot.path + ".sig").takeIf { it.exists() }?.readText()

    /**
     * Whether a night can be skipped: this very cash book was sent before,
     * and a backup is still in Drive (he may have deleted them).
     */
    fun nothingNew(drive: DriveStore, mark: String?, sent: String?): Boolean =
        mark != null && mark == sent &&
            drive.list(drive.ensureFolder()).any { it.name.startsWith(PREFIX) }

    /**
     * Uploads [snapshot] as a new backup and only then removes the oldest ones
     * beyond the last [KEEP]. A tidy-up that fails is not a failed backup.
     */
    fun backUp(drive: DriveStore, snapshot: File, now: ZonedDateTime) {
        val folder = drive.ensureFolder()
        val uploaded = drive.upload(folder, fileName(now), snapshot)
        try {
            drive.list(folder)
                .filter { it.name.startsWith(PREFIX) }
                .drop(KEEP)
                .filter { it.id != uploaded }
                .forEach { drive.delete(it.id) }
        } catch (e: DriveException) {
            // Next time.
        }
    }
}
