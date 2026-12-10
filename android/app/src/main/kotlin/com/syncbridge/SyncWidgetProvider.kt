package com.syncbridge

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home-screen widget: link status to the paired computer and two shortcuts.
 * Dart writes `sb_status`, `sb_detail` and `sb_connected` through home_widget
 * whenever the connection changes (see lib/app/home_widget_sync.dart).
 */
class SyncWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val connected = widgetData.getBoolean("sb_connected", false)
        appWidgetIds.forEach { id ->
            val v = RemoteViews(context.packageName, R.layout.widget_sync)
            v.setTextViewText(R.id.widget_status, widgetData.getString("sb_status", context.getString(R.string.widget_not_linked)))
            v.setTextViewText(R.id.widget_detail, widgetData.getString("sb_detail", context.getString(R.string.widget_open_to_pair)))
            v.setImageViewResource(R.id.widget_dot, if (connected) R.drawable.widget_dot_on else R.drawable.widget_dot_off)
            v.setOnClickPendingIntent(R.id.widget_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            v.setOnClickPendingIntent(
                R.id.widget_clipboard,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("syncbridge://open/clipboard")),
            )
            v.setOnClickPendingIntent(
                R.id.widget_send,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("syncbridge://open/file-transfer/send")),
            )
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
