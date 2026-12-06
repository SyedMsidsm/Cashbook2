package com.abulhasan.cashbook.backup

import org.json.JSONArray
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.BufferedInputStream
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.URI
import java.net.URLDecoder
import java.time.ZoneId
import java.time.ZonedDateTime

/** One call that reached the pretend server, and what it answers. */
private class Call(
    val method: String,
    val uri: URI,
    val headers: Map<String, String>,
    val body: ByteArray,
) {
    var code = 200
    var answer = ByteArray(0)
    var location: String? = null

    fun reply(status: Int, bytes: ByteArray = ByteArray(0)) {
        code = status
        answer = bytes
    }

    fun json(value: JSONObject) = reply(200, value.toString().toByteArray())
}

/** Just enough of a web server for these tests (Android's tests have none). */
private class TinyServer(private val handle: (Call) -> Unit) {
    private val socket = ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))
    val port get() = socket.localPort

    fun start() {
        Thread {
            while (!socket.isClosed) {
                try {
                    socket.accept().use { serve(it) }
                } catch (e: java.io.IOException) {
                    // The server was stopped.
                }
            }
        }.apply { isDaemon = true }.start()
    }

    private fun serve(client: Socket) {
        val input = BufferedInputStream(client.getInputStream())
        fun line(): String {
            val text = StringBuilder()
            while (true) {
                val c = input.read()
                if (c < 0 || c == '\n'.code) return text.toString().trimEnd('\r')
                text.append(c.toChar())
            }
        }
        val request = line().split(' ')
        if (request.size < 2) return
        val headers = HashMap<String, String>()
        while (true) {
            val header = line()
            if (header.isEmpty()) break
            headers[header.substringBefore(':').lowercase()] = header.substringAfter(':').trim()
        }
        val length = headers["content-length"]?.toInt() ?: 0
        val body = ByteArray(length)
        var read = 0
        while (read < length) {
            val n = input.read(body, read, length - read)
            if (n < 0) break
            read += n
        }
        val call = Call(request[0], URI(request[1]), headers, body)
        handle(call)
        val out = client.getOutputStream()
        val head = "HTTP/1.1 ${call.code} X\r\nConnection: close\r\n" +
            (call.location?.let { "Location: $it\r\n" } ?: "") +
            "Content-Length: ${call.answer.size}\r\n\r\n"
        out.write(head.toByteArray())
        out.write(call.answer)
        out.flush()
    }

    fun stop() = socket.close()
}

/** A pretend Google Drive on this computer. */
private class FakeDrive {
    data class Item(val id: String, val name: String, val folder: Boolean, val created: String, var bytes: ByteArray = ByteArray(0))

    val items = ArrayList<Item>()
    val log = ArrayList<String>()
    val keys = HashSet<String>()
    var declared: String? = null

    /** The status every call gets instead, while set. */
    var failWith = 0
    var failUploadWith = 0
    var pageSize = 100

    /** What Drive says about the account; null leaves the address out. */
    var email: String? = "someone@example.com"
    private var next = 0
    private var uploading: Item? = null

    private val server = TinyServer(::handle)
    val base: String get() = "http://127.0.0.1:${server.port}"

    fun add(name: String, folder: Boolean = false): Item {
        val n = next++
        val item = Item("id$n", name, folder, "2026-01-01T00:00:%02d.%03dZ".format(n / 1000, n % 1000))
        items += item
        return item
    }

    private fun query(uri: URI): Map<String, String> =
        (uri.rawQuery ?: "").split('&').filter { it.isNotEmpty() }.associate {
            val (k, v) = it.split('=', limit = 2)
            k to URLDecoder.decode(v, "UTF-8")
        }

