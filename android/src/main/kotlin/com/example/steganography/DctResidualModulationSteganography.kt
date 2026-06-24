package com.example.steganography

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sqrt

internal object DctResidualModulationSteganography {

    private val MAGIC = byteArrayOf(0x53, 0x54, 0x47, 0x34)
    private const val DELTA = 28.0
    private const val LIM = 500.0
    private const val REPETITION = 7

    private val PAIRS = arrayOf(
        intArrayOf(0, 1, 1, 0),
        intArrayOf(0, 2, 2, 0),
        intArrayOf(1, 2, 2, 1),
        intArrayOf(1, 3, 3, 1),
    )

    fun embedPng(pngBytes: ByteArray, data: ByteArray): ByteArray {
        val outputJpeg = CarrierFormat.isJpegCarrier(pngBytes)
        if (data.size < 8 || !data.sliceArray(0..3).contentEquals(MAGIC)) {
            throw IllegalArgumentException("INVALID_PAYLOAD")
        }

        if (outputJpeg) {
            return JpegCoefNative.embedPayloadDrm(pngBytes, data)
                ?: throw IllegalArgumentException("CAPACITY_EXCEEDED")
        }

        val decoded = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size)
            ?: throw IllegalArgumentException("INVALID_PNG")
        val argb = ensureArgb8888(decoded)
        val bitmap = argb

        val w = bitmap.width
        val h = bitmap.height
        if (w < 8 || h < 8) {
            bitmap.recycle()
            throw IllegalArgumentException("IMAGE_TOO_SMALL")
        }
        val bw = w / 8
        val bh = h / 8
        val blockCount = bw * bh
        val totalBits = data.size * 8
        if (totalBits > blockCount / REPETITION) {
            bitmap.recycle()
            throw IllegalArgumentException("CAPACITY_EXCEEDED")
        }

        val pixels = IntArray(w * h)
        bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
        bitmap.recycle()
        val y = extractY(pixels, w, h)

        for (bitIdx in 0 until totalBits) {
            val byte = data[bitIdx / 8].toInt() and 0xFF
            val bit = (byte shr (7 - bitIdx % 8)) and 1
            for (rep in 0 until REPETITION) {
                val blockIdx = bitIdx * REPETITION + rep
                if (blockIdx >= blockCount) break
                val bx = blockIdx % bw
                val by = blockIdx / bw
                val F = dct2D(getYBlock(y, w, h, bx, by))
                for (pair in PAIRS) {
                    embedBitInPair(F, bit, pair[0], pair[1], pair[2], pair[3])
                }
                putYBlock(y, w, h, bx, by, idct2D(F))
            }
        }

