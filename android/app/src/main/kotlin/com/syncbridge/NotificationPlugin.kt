package com.syncbridge

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentLinkedQueue

// ── NotificationListenerService ───────────────────────────────────────────

class SyncBridgeNotificationListener : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val notification = sbn.notification ?: return
        val extras = notification.extras ?: return
        val appName = runCatching {
            packageManager.getApplicationInfo(sbn.packageName, 0)
                .let { packageManager.getApplicationLabel(it).toString() }
        }.getOrDefault(sbn.packageName)

        val payload = mapOf(
            "type"            to "posted",
            "key"             to sbn.key,
            "appName"         to appName,
            "packageName"     to sbn.packageName,
            "title"           to (extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""),
            "content"         to (extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""),
            "actions"         to (notification.actions?.map { it.title?.toString() ?: "" } ?: emptyList<String>()),
            "postTime"        to sbn.postTime,
        )

        NotificationPlugin.pendingEvents.add(payload)
        NotificationPlugin.eventSink?.success(payload)
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        val payload = mapOf(
            "type" to "removed",
            "key"  to sbn.key,
        )
        NotificationPlugin.pendingEvents.add(payload)
        NotificationPlugin.eventSink?.success(payload)
    }
}

// ── Flutter Plugin ────────────────────────────────────────────────────────

class NotificationPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        internal val pendingEvents = ConcurrentLinkedQueue<Map<String, Any?>>()
        internal var eventSink: EventChannel.EventSink? = null
    }

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var context: Context? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        methodChannel = MethodChannel(binding.binaryMessenger, "syncbridge/notifications")
            .also { it.setMethodCallHandler(this) }
        eventChannel = EventChannel(binding.binaryMessenger, "syncbridge/notification_events")
            .also { it.setStreamHandler(this) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isListenerEnabled" -> result.success(isNotificationListenerEnabled())
            "requestListenerPermission" -> {
                context?.startActivity(
                    Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        // Drain any buffered events that arrived before the Dart side listened
        while (pendingEvents.isNotEmpty()) {
            events?.success(pendingEvents.poll())
        }
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        methodChannel = null
        eventChannel = null
        context = null
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val ctx = context ?: return false
        val cn = ComponentName(ctx, SyncBridgeNotificationListener::class.java)
        val flat = Settings.Secure.getString(ctx.contentResolver, "enabled_notification_listeners")
        return flat?.contains(cn.flattenToString()) == true
    }
}
