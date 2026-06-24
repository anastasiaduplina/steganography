package com.example.steganography

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.io.ByteArrayOutputStream

internal object DctSteganography {
    private val MAGIC = byteArrayOf(0x53, 0x54, 0x47, 0x32)
    private const val ROBUST_HEADER_LEN = 20
    private const val JPEG_QUALITY = 92

    fun embedPng(pngBytes: ByteArray, data: ByteArray): ByteArray {
        if (data.size < ROBUST_HEADER_LEN || !data.sliceArray(0..3).contentEquals(MAGIC)) {
            throw IllegalArgumentException("INVALID_PAYLOAD")
        }

        if (CarrierFormat.isJpegCarrier(pngBytes)) {
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size, opts)
            val w = opts.outWidth
            val h = opts.outHeight
            if (w < 8 || h < 8) throw IllegalArgumentException("IMAGE_TOO_SMALL")
            val blocks = (w / 8) * (h / 8)
            if (data.size * 8 > blocks) throw IllegalArgumentException("CAPACITY_EXCEEDED")
            return JpegCoefNative.embedPayload(pngBytes, data)
                ?: throw IllegalArgumentException("EMBED_FAILED")
        }

        val decoded = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size)
            ?: throw IllegalArgumentException("INVALID_PNG")
        val bitmap = ensureArgb8888(decoded)
        val w = bitmap.width
        val h = bitmap.height
        if (w < 8 || h < 8) {
            bitmap.recycle()
            throw IllegalArgumentException("IMAGE_TOO_SMALL")
        }
        val blocks = (w / 8) * (h / 8)
        if (data.size * 8 > blocks) {
            bitmap.recycle()
            throw IllegalArgumentException("CAPACITY_EXCEEDED")
        }
        val jpegBytes = bitmapToJpeg(bitmap, JPEG_QUALITY)
        bitmap.recycle()
        return JpegCoefNative.embedPayload(jpegBytes, data)
            ?: throw IllegalArgumentException("EMBED_FAILED")
    }

    fun extractPng(pngBytes: ByteArray): ByteArray? {
        if (!CarrierFormat.isJpegCarrier(pngBytes)) return null
        val header = JpegCoefNative.extractPayload(pngBytes, ROBUST_HEADER_LEN) ?: return null
        if (!header.sliceArray(0..3).contentEquals(MAGIC)) return null
        val encodedLen =
            ((header[12].toInt() and 0xFF) shl 24) or
            ((header[13].toInt() and 0xFF) shl 16) or
            ((header[14].toInt() and 0xFF) shl 8) or
            (header[15].toInt() and 0xFF)
        if (encodedLen < 0 || ROBUST_HEADER_LEN + encodedLen > 1_000_000) return null
        return JpegCoefNative.extractPayload(pngBytes, ROBUST_HEADER_LEN + encodedLen)
    }

    private fun bitmapToJpeg(bitmap: Bitmap, quality: Int): ByteArray {
        val os = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, quality, os)
        return os.toByteArray()
    }

    private fun ensureArgb8888(bitmap: Bitmap): Bitmap {
        if (bitmap.config == Bitmap.Config.ARGB_8888) return bitmap
        val copy = bitmap.copy(Bitmap.Config.ARGB_8888, false)
            ?: throw IllegalArgumentException("INVALID_PNG")
        bitmap.recycle()
        return copy
    }
}
