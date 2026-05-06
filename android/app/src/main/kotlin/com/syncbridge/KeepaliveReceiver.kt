package com.syncbridge

import android.app.job.JobInfo
import android.app.job.JobScheduler
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build

class KeepaliveReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            "android.intent.action.LOCKED_BOOT_COMPLETED" -> {
                // Device just booted — start the service and schedule a persistent job
                startService(context)
                scheduleKeepaliveJob(context)
            }
            else -> {
                // Alarm ping — just restart the service if it was killed
                startService(context)
            }
        }
    }

    private fun startService(context: Context) {
        val serviceIntent = Intent(context, ClipboardMonitorService::class.java)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (e: Exception) {
            // Ignore — OS may restrict this in edge cases
        }
    }

    private fun scheduleKeepaliveJob(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP) return
        try {
            val jobScheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler ?: return
            val componentName = ComponentName(context, KeepaliveWorkerJob::class.java)
            val jobInfo = JobInfo.Builder(1001, componentName)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)         // Survive reboots
                .setMinimumLatency(0)       // Run ASAP
                .setOverrideDeadline(5000)  // Must run within 5 seconds
                .build()
            jobScheduler.schedule(jobInfo)
        } catch (e: Exception) {
            // Ignore
        }
    }
}