        applyYToRgb(pixels, y, w, h)
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(pixels, 0, w, 0, 0, w, h)
        return CarrierFormat.encodeBitmap(out, outputJpeg, if (outputJpeg) 85 else 100)
    }

    fun extractPng(pngBytes: ByteArray): ByteArray? {
        if (CarrierFormat.isJpegCarrier(pngBytes)) {
            JpegCoefNative.extractPayloadDrm(pngBytes)?.let { return it }
        }

        val raw = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size) ?: return null
        val bitmap = if (raw.config == Bitmap.Config.ARGB_8888) raw
                     else raw.copy(Bitmap.Config.ARGB_8888, false)?.also { raw.recycle() } ?: raw

        val w = bitmap.width
        val h = bitmap.height
        if (w < 8 || h < 8) { bitmap.recycle(); return null }

        val bw = w / 8
        val bh = h / 8
        val blockCount = bw * bh
        val maxBits = blockCount / REPETITION
        if (maxBits < 64) {
            bitmap.recycle()
            return null
        }

        val pixels = IntArray(w * h)
        bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
        bitmap.recycle()
        val y = extractY(pixels, w, h)

        val bits = ArrayList<Int>(maxBits)
        for (bitIdx in 0 until maxBits) {
            var votesFor1 = 0
            for (rep in 0 until REPETITION) {
                val blockIdx = bitIdx * REPETITION + rep
                if (blockIdx >= blockCount) break
                val bx = blockIdx % bw
                val by = blockIdx / bw
                val F = dct2D(getYBlock(y, w, h, bx, by))
                for (pair in PAIRS) {
                    if (F[pair[0]][pair[1]] >= F[pair[2]][pair[3]]) votesFor1++
                }
            }
            bits.add(if (votesFor1 * 2 >= REPETITION * PAIRS.size) 1 else 0)
        }

        if (bits.size < 64) return null
        val header = bitsToBytes(bits, 0, 8)
        if (!header.sliceArray(0..3).contentEquals(MAGIC)) {
            return null
        }
        val len = ((header[4].toInt() and 0xFF) shl 24) or
            ((header[5].toInt() and 0xFF) shl 16) or
            ((header[6].toInt() and 0xFF) shl 8) or
            (header[7].toInt() and 0xFF)
        if (len < 0 || 8 + len > 10_000_000) {
            return null
        }
        val totalBytes = 8 + len
        if (totalBytes * 8 > bits.size) {
            return null
        }
        return bitsToBytes(bits, 0, totalBytes)
    }

    private fun ensureArgb8888(bitmap: Bitmap): Bitmap {
        if (bitmap.config == Bitmap.Config.ARGB_8888) return bitmap
        val copy = bitmap.copy(Bitmap.Config.ARGB_8888, false)
            ?: throw IllegalArgumentException("INVALID_PNG")
        bitmap.recycle()
        return copy
    }

    private fun embedBitInPair(F: Array<DoubleArray>, bit: Int, ua: Int, va: Int, ub: Int, vb: Int) {
        val target = if (bit == 1) DELTA else -DELTA
        var a = F[ua][va]
        var b = F[ub][vb]
        val adjust = (target - (a - b)) / 2.0
        a += adjust
        b -= adjust
        F[ua][va] = a.coerceIn(-LIM, LIM)
        F[ub][vb] = b.coerceIn(-LIM, LIM)
    }

    private fun extractY(pixels: IntArray, w: Int, h: Int): DoubleArray {
        val y = DoubleArray(w * h)
        for (i in 0 until w * h) {
            val p = pixels[i]
            y[i] = 0.299 * ((p shr 16) and 0xFF) +
                0.587 * ((p shr 8) and 0xFF) +
                0.114 * (p and 0xFF)
        }
        return y
    }

    private fun applyYToRgb(pixels: IntArray, y: DoubleArray, w: Int, h: Int) {
        for (i in 0 until w * h) {
            val p = pixels[i]
            val r0 = ((p shr 16) and 0xFF).toDouble()
            val g0 = ((p shr 8) and 0xFF).toDouble()
            val b0 = (p and 0xFF).toDouble()
            val d = y[i] - (0.299 * r0 + 0.587 * g0 + 0.114 * b0)
            val a = p and 0xFF000000.toInt()
            val r = (r0 + d).toInt().coerceIn(0, 255)
            val g = (g0 + d).toInt().coerceIn(0, 255)
            val b = (b0 + d).toInt().coerceIn(0, 255)
            pixels[i] = a or (r shl 16) or (g shl 8) or b
        }
    }

    private fun getYBlock(y: DoubleArray, w: Int, h: Int, bx: Int, by: Int): Array<DoubleArray> {
        val block = Array(8) { DoubleArray(8) }
        for (yy in 0..7) for (xx in 0..7) {
            val px = bx * 8 + xx; val py = by * 8 + yy
            block[yy][xx] = if (px < w && py < h) y[py * w + px] - 128.0 else 0.0
        }
        return block
    }

    private fun putYBlock(y: DoubleArray, w: Int, h: Int, bx: Int, by: Int, s: Array<DoubleArray>) {
        for (yy in 0..7) for (xx in 0..7) {
            val px = bx * 8 + xx; val py = by * 8 + yy
            if (px < w && py < h) y[py * w + px] = (s[yy][xx] + 128.0).coerceIn(0.0, 255.0)
        }
    }

    private fun dct2D(block: Array<DoubleArray>): Array<DoubleArray> {
        val n = 8
        val F = Array(n) { DoubleArray(n) }
        for (u in 0 until n) for (v in 0 until n) {
            var sum = 0.0
            for (yy in 0 until n) for (xx in 0 until n) {
                sum += block[yy][xx] *
                    cos(PI * u * (2 * xx + 1) / 16.0) *
                    cos(PI * v * (2 * yy + 1) / 16.0)
            }
            val cu = if (u == 0) 1.0 / sqrt(2.0) else 1.0
            val cv = if (v == 0) 1.0 / sqrt(2.0) else 1.0
            F[u][v] = 0.25 * cu * cv * sum
        }
        return F
    }

    private fun idct2D(F: Array<DoubleArray>): Array<DoubleArray> {
        val n = 8
        val block = Array(n) { DoubleArray(n) }
        for (yy in 0 until n) for (xx in 0 until n) {
            var sum = 0.0
            for (u in 0 until n) for (v in 0 until n) {
                val cu = if (u == 0) 1.0 / sqrt(2.0) else 1.0
                val cv = if (v == 0) 1.0 / sqrt(2.0) else 1.0
                sum += cu * cv * F[u][v] *
                    cos(PI * u * (2 * xx + 1) / 16.0) *
                    cos(PI * v * (2 * yy + 1) / 16.0)
            }
            block[yy][xx] = 0.25 * sum
        }
        return block
    }

    private fun bitsToBytes(bits: List<Int>, startBit: Int, byteCount: Int): ByteArray {
        val out = ByteArray(byteCount)
        for (i in 0 until byteCount) {
            var v = 0
            for (j in 0..7) v = (v shl 1) or bits[startBit + i * 8 + j]
            out[i] = v.toByte()
        }
        return out
    }
}
