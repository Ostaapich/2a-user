package com.twoalogistic.user

import android.graphics.Rect
import android.os.SystemClock
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.util.UUID
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

internal data class ScreenTranslationConfig(
    val endpoint: URL,
    val token: String,
    val accent: Int,
    val chineseUi: Boolean,
)

internal data class ScreenTextBlock(val id: String, val text: String, val bounds: Rect)

internal class ScreenTranslationFailure(val code: String) : IOException(code)

private const val FRAME_TIMEOUT_MS = 15_000
private const val FRAME_READ_TIMEOUT_MS = FRAME_TIMEOUT_MS + 2_000

internal class ScreenTranslationClient(private val config: ScreenTranslationConfig) {
    private val sessionId = UUID.randomUUID().toString()
    private val sessionEndpoint = URL(config.endpoint.toString().removeSuffix("/v1") + "/session")
    private val executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val lock = Any()
    private var connection: HttpURLConnection? = null
    private var closed = false

    // The lease and frame sequence are accessed only on the network executor.
    private var leaseRequested = false
    private var active = false
    private var frameId = 0
    private var retryAt = 0L

    fun translate(blocks: List<ScreenTextBlock>, finish: (Result<List<ScreenTextBlock>>) -> Unit) {
        synchronized(lock) {
            if (closed) return
            executor.execute {
                finish(runCatching { translateNow(blocks) })
            }
        }
    }

    private fun translateNow(blocks: List<ScreenTextBlock>): List<ScreenTextBlock> {
        if (SystemClock.elapsedRealtime() < retryAt) throw ScreenTranslationFailure("RATE_LIMITED")
        if (!active) {
            leaseRequested = true
            val lease = post(sessionEndpoint, JSONObject().put("sessionId", sessionId))
            if (lease.optString("sessionId") != sessionId || lease.optString("status") != "active") {
                throw ScreenTranslationFailure("INVALID_RESPONSE")
            }
            active = true
        }

        val request = JSONObject()
            .put("sessionId", sessionId)
            .put("frameId", ++frameId)
            .put("sourceLanguage", "zh-Hans")
            .put("targetLanguage", "ru")
            .put("clientTimeoutMs", FRAME_TIMEOUT_MS)
            .put("allowPartial", false)
            .put("blocks", JSONArray().apply {
                blocks.forEach { put(JSONObject().put("id", it.id).put("text", it.text)) }
            })
        val response = post(config.endpoint, request, readTimeoutMs = FRAME_READ_TIMEOUT_MS)
        if (response.optString("sessionId") != sessionId ||
            response.optInt("frameId") != frameId ||
            response.optString("status") != "ok" || response.has("failedBlocks")
        ) throw ScreenTranslationFailure("INVALID_RESPONSE")

        val available = blocks.associateBy { it.id }
        val translations = response.getJSONArray("translations")
        val seen = mutableSetOf<String>()
        val translated = List(translations.length()) { index ->
            val row = translations.getJSONObject(index)
            val id = row.getString("id")
            val original = available[id]
            val text = row.get("text") as? String
            if (original == null || !seen.add(id) || text.isNullOrBlank() || text.length > 4096) {
                throw ScreenTranslationFailure("INVALID_RESPONSE")
            }
            original.copy(text = text)
        }
        if (seen.size != blocks.size) {
            throw ScreenTranslationFailure("INVALID_RESPONSE")
        }
        val byId = translated.associateBy { it.id }
        return blocks.map { byId.getValue(it.id) }
    }

    private fun post(
        endpoint: URL,
        payload: JSONObject,
        stopping: Boolean = false,
        readTimeoutMs: Int = 10_000,
    ): JSONObject {
        val call = endpoint.openConnection() as HttpURLConnection
        synchronized(lock) {
            if (closed && !stopping) throw ScreenTranslationFailure("CANCELLED")
            connection = call
        }
        try {
            call.instanceFollowRedirects = false
            call.requestMethod = "POST"
            call.connectTimeout = if (stopping) 2000 else 4000
            call.readTimeout = if (stopping) 2000 else readTimeoutMs
            call.doOutput = true
            call.setRequestProperty("Content-Type", "application/json")
            call.setRequestProperty("Authorization", "Bearer ${config.token}")
            val bytes = payload.toString().toByteArray(Charsets.UTF_8)
            call.setFixedLengthStreamingMode(bytes.size)
            call.outputStream.use { it.write(bytes) }
            val status = call.responseCode
            if (stopping) return JSONObject()
            val stream = if (status == 200) call.inputStream else call.errorStream
            val raw = stream?.use {
                val output = ByteArrayOutputStream()
                val buffer = ByteArray(4096)
                while (true) {
                    val count = it.read(buffer)
                    if (count < 0) break
                    if (output.size() + count > 64 * 1024) {
                        throw ScreenTranslationFailure("INVALID_RESPONSE")
                    }
                    output.write(buffer, 0, count)
                }
                output.toString(Charsets.UTF_8.name())
            }
            if (status == 200) return JSONObject(raw ?: "")
            if (status == 429) {
                val seconds = call.getHeaderField("Retry-After")?.toIntOrNull()?.coerceIn(1, 300) ?: 10
                retryAt = SystemClock.elapsedRealtime() + seconds * 1000L
            }
            val code = runCatching {
                JSONObject(raw ?: "").optJSONObject("error")?.optString("code")
            }.getOrNull()
            throw ScreenTranslationFailure(when (status) {
                401 -> "UNAUTHORIZED"
                403 -> if (code == "ACCESS_EXPIRED") code else "UNAUTHORIZED"
                429 -> "RATE_LIMITED"
                408, 504 -> "TIMEOUT"
                else -> "UNAVAILABLE"
            })
        } catch (_: SocketTimeoutException) {
            throw ScreenTranslationFailure("TIMEOUT")
        } finally {
            synchronized(lock) {
                if (connection === call) connection = null
            }
            call.disconnect()
        }
    }

    fun close() {
        val inFlight = synchronized(lock) {
            if (closed) return
            closed = true
            executor.execute {
                if (leaseRequested) {
                    runCatching {
                        post(
                            sessionEndpoint,
                            JSONObject().put("sessionId", sessionId).put("action", "stop"),
                            stopping = true,
                        )
                    }
                }
            }
            executor.shutdown()
            connection
        }
        inFlight?.disconnect()
    }
}
