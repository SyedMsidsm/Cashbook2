package com.abulhasan.cashbook.backup

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import java.io.File
import java.time.ZonedDateTime

/** The backups kept in a folder on the phone (or its SD card) that he picked. */
object PhoneFolder {
    /** How many nights are kept. */
    const val KEEP = 7

    data class Item(val id: String, val name: String, val size: Long, val modified: Long)

    /** Which of these backup names are older than the last [KEEP]. Names hold their date. */
    fun tooOld(names: List<String>): List<String> =
        names.filter { it.startsWith(BackupRules.PREFIX) }.sortedDescending().drop(KEEP)

    /** The name shown for a chosen folder, such as "Backups". */
    fun nameOf(tree: Uri): String =
        DocumentsContract.getTreeDocumentId(tree).substringAfter(':').ifEmpty { "Phone" }

    fun list(context: Context, tree: Uri): List<Item> {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        val found = mutableListOf<Item>()
        context.contentResolver.query(
            children,
            arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_SIZE,
                DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            ),
            null,
            null,
            null,
        )?.use {
            while (it.moveToNext()) {
                val name = it.getString(1) ?: continue
                if (name.startsWith(BackupRules.PREFIX)) found.add(Item(it.getString(0), name, it.getLong(2), it.getLong(3)))
            }
        }
        // Newest first: the names hold their date.
        return found.sortedByDescending { it.name }
    }

    /** Saves [snapshot] as tonight's backup, then removes those past the last [KEEP]. */
    fun write(context: Context, tree: Uri, snapshot: File, now: ZonedDateTime) {
        val resolver = context.contentResolver
        val root = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        val created = DocumentsContract.createDocument(resolver, root, "application/zip", BackupRules.fileName(now))
            ?: throw java.io.IOException("The folder did not accept the file")
        resolver.openOutputStream(created, "wt")!!.use { out -> snapshot.inputStream().use { it.copyTo(out) } }
        try {
            val all = list(context, tree)
            val old = tooOld(all.map { it.name }).toSet()
            all.filter { it.name in old }.forEach {
                DocumentsContract.deleteDocument(resolver, DocumentsContract.buildDocumentUriUsingTree(tree, it.id))
            }
        } catch (e: Exception) {
            // A tidy-up that fails is not a failed backup. Next time.
        }
    }

    fun copyTo(context: Context, tree: Uri, id: String, target: File) {
        val source = DocumentsContract.buildDocumentUriUsingTree(tree, id)
        target.parentFile?.mkdirs()
        context.contentResolver.openInputStream(source)!!.use { input ->
            target.outputStream().use { input.copyTo(it) }
        }
    }
}
