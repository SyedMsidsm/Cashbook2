package com.abulhasan.cashbook.backup

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/** What went wrong. [code] is what the app's screens understand. */
enum class Problem(val code: String) {
    /** No internet, or Google could not be reached. */
    NO_INTERNET("no_internet"),

    /** The permission is gone or was never given: he has to connect again. */
    SIGN_IN("sign_in"),

    /** Drive said no, for example because it is full. */
    REFUSED("refused"),

    /** The backup is no longer there. */
    NOT_FOUND("not_found"),
    SERVER("server"),
}

class DriveException(val problem: Problem, message: String) : Exception(message)

/** One backup file in his Drive. [created] is Google's own date text. */
data class RemoteBackup(val id: String, val name: String, val size: Long, val created: String)

/**
 * Google Drive over plain web calls (adapted from Abul Hasan's Diary). With the
 * `drive.file` permission the app only ever sees the files it made itself,
 * which keeps the rest of his Drive private. Every call blocks: never use it on
 * the screen's thread.
 */
class DriveStore(
    private val accessToken: () -> String,
    private val api: String = "https://www.googleapis.com/drive/v3",
    private val uploads: String = "https://www.googleapis.com/upload/drive/v3",
) {
    companion object {
        const val FOLDER = "Cash Book backups"
        private const val FOLDER_MIME = "application/vnd.google-apps.folder"
        private const val ZIP = "application/zip"

        /** A name or id placed between single quotes in a Drive search. */
        fun quote(value: String) = "'" + value.replace("\\", "\\\\").replace("'", "\\'") + "'"

        private fun encode(value: String) = URLEncoder.encode(value, "UTF-8")
    }

    private fun failure(code: Int, body: String) = DriveException(
        when {
            code == 401 -> Problem.SIGN_IN
            code == 404 -> Problem.NOT_FOUND
            code == 429 || code >= 500 -> Problem.SERVER
            else -> Problem.REFUSED
        },
        "Drive said $code: ${body.take(200)}",
    )

    /** Runs one call. [send] writes the body; [read] gets a successful answer. */
    private fun <T> call(
        method: String,
        url: String,
        headers: Map<String, String> = emptyMap(),
        send: ((HttpURLConnection) -> Unit)? = null,
        read: (HttpURLConnection) -> T,
    ): T {
        val token = accessToken()
        var connection: HttpURLConnection? = null
        try {
            val c = URL(url).openConnection() as HttpURLConnection
            connection = c
            c.requestMethod = method
            c.connectTimeout = 30_000
            c.readTimeout = 60_000
            c.instanceFollowRedirects = false
            c.setRequestProperty("Authorization", "Bearer $token")
            for ((name, value) in headers) c.setRequestProperty(name, value)
            send?.invoke(c)
            val code = c.responseCode
            if (code !in 200..299) {
                val body = c.errorStream?.bufferedReader()?.use { it.readText() }.orEmpty()
                throw failure(code, body)
            }
            return read(c)
        } catch (e: IOException) {
            throw DriveException(Problem.NO_INTERNET, e.message ?: "network")
        } finally {
            connection?.disconnect()
        }
    }

    private fun json(c: HttpURLConnection): JSONObject {
        val text = c.inputStream.bufferedReader().use { it.readText() }
        return try {
            JSONObject(text)
        } catch (e: Exception) {
            throw DriveException(Problem.SERVER, "Drive sent something unreadable")
        }
    }

    private fun sendJson(value: JSONObject): (HttpURLConnection) -> Unit = { c ->
        val bytes = value.toString().toByteArray(Charsets.UTF_8)
        c.doOutput = true
        c.setRequestProperty("Content-Type", "application/json; charset=utf-8")
        c.setFixedLengthStreamingMode(bytes.size)
        c.outputStream.use { it.write(bytes) }
    }

    /**
     * The connected account's address, which the drive.file permission is
     * enough to ask Drive for. Null if Drive does not say.
     */
    fun email(): String? =
        call("GET", "$api/about?fields=${encode("user(emailAddress)")}", read = ::json)
            .optJSONObject("user")
            ?.optString("emailAddress")
            ?.takeIf { it.isNotEmpty() }

    /** The backup folder, made if it is not there yet. */
    fun ensureFolder(): String {
        val search = "name = ${quote(FOLDER)} and mimeType = '$FOLDER_MIME' and trashed = false"
        val found = call("GET", "$api/files?q=${encode(search)}&fields=files(id)&pageSize=1", read = ::json)
            .optJSONArray("files")
        if (found != null && found.length() > 0) return found.getJSONObject(0).getString("id")
        val folder = JSONObject().put("name", FOLDER).put("mimeType", FOLDER_MIME)
        return call("POST", "$api/files?fields=id", send = sendJson(folder), read = ::json).getString("id")
    }

    /** Sends [file] in two calls, the way Drive wants big files; it is never all in memory. */
    fun upload(folder: String, name: String, file: File): String {
        val details = JSONObject().put("name", name).put("parents", JSONArray().put(folder))
        val session = call(
            "POST",
            "$uploads/files?uploadType=resumable&fields=id",
            headers = mapOf("X-Upload-Content-Type" to ZIP, "X-Upload-Content-Length" to "${file.length()}"),
            send = sendJson(details),
        ) { it.getHeaderField("Location") ?: throw DriveException(Problem.SERVER, "no upload address") }
        return call(
            "PUT",
            session,
            headers = mapOf("Content-Type" to ZIP),
            send = { c ->
                c.doOutput = true
                c.setFixedLengthStreamingMode(file.length())
                c.outputStream.use { out -> file.inputStream().use { it.copyTo(out) } }
            },
            read = ::json,
        ).getString("id")
    }

    /** The backups in the folder, newest first. */
    fun list(folder: String): List<RemoteBackup> {
        val all = ArrayList<RemoteBackup>()
        var page = ""
        do {
            val search = "${quote(folder)} in parents and trashed = false"
            val result = call(
                "GET",
                "$api/files?q=${encode(search)}&orderBy=${encode("createdTime desc")}" +
                    "&fields=${encode("nextPageToken,files(id,name,size,createdTime)")}&pageSize=100" +
                    if (page.isEmpty()) "" else "&pageToken=${encode(page)}",
                read = ::json,
            )
            val files = result.optJSONArray("files") ?: JSONArray()
            for (i in 0 until files.length()) {
                val f = files.getJSONObject(i)
                all += RemoteBackup(
                    f.getString("id"),
                    f.optString("name"),
                    f.optString("size").toLongOrNull() ?: 0L,
                    f.optString("createdTime"),
                )
            }
            page = result.optString("nextPageToken")
        } while (page.isNotEmpty())
        // Google's dates are all written the same way, so text order is time order.
        return all.sortedByDescending { it.created }
    }

    /** Writes the backup into [target]; a half-fetched file is removed. */
    fun download(id: String, target: File) {
        try {
            call("GET", "$api/files/${encode(id)}?alt=media") { c ->
                target.parentFile?.mkdirs()
                c.inputStream.use { input -> target.outputStream().use { input.copyTo(it) } }
            }
        } catch (e: Exception) {
            target.delete()
            throw e
        }
    }

    fun delete(id: String) {
        try {
            call("DELETE", "$api/files/${encode(id)}") { }
        } catch (e: DriveException) {
            if (e.problem != Problem.NOT_FOUND) throw e
        }
    }
}