    private fun handle(call: Call) {
        val method = call.method
        val path = call.uri.path
        val q = query(call.uri)
        log += "$method $path"
        call.headers["authorization"]?.let { keys += it }
        when {
            failWith != 0 -> call.reply(failWith, "no".toByteArray())
            method == "POST" && path == "/upload/files" -> {
                val details = JSONObject(String(call.body))
                declared = call.headers["x-upload-content-length"]
                uploading = Item("pending", details.getString("name"), false, "")
                call.location = "$base/session"
            }
            method == "PUT" && path == "/session" -> {
                if (failUploadWith != 0) {
                    call.reply(failUploadWith, "full".toByteArray())
                } else {
                    val made = add(uploading!!.name)
                    made.bytes = call.body
                    call.json(JSONObject().put("id", made.id))
                }
            }
            method == "POST" && path == "/api/files" ->
                call.json(JSONObject().put("id", add(JSONObject(String(call.body)).getString("name"), true).id))
            method == "GET" && path == "/api/about" -> {
                val user = JSONObject()
                if (q["fields"] == "user(emailAddress)") email?.let { user.put("emailAddress", it) }
                call.json(JSONObject().put("user", user))
            }
            method == "GET" && path == "/api/files" && q.getValue("q").startsWith("name = ") -> {
                val found = JSONArray()
                items.filter { it.folder }.forEach { found.put(JSONObject().put("id", it.id)) }
                call.json(JSONObject().put("files", found))
            }
            method == "GET" && path == "/api/files" -> {
                val all = items.filter { !it.folder }.sortedByDescending { it.created }
                val from = q["pageToken"]?.toInt() ?: 0
                val page = JSONArray()
                all.drop(from).take(pageSize).forEach {
                    page.put(
                        JSONObject().put("id", it.id).put("name", it.name)
                            .put("size", it.bytes.size.toString()).put("createdTime", it.created),
                    )
                }
                val answer = JSONObject().put("files", page)
                if (from + pageSize < all.size) answer.put("nextPageToken", "${from + pageSize}")
                call.json(answer)
            }
            method == "GET" -> {
                val item = items.find { path.endsWith("/${it.id}") }
                if (item == null) call.reply(404) else call.reply(200, item.bytes)
            }
            method == "DELETE" -> {
                val gone = items.removeIf { path.endsWith("/${it.id}") }
                call.reply(if (gone) 204 else 404)
            }
            else -> call.reply(400)
        }
    }

    fun start() = server.start()

    fun stop() = server.stop()
}

class DriveStoreTest {
    @get:Rule
    val folder = TemporaryFolder()

    private val drive = FakeDrive()
    private lateinit var store: DriveStore
    private val night = ZonedDateTime.of(2026, 11, 30, 2, 0, 0, 0, ZoneId.of("Asia/Kolkata"))

    @Before
    fun start() {
        drive.start()
        store = DriveStore({ "key123" }, "${drive.base}/api", "${drive.base}/upload")
    }

    @After
    fun stop() = drive.stop()

    private fun snapshot(size: Int = 300_000) =
        folder.newFile().apply { writeBytes(ByteArray(size) { (it * 31).toByte() }) }

    private fun backups() = drive.items.filter { !it.folder }

    @Test
    fun aBackupArrivesWholeInItsOwnFolder() {
        val file = snapshot()
        BackupRules.backUp(store, file, night)
        assertEquals("Cash Book backups", drive.items.single { it.folder }.name)
        assertEquals("cashbook-backup-20261130-0200.zip", backups().single().name)
        assertArrayEquals(file.readBytes(), backups().single().bytes)
        assertEquals("300000", drive.declared)
        assertEquals(setOf("Bearer key123"), drive.keys)
    }

    @Test
    fun theFolderIsMadeOnlyOnce() {
        BackupRules.backUp(store, snapshot(10), night)
        BackupRules.backUp(store, snapshot(10), night)
        assertEquals(1, drive.items.count { it.folder })
    }

    @Test
    fun onlyTheLastThirtyStayAndOtherFilesAreLeftAlone() {
        drive.add("Cash Book backups", true)
        val other = drive.add("holiday.zip")
        val old = (1..35).map { drive.add("cashbook-backup-old-$it.zip") }
        drive.pageSize = 7
        BackupRules.backUp(store, snapshot(10), night)
        val ours = backups().filter { it.name.startsWith(BackupRules.PREFIX) }
        assertEquals(30, ours.size)
        assertTrue(ours.any { it.name == "cashbook-backup-20261130-0200.zip" })
        // The oldest six went; the newest of the old ones stayed.
        assertFalse(ours.any { it.id == old[5].id })
        assertTrue(ours.any { it.id == old[6].id })
        assertTrue(backups().any { it.id == other.id })
    }

