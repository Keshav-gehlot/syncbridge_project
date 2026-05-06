package com.syncbridge

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class RemoteCommandPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    private var channel: MethodChannel? = null
    private var context: Context? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "syncbridge/remote_command")
        channel?.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "lock" -> {
                lockDevice(result)
            }
            "volumeUp" -> {
                adjustVolume(AudioManager.ADJUST_RAISE, result)
            }
            "volumeDown" -> {
                adjustVolume(AudioManager.ADJUST_LOWER, result)
            }
            "mediaPlayPause" -> {
                sendMediaKey(KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, result)
            }
            "mediaNext" -> {
                sendMediaKey(KeyEvent.KEYCODE_MEDIA_NEXT, result)
            }
            "mediaPrev" -> {
                sendMediaKey(KeyEvent.KEYCODE_MEDIA_PREVIOUS, result)
            }
            "getVolume" -> {
                val am = context?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                val volume = am?.getStreamVolume(AudioManager.STREAM_MUSIC) ?: 0
                val maxVolume = am?.getStreamMaxVolume(AudioManager.STREAM_MUSIC) ?: 1
                result.success(mapOf("volume" to volume, "maxVolume" to maxVolume))
            }
            "getDeviceInfo" -> {
                result.success(mapOf(
                    "model"   to android.os.Build.MODEL,
                    "brand"   to android.os.Build.BRAND,
                    "sdk"     to android.os.Build.VERSION.SDK_INT,
                    "release" to android.os.Build.VERSION.RELEASE,
                ))
            }
            else -> result.notImplemented()
        }
    }

    private fun lockDevice(result: MethodChannel.Result) {
        try {
            val ctx = context ?: run { result.error("NO_CONTEXT", "No context", null); return }
            val dpm = ctx.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            val cn = ComponentName(ctx, android.app.admin.DeviceAdminReceiver::class.java)
            if (dpm?.isAdminActive(cn) == true) {
                mainHandler.post { dpm.lockNow() }
                result.success(true)
            } else {
                result.error("NOT_ADMIN", "Device admin not active — cannot lock.", null)
            }
        } catch (e: Exception) {
            result.error("LOCK_FAILED", e.message, null)
        }
    }

    private fun adjustVolume(direction: Int, result: MethodChannel.Result) {
        try {
            val am = context?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            am?.adjustStreamVolume(
                AudioManager.STREAM_MUSIC,
                direction,
                AudioManager.FLAG_SHOW_UI
            )
            result.success(true)
        } catch (e: Exception) {
            result.error("VOLUME_FAILED", e.message, null)
        }
    }

    private fun sendMediaKey(keyCode: Int, result: MethodChannel.Result) {
        try {
            val am = context?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            am?.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
            am?.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, keyCode))
            result.success(true)
        } catch (e: Exception) {
            result.error("MEDIA_KEY_FAILED", e.message, null)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        context = null
    }
}
