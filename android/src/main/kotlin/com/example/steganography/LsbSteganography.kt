package com.example.steganography

import android.graphics.Bitmap
import android.graphics.BitmapFactory
internal object LsbSteganography {
    private val MAGIC = byteArrayOf(0x53, 0x54, 0x47, 0x31)

    fun embedPng(pngBytes: ByteArray, data: ByteArray): ByteArray {
        // LSB lives in pixel LSBs — JPEG recompression destroys them. Always emit PNG.
        val bitmap = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size)
            ?: throw IllegalArgumentException("INVALID_PNG")
        val w = bitmap.width
        val h = bitmap.height
        val totalBits = data.size * 8
        if (w == 0 || h == 0 || totalBits > w.toLong() * h * 3) {
            bitmap.recycle()
            throw IllegalArgumentException("CAPACITY_EXCEEDED")
        }
        val pixels = IntArray(w * h)
        bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
        var bitIndex = 0
        outer@ for (y in 0 until h) {
            for (x in 0 until w) {
                if (bitIndex >= totalBits) break@outer
                val idx = y * w + x
                var p = pixels[idx]
                var r = (p shr 16) and 0xFF
                var g = (p shr 8) and 0xFF
                var b = p and 0xFF
                val a = p and -0x1000000
                for (ch in 0..2) {
                    if (bitIndex >= totalBits) break
                    val bit =
                        ((data[bitIndex / 8].toInt() and 0xFF) shr (7 - (bitIndex % 8))) and 1
                    when (ch) {
                        0 -> r = (r and 0xFE) or bit
                        1 -> g = (g and 0xFE) or bit
                        2 -> b = (b and 0xFE) or bit
                    }
                    bitIndex++
                }
                pixels[idx] = a or (r shl 16) or (g shl 8) or b
            }
        }
        if (bitIndex < totalBits) {
            bitmap.recycle()
            throw IllegalArgumentException("CAPACITY_EXCEEDED")
        }
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(pixels, 0, w, 0, 0, w, h)
        bitmap.recycle()
        return CarrierFormat.encodeBitmap(out, asJpeg = false)
    }

    fun extractPng(pngBytes: ByteArray): ByteArray? {
        val bitmap = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size) ?: return null
        val w = bitmap.width
        val h = bitmap.height
        val pixels = IntArray(w * h)
        bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
        bitmap.recycle()
        val bits = ArrayList<Int>(w * h * 3)
        for (y in 0 until h) {
            for (x in 0 until w) {
                val p = pixels[y * w + x]
                val r = (p shr 16) and 0xFF
                val g = (p shr 8) and 0xFF
                val b = p and 0xFF
                bits.add(r and 1)
                bits.add(g and 1)
                bits.add(b and 1)
            }
        }
        if (bits.size < 64) return null
        val header = bitsToBytes(bits, 0, 8)
        if (!header.sliceArray(0..3).contentEquals(MAGIC)) return null
        val len = ((header[4].toInt() and 0xFF) shl 24) or
            ((header[5].toInt() and 0xFF) shl 16) or
            ((header[6].toInt() and 0xFF) shl 8) or
            (header[7].toInt() and 0xFF)
        if (len < 0 || 8 + len > 100_000_000) return null
        val totalBytes = 8 + len
        if (totalBytes * 8 > bits.size) return null
        return bitsToBytes(bits, 0, totalBytes)
    }

    private fun bitsToBytes(bits: List<Int>, startBit: Int, byteCount: Int): ByteArray {
        val out = ByteArray(byteCount)
        for (i in 0 until byteCount) {
            var v = 0
            for (j in 0..7) {
                v = (v shl 1) or bits[startBit + i * 8 + j]
            }
            out[i] = v.toByte()
        }
        return out
    }

}