    @Test
    fun aFailedUploadDeletesNothing() {
        drive.add("Cash Book backups", true)
        repeat(35) { drive.add("cashbook-backup-old-$it.zip") }
        drive.failUploadWith = 403
        val error = assertThrows(DriveException::class.java) {
            BackupRules.backUp(store, snapshot(10), night)
        }
        assertEquals(Problem.REFUSED, error.problem)
        assertEquals(35, backups().size)
        assertFalse(drive.log.any { it.startsWith("DELETE") })
    }

    @Test
    fun eachAnswerFromDriveBecomesAProblemHeCanUnderstand() {
        for ((code, problem) in listOf(
            401 to Problem.SIGN_IN, 403 to Problem.REFUSED, 404 to Problem.NOT_FOUND,
            429 to Problem.SERVER, 500 to Problem.SERVER,
        )) {
            drive.failWith = code
            val error = assertThrows(DriveException::class.java) { store.ensureFolder() }
            assertEquals("$code", problem, error.problem)
        }
    }

    @Test
    fun noConnectionIsSaidAsNoInternet() {
        drive.stop()
        val error = assertThrows(DriveException::class.java) { store.ensureFolder() }
        assertEquals(Problem.NO_INTERNET, error.problem)
    }

    @Test
    fun theListIsNewestFirstAcrossPages() {
        val made = (1..5).map { drive.add("cashbook-backup-$it.zip") }
        drive.pageSize = 2
        assertEquals(made.reversed().map { it.id }, store.list("any").map { it.id })
    }

    @Test
    fun aDownloadIsWholeAndAFailedOneLeavesNothing() {
        val item = drive.add("cashbook-backup-1.zip").apply { bytes = ByteArray(200_000) { it.toByte() } }
        val target = folder.root.resolve("sub/got.zip")
        store.download(item.id, target)
        assertArrayEquals(item.bytes, target.readBytes())
        val error = assertThrows(DriveException::class.java) { store.download("gone", target) }
        assertEquals(Problem.NOT_FOUND, error.problem)
        assertFalse(target.exists())
    }

    @Test
    fun driveSaysWhichAccountIsConnected() {
        assertEquals("someone@example.com", store.email())
        drive.email = null
        assertEquals(null, store.email())
    }

    @Test
    fun aNightIsSkippedOnlyWhenThisCashBookIsAlreadyInDrive() {
        val file = snapshot(10)
        assertEquals(null, BackupRules.markOf(file))
        java.io.File(file.path + ".sig").writeText("abc")
        assertEquals("abc", BackupRules.markOf(file))
        // Never sent, changed since, or no mark: send it.
        assertFalse(BackupRules.nothingNew(store, "abc", null))
        assertFalse(BackupRules.nothingNew(store, "abc", "old"))
        assertFalse(BackupRules.nothingNew(store, null, null))
        // Sent, but he has deleted every backup from Drive: send it again.
        assertFalse(BackupRules.nothingNew(store, "abc", "abc"))
        drive.add("holiday.zip")
        assertFalse(BackupRules.nothingNew(store, "abc", "abc"))
        BackupRules.backUp(store, file, night)
        assertTrue(BackupRules.nothingNew(store, "abc", "abc"))
    }

    @Test
    fun namesAreQuotedSafely() {
        assertEquals("'a\\'b\\\\c'", DriveStore.quote("a'b\\c"))
    }

    @Test
    fun theNightRunIsTheNextTwoOClock() {
        fun hours(h: Int, m: Int) = BackupRules.delayUntilNext(night.withHour(h).withMinute(m)).toMinutes()
        assertEquals(60, hours(1, 0))
        assertEquals(24 * 60, hours(2, 0))
        assertEquals(23 * 60 + 59, hours(2, 1))
        assertEquals(3 * 60, hours(23, 0))
    }

    @Test
    fun heIsToldAtOnceOnlyAboutWhatHeCanPutRight() {
        assertTrue(BackupRules.shouldTell(Problem.SIGN_IN, 1))
        assertTrue(BackupRules.shouldTell(Problem.REFUSED, 1))
        assertFalse(BackupRules.shouldTell(Problem.NO_INTERNET, 2))
        assertTrue(BackupRules.shouldTell(Problem.NO_INTERNET, 3))
        assertTrue(BackupRules.shouldRetry(Problem.NO_INTERNET, 5))
        assertFalse(BackupRules.shouldRetry(Problem.NO_INTERNET, 6))
        assertFalse(BackupRules.shouldRetry(Problem.SIGN_IN, 1))
    }
}
