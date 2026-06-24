package com.example.steganography

import android.graphics.Bitmap
import java.io.ByteArrayOutputStream

internal object CarrierFormat {
    fun isJpegCarrier(carrier: ByteArray): Boolean {
        if (carrier.size < 4) return false
        return carrier[0] == 0xFF.toByte() &&
            carrier[1] == 0xD8.toByte() &&
            carrier[2] == 0xFF.toByte()
    }

    fun encodeBitmap(bitmap: Bitmap, asJpeg: Boolean, jpegQuality: Int = 92): ByteArray {
        val os = ByteArrayOutputStream()
        if (asJpeg) {
            bitmap.compress(Bitmap.CompressFormat.JPEG, jpegQuality.coerceIn(1, 100), os)
        } else {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, os)
        }
        bitmap.recycle()
        return os.toByteArray()
    }
}
