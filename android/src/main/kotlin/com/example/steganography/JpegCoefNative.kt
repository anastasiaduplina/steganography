package com.example.steganography

internal object JpegCoefNative {
    init {
        System.loadLibrary("jpegstego")
    }

    external fun embedPayload(jpegIn: ByteArray, payload: ByteArray): ByteArray?

    external fun extractPayload(jpegIn: ByteArray, maxBytes: Int): ByteArray?

    external fun embedPayloadRobust2(jpegIn: ByteArray, payload: ByteArray): ByteArray?

    external fun extractPayloadRobust2(jpegIn: ByteArray): ByteArray?

    external fun embedPayloadDrm(jpegIn: ByteArray, payload: ByteArray): ByteArray?

    external fun extractPayloadDrm(jpegIn: ByteArray): ByteArray?
}
