package com.syncbridge

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.pm.ServiceInfo
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class KeepaliveService : Service() {

    companion object {
        private const val TAG = "KeepaliveService"
        private const val CHANNEL_ID = "syncbridge_keepalive"
        private const val NOTIFICATION_ID = 2
        private const val METHOD_CHANNEL = "syncbridge/keepalive_config"

        // Default intervals (ms) — overridden by Flutter-side KeepaliveConfig
        private const val DEFAULT_INTERVAL_MS = 60_000L
        private const val HEARTBEAT_TIMEOUT_MS = 10_000L

        var isRunning = false
            private set
    }

    private val handler = Handler(Looper.getMainLooper())
    private var heartbeatIntervalMs = DEFAULT_INTERVAL_MS
    private var heartbeatAckReceived = true

    private lateinit var connectivityManager: ConnectivityManager
    private var networkCallback: ConnectivityManager.NetworkCallback? = null

    // ─────────────────────────────────────────────────────────────────────────
    // Lifecycle
    // ─────────────────────────────────────────────────────────────────────────

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannel()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, buildNotification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(NOTIFICATION_ID, buildNotification())
        }
        connectivityManager =
            getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        registerNetworkCallback()
        Log.d(TAG, "KeepaliveService started")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Read heartbeat interval from intent extras (set by Flutter side)
        heartbeatIntervalMs =
            intent?.getLongExtra("heartbeatIntervalMs", DEFAULT_INTERVAL_MS)
                ?: DEFAULT_INTERVAL_MS
        scheduleHeartbeat()
        return START_STICKY
    }

    override fun onDestroy() {
        super.onDestroy()
        isRunning = false
        handler.removeCallbacksAndMessages(null)
        unregisterNetworkCallback()
        Log.d(TAG, "KeepaliveService destroyed")
    }

    override fun onBind(intent: Intent?): IBinder? = null

    // ─────────────────────────────────────────────────────────────────────────
    // Heartbeat
    // ─────────────────────────────────────────────────────────────────────────

    private val heartbeatRunnable = object : Runnable {
        override fun run() {
            if (!heartbeatAckReceived) {
                // Previous heartbeat timed out — trigger reconnect
                Log.w(TAG, "Heartbeat ACK not received — triggering reconnect")
                triggerReconnect()
            }
            heartbeatAckReceived = false
            sendHeartbeatBroadcast()

            // Schedule ACK timeout check
            handler.postDelayed({
                if (!heartbeatAckReceived) {
                    Log.w(TAG, "Heartbeat timeout after ${HEARTBEAT_TIMEOUT_MS}ms")
                    triggerReconnect()
                }
            }, HEARTBEAT_TIMEOUT_MS)

            // Schedule next heartbeat
            handler.postDelayed(this, heartbeatIntervalMs)
        }
    }

    private fun scheduleHeartbeat() {
        handler.removeCallbacks(heartbeatRunnable)
        handler.post(heartbeatRunnable)
    }

    /**
     * Sends a broadcast that the Flutter engine's BroadcastReceiver picks up
     * to dispatch a HeartbeatMessage over the active WebSocket.
     */
    private fun sendHeartbeatBroadcast() {
        MainActivity.sendEvent("heartbeat_ping")
        // Also keep the legacy broadcast for any other potential receivers
        val intent = Intent("com.syncbridge.ACTION_HEARTBEAT")
        sendBroadcast(intent)
        Log.d(TAG, "Heartbeat broadcast sent")
    }

    /**
     * Called by the Flutter side (via BroadcastReceiver) when a heartbeat ACK
     * is received from the peer.
     */
    fun onHeartbeatAckReceived() {
        heartbeatAckReceived = true
    }

    private fun triggerReconnect() {
        MainActivity.sendEvent("triggerReconnect")
        val intent = Intent("com.syncbridge.ACTION_RECONNECT")
        sendBroadcast(intent)
        Log.d(TAG, "Reconnect broadcast sent")
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Network Monitoring
    // ─────────────────────────────────────────────────────────────────────────

    private fun registerNetworkCallback() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return

        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .build()

        networkCallback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                MainActivity.sendEvent("triggerReconnect")
                Log.d(TAG, "Network available — triggering immediate reconnect")
                // Small delay to allow IP to be assigned
                handler.postDelayed({ triggerReconnect() }, 1500)
            }

            override fun onLost(network: Network) {
                Log.d(TAG, "Network lost — pausing heartbeat")
                // Heartbeat will naturally timeout and trigger reconnect when network returns
            }
        }

        connectivityManager.registerNetworkCallback(request, networkCallback!!)
    }

    private fun unregisterNetworkCallback() {
        networkCallback?.let {
            try {
                connectivityManager.unregisterNetworkCallback(it)
            } catch (e: Exception) { /* ignore */ }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Notification
    // ─────────────────────────────────────────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "SyncBridge Keepalive",
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                description = "Maintains device connection in the background"
                setShowBadge(false)
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("SyncBridge")
            .setContentText("Maintaining secure connection…")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setOngoing(true)
            .build()
    }
}
