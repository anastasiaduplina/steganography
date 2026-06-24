package com.example.steganography

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.io.ByteArrayOutputStream

internal object TelegramRobust2Steganography {

    private const val TELEGRAM_MAX_SIDE = 1280
    private const val TELEGRAM_JPEG_QUALITY = 80

    private val MAGIC = byteArrayOf(0x53, 0x54, 0x47, 0x32)

    fun embedPng(pngBytes: ByteArray, data: ByteArray): ByteArray {
        if (data.size < 8 || !data.sliceArray(0..3).contentEquals(MAGIC)) {
            throw IllegalArgumentException("INVALID_PAYLOAD")
        }

        val jpegBytes = toJpegQ80(pngBytes)
            ?: throw IllegalArgumentException("INVALID_PNG")

        val result = JpegCoefNative.embedPayloadRobust2(jpegBytes, data)
            ?: throw IllegalArgumentException("CAPACITY_EXCEEDED")

        return result
    }

    fun extractPng(pngBytes: ByteArray): ByteArray? {
        val jpegBytes = toJpegQ80(pngBytes) ?: return null
        return JpegCoefNative.extractPayloadRobust2(jpegBytes)
    }

    private fun toJpegQ80(imageBytes: ByteArray): ByteArray? {
        val bitmap = BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.size)
            ?: return null

        val maxSide = maxOf(bitmap.width, bitmap.height)
        val scaled: Bitmap = if (maxSide > TELEGRAM_MAX_SIDE) {
            val scale = TELEGRAM_MAX_SIDE.toDouble() / maxSide
            val nw = (bitmap.width * scale).toInt().coerceAtLeast(8)
            val nh = (bitmap.height * scale).toInt().coerceAtLeast(8)
            Bitmap.createScaledBitmap(bitmap, nw, nh, true).also {
                if (it !== bitmap) bitmap.recycle()
            }
        } else {
            bitmap
        }

        return ByteArrayOutputStream().also { os ->
            scaled.compress(Bitmap.CompressFormat.JPEG, TELEGRAM_JPEG_QUALITY, os)
            if (scaled !== bitmap) scaled.recycle()
        }.toByteArray()
    }
}
