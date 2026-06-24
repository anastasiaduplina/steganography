package com.example.steganography

import android.os.Handler
import android.os.Looper

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class SteganographyPlugin : FlutterPlugin, MethodCallHandler {
    private lateinit var channel: MethodChannel
    private val executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "steganography")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "embedPng" -> {
                val png = call.argument<ByteArray>("png")
                val payload = call.argument<ByteArray>("payload")
                val method = call.argument<Int>("method") ?: 0
                if (png == null || payload == null) {
                    result.error("INVALID_ARGS", "png and payload required", null)
                    return
                }
                executor.execute {
                    try {
                        val out = when (method) {
                            0 -> LsbSteganography.embedPng(png, payload)
                            1 -> DctSteganography.embedPng(png, payload)
                            2 -> TelegramRobust2Steganography.embedPng(png, payload)
                            3 -> DctResidualModulationSteganography.embedPng(png, payload)
                            else -> {
                                mainHandler.post {
                                    result.error("BAD_METHOD", "method must be 0–3", null)
                                }
                                return@execute
                            }
                        }
                        mainHandler.post { result.success(out) }
                    } catch (e: IllegalArgumentException) {
                        val code = e.message ?: "ERROR"
                        mainHandler.post { result.error(code, e.message, null) }
                    }
                }
            }
            "extractPng" -> {
                val png = call.argument<ByteArray>("png")
                val method = call.argument<Int>("method") ?: 0
                if (png == null) {
                    result.error("INVALID_ARGS", "png required", null)
                    return
                }
                executor.execute {
                    try {
                        val out: ByteArray? = when (method) {
                            0 -> LsbSteganography.extractPng(png)
                            1 -> DctSteganography.extractPng(png)
                            2 -> TelegramRobust2Steganography.extractPng(png)
                            3 -> DctResidualModulationSteganography.extractPng(png)
                            else -> {
                                mainHandler.post {
                                    result.error("BAD_METHOD", "method must be 0–3", null)
                                }
                                return@execute
                            }
                        }
                        mainHandler.post { result.success(out) }
                    } catch (e: Exception) {
                        val code = e.message ?: "ERROR"
                        mainHandler.post { result.error(code, e.message, null) }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }
}
