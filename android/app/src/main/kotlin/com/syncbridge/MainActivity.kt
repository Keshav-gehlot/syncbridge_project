package com.syncbridge

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        // 1. Register Plugins
        try {
            flutterEngine.plugins.add(ClipboardPlugin())
            flutterEngine.plugins.add(NotificationPlugin())
            flutterEngine.plugins.add(RemoteCommandPlugin())
        } catch (e: Exception) {}

        // 2. Handle Keepalive Service Control
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "syncbridge/keepalive_control")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startKeepalive" -> {
                        val interval = call.argument<Long>("intervalMs") ?: 60000L
                        val intent = Intent(this, KeepaliveService::class.java).apply {
                            putExtra("heartbeatIntervalMs", interval)
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("START_FAILED", e.message, null)
                        }
                    }
                    "stopKeepalive" -> {
                        stopService(Intent(this, KeepaliveService::class.java))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // 3. Handle Events from Native to Dart
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "syncbridge/native_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    nativeEventSink = events
                }
                override fun onCancel(arguments: Any?) {
                    nativeEventSink = null
                }
            })
    }

    companion object {
        var nativeEventSink: EventChannel.EventSink? = null
        
        fun sendEvent(event: String, data: Any? = null) {
            val map = mapOf("event" to event, "data" to data)
            nativeEventSink?.success(map)
        }
    }
}
