package com.example.steganography

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.test.Test
import kotlin.test.assertEquals

internal class SteganographyPluginTest {
  private class RecordingResult : MethodChannel.Result {
    var capturedErrorCode: String? = null
    var successData: Any? = null

    override fun success(result: Any?) {
      successData = result
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
      capturedErrorCode = errorCode
    }

    override fun notImplemented() {}
  }

  @Test
  fun embedPng_missingPayload_returnsInvalidArgs() {
    val plugin = SteganographyPlugin()
    val png = byteArrayOf(
      0x89.toByte(), 0x50.toByte(), 0x4e.toByte(), 0x47.toByte(),
      0x0d.toByte(), 0x0a.toByte(), 0x1a.toByte(), 0x0a.toByte(),
    )
    val call = MethodCall("embedPng", mapOf("png" to png, "method" to 0))
    val r = RecordingResult()
    plugin.onMethodCall(call, r)
    assertEquals("INVALID_ARGS", r.capturedErrorCode)
  }

  @Test
  fun extractPng_missingPng_returnsInvalidArgs() {
    val plugin = SteganographyPlugin()
    val call = MethodCall("extractPng", mapOf("method" to 0))
    val r = RecordingResult()
    plugin.onMethodCall(call, r)
    assertEquals("INVALID_ARGS", r.capturedErrorCode)
  }
}
