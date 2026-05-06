package com.syncbridge

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class ClipboardPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var context: Context? = null
    private var clipboardManager: ClipboardManager? = null

    companion object {
        var eventSink: EventChannel.EventSink? = null
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        clipboardManager = context?.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        
        methodChannel = MethodChannel(binding.binaryMessenger, "syncbridge/clipboard")
        methodChannel?.setMethodCallHandler(this)
        
        eventChannel = EventChannel(binding.binaryMessenger, "syncbridge/clipboard_events")
        eventChannel?.setStreamHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getClipboard" -> {
                val clip = clipboardManager?.primaryClip
                if (clip != null && clip.itemCount > 0) {
                    val item = clip.getItemAt(0)
                    val text = item.text?.toString() ?: ""
                    val html = item.htmlText
                    val map = mapOf(
                        "content" to (html ?: text),
                        "format" to if (html != null) "text/html" else "text/plain"
                    )
                    result.success(map)
                } else {
                    result.success(null)
                }
            }
            "setClipboard" -> {
                val content = call.argument<String>("content")
                if (content != null) {
                    val clip = ClipData.newPlainText("syncbridge", content)
                    clipboardManager?.setPrimaryClip(clip)
                    result.success(true)
                } else {
                    result.error("INVALID_ARGUMENT", "Content cannot be null", null)
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        
        // Start foreground service to overcome background restrictions
        val ctx = context
        if (ctx != null) {
            val serviceIntent = Intent(ctx, ClipboardMonitorService::class.java)
            try {
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                    ctx.startForegroundService(serviceIntent)
                } else {
                    ctx.startService(serviceIntent)
                }
            } catch (e: Exception) {
                // Ignore — can happen if app is in background or missing permissions
            }
        }
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
        
        val ctx = context
        if (ctx != null) {
            val serviceIntent = Intent(ctx, ClipboardMonitorService::class.java)
            ctx.stopService(serviceIntent)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        methodChannel = null
        eventChannel = null
        context = null
        clipboardManager = null
    }
}
