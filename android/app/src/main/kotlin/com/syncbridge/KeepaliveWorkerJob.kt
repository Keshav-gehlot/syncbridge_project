package com.syncbridge

import android.app.job.JobParameters
import android.app.job.JobService
import android.content.Intent
import android.os.Build

class KeepaliveWorkerJob : JobService() {
    override fun onStartJob(params: JobParameters?): Boolean {
        // Restart the foreground service if killed
        val serviceIntent = Intent(this, ClipboardMonitorService::class.java)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(serviceIntent)
            } else {
                startService(serviceIntent)
            }
        } catch (e: Exception) {
            // Ignore
        }
        jobFinished(params, false)
        return false
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        return true // Reschedule if interrupted
    }
}
