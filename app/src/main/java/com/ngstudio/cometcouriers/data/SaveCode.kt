package com.ngstudio.cometcouriers.data

import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import java.util.zip.GZIPInputStream
import java.util.zip.GZIPOutputStream
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/**
 * Offline progress transfer (Save Health, docs/MASTER_PLAN_V2.md N15): the whole save, gzipped, base64url, with a
 * signature so a mistyped or edited code is rejected. No account and no server: the player copies or shares the code
 * and pastes it on the new phone. The key only makes codes tamper-evident; it is not a secret worth protecting.
 * Format: "CC1." + data + "." + signature (base64url, no padding; '.' never appears inside).
 * Uses its own base64url so it runs on API 24 (java.util.Base64 needs API 26) and in plain JVM tests.
 */
object SaveCode {
    private const val PREFIX = "CC1."
    private val KEY = "comet-couriers/monsoon-market/save-code/v1".toByteArray()

    sealed class Result {
        data class Ok(val data: SaveData) : Result()
        data class Error(val reason: String) : Result()
    }

    fun encode(s: SaveData): String {
        val raw = ByteArrayOutputStream().also { bo -> GZIPOutputStream(bo).use { it.write(s.toJson().toString().toByteArray()) } }.toByteArray()
        val body = b64(raw)
        return PREFIX + body + "." + sign(body)
    }

    fun decode(code: String): Result {
        val c = code.trim().replace("\\s".toRegex(), "")
        if (!c.startsWith(PREFIX)) return Result.Error("That isn't a Comet Couriers transfer code.")
        val rest = c.removePrefix(PREFIX)
        val dash = rest.lastIndexOf('.')
        if (dash <= 0) return Result.Error("The code looks cut short. Copy the whole code and try again.")
        val body = rest.substring(0, dash)
        val sig = rest.substring(dash + 1)
        if (!MessageDigest.isEqual(sign(body).toByteArray(), sig.toByteArray())) return Result.Error("The code doesn't match its check mark. Copy it again, exactly.")
        return try {
            val bytes = unb64(body)
            val json = GZIPInputStream(ByteArrayInputStream(bytes)).use { it.readBytes() }.toString(Charsets.UTF_8)
            Result.Ok(SaveData.fromJson(JSONObject(json)))
        } catch (e: Exception) {
            Result.Error("The code couldn't be read. Copy it again, exactly.")
        }
    }

    private fun sign(body: String): String {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(KEY, "HmacSHA256"))
        val h = mac.doFinal(body.toByteArray())
        return b64(h.copyOf(9))
    }

    // ------------------------------------------------------------------ route codes (ghost runs, N20)

    /** v3 changed every track (docs/MASTER_PLAN_V3.md §5), so v1/v2 "CCR1." codes are refused. */
    private const val ROUTE_PREFIX = "CCR2."

    /** A shareable ghost run: {world, name, score, d, cfg, log} → "CCR2.<data>.<check>". */
    fun encodeRoute(ghost: JSONObject): String {
        val raw = ByteArrayOutputStream().also { bo -> GZIPOutputStream(bo).use { it.write(ghost.toString().toByteArray()) } }.toByteArray()
        val body = b64(raw)
        return ROUTE_PREFIX + body + "." + sign(body)
    }

    fun decodeRoute(code: String): JSONObject? {
        val c = code.trim().replace("\\s".toRegex(), "").let { t -> t.substring(maxOf(0, t.indexOf(ROUTE_PREFIX))) }
        if (!c.startsWith(ROUTE_PREFIX)) return null
        val rest = c.removePrefix(ROUTE_PREFIX)
        val dot = rest.lastIndexOf('.')
        if (dot <= 0) return null
        val body = rest.substring(0, dot)
        if (!MessageDigest.isEqual(sign(body).toByteArray(), rest.substring(dot + 1).toByteArray())) return null
        return try {
            val json = GZIPInputStream(ByteArrayInputStream(unb64(body))).use { it.readBytes() }.toString(Charsets.UTF_8)
            JSONObject(json).takeIf { it.has("cfg") && it.has("log") }
        } catch (e: Exception) {
            null
        }
    }

    /** Salted hash for the Family Mode PIN (never stored in plain text). */
    fun pinHash(pin: String): String {
        val d = MessageDigest.getInstance("SHA-256").digest(("cc-family:" + pin).toByteArray())
        return b64(d.copyOf(12))
    }

    private const val ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

    internal fun b64(data: ByteArray): String {
        val sb = StringBuilder((data.size * 4 + 2) / 3)
        var i = 0
        while (i < data.size) {
            val b0 = data[i].toInt() and 0xff
            val b1 = if (i + 1 < data.size) data[i + 1].toInt() and 0xff else 0
            val b2 = if (i + 2 < data.size) data[i + 2].toInt() and 0xff else 0
            sb.append(ABC[b0 shr 2]).append(ABC[((b0 and 3) shl 4) or (b1 shr 4)])
            if (i + 1 < data.size) sb.append(ABC[((b1 and 15) shl 2) or (b2 shr 6)])
            if (i + 2 < data.size) sb.append(ABC[b2 and 63])
            i += 3
        }
        return sb.toString()
    }

    internal fun unb64(s: String): ByteArray {
        val out = ByteArrayOutputStream(s.length * 3 / 4)
        var buf = 0
        var bits = 0
        for (ch in s) {
            val v = ABC.indexOf(ch)
            require(v >= 0) { "bad character" }
            buf = (buf shl 6) or v
            bits += 6
            if (bits >= 8) {
                bits -= 8
                out.write((buf shr bits) and 0xff)
            }
        }
        return out.toByteArray()
    }
}
