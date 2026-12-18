package com.nirjas.app.data.daily

import android.content.Context
import android.util.AtomicFile
import com.google.gson.JsonObject
import com.google.gson.JsonParser
import java.io.File
import java.net.URI
import java.net.URL
import java.security.MessageDigest
import java.time.LocalDate
import java.time.ZoneId
import javax.net.ssl.HttpsURLConnection

data class TextPair(val bn: String, val en: String) {
    fun show(english: Boolean) = if (english) en else bn
}
data class Citation(val name: String, val url: String)
data class Report(val title: TextPair, val brief: TextPair, val detail: TextPair,
                  val sources: List<Citation>, val check: String, val comparisons: List<Citation>)
data class Term(val word: String, val meaning: TextPair, val example: String, val group: String)
data class Practice(val prompt: TextPair, val options: List<TextPair>, val correct: Int, val explanation: TextPair)
data class Briefing(val date: LocalDate, val stories: List<Report>, val words: List<Term>,
                    val quiz: List<Practice>, val digest: String)

object BriefingCodec {
    private fun JsonObject.text(key: String): String {
        val value = get(key).asJsonPrimitive
        require(value.isString)
        return value.asString.also { require(it.isNotBlank() && it.length <= 6000) }
    }

    private fun JsonObject.pair(key: String): TextPair =
        getAsJsonObject(key).let { TextPair(it.text("bn"), it.text("en")) }

    private fun JsonObject.rows(key: String, minimum: Int = 1): List<JsonObject> =
        getAsJsonArray(key).also { require(it.size() in minimum..150) }.map { it.asJsonObject }

    private fun citation(item: JsonObject): Citation {
        val url = item.text("url")
        val uri = URI(url)
        require(uri.scheme == "https" && uri.userInfo == null && uri.port == -1 &&
            uri.host?.contains('.') == true && uri.rawAuthority == uri.host)
        return Citation(item.text("name"), url)
    }

    fun parse(raw: String, today: LocalDate = LocalDate.now(ZoneId.of("Asia/Dhaka"))): Briefing {
        require(raw.length <= 1_500_000)
        val envelope = JsonParser.parseString(raw).asJsonObject
        val body = envelope["payload"].asString
        val digest = MessageDigest.getInstance("SHA-256").digest(body.toByteArray())
            .joinToString("") { "%02x".format(it.toInt() and 255) }
        require(digest == envelope.text("sha256"))
        val doc = JsonParser.parseString(body).asJsonObject
        require(doc.text("schema") == "nirjas.daily.v1" && doc.text("status") == "published")
        val date = LocalDate.parse(doc.text("date"))
        require(!date.isAfter(today))
        val stories = doc.rows("stories").map { row ->
            val check = row.text("check")
            val refs = row.rows("comparisons", 0).map(::citation)
            require(check in setOf("single", "unconfirmed", "overlap", "conflict"))
            require((check in setOf("overlap", "conflict")) == refs.isNotEmpty())
            Report(row.pair("title"), row.pair("brief"), row.pair("detail"),
                row.rows("sources").map(::citation), check, refs)
        }
        val words = doc.rows("words").map { row ->
            Term(row.text("word"), row.pair("meaning"), row.text("example"), row.text("group"))
        }
        val quiz = doc.rows("quiz").map { row ->
            val options = row.rows("options").map { TextPair(it.text("bn"), it.text("en")) }
            val index = row["correct"].asJsonPrimitive
            require(index.isNumber && index.asString in setOf("0", "1", "2", "3"))
            require(options.size == 4 && options.map { it.bn }.distinct().size == 4 &&
                options.map { it.en }.distinct().size == 4)
            Practice(row.pair("prompt"), options, index.asInt, row.pair("explanation"))
        }
        return Briefing(date, stories, words, quiz, digest)
    }
}

class BriefingStore(context: Context) {
    private val app = context.applicationContext
    private val cache = AtomicFile(File(app.filesDir, "nirjas-daily.json"))

    companion object {
        private const val LOCATION =
            "https://raw.githubusercontent.com/Amiroudro/nirjas-engine/delivery/latest.json"
        private val lock = Any()
    }

    fun offline(): Briefing? = synchronized(lock) {
        val cached = runCatching { BriefingCodec.parse(cache.readFully().decodeToString()) }.getOrNull()
        val bundled = runCatching {
            app.assets.open("daily.json").bufferedReader().use { BriefingCodec.parse(it.readText()) }
        }.getOrNull()
        listOfNotNull(cached, bundled).maxByOrNull { it.date }
    }

    fun refresh(): Briefing {
        val conn = URL(LOCATION).openConnection() as HttpsURLConnection
        try {
            conn.instanceFollowRedirects = false
            conn.connectTimeout = 8_000
            conn.readTimeout = 12_000
            conn.useCaches = false
            require(conn.responseCode == 200)
            val bytes = conn.inputStream.use { input ->
                val buffer = java.io.ByteArrayOutputStream()
                val block = ByteArray(8192)
                while (true) {
                    val n = input.read(block)
                    if (n == -1) break
                    require(buffer.size() + n <= 1_500_000)
                    buffer.write(block, 0, n)
                }
                buffer.toByteArray()
            }
            val result = BriefingCodec.parse(bytes.decodeToString(throwOnInvalidSequence = true))
            synchronized(lock) {
                val current = offline()
                require(current == null || !result.date.isBefore(current.date))
                val out = cache.startWrite()
                try {
                    out.write(bytes)
                    cache.finishWrite(out)
                } catch (e: Exception) {
                    cache.failWrite(out)
                    throw e
                }
            }
            return result
        } finally {
            conn.disconnect()
        }
    }
}
