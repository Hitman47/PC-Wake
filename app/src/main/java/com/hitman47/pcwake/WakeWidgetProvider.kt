package com.hitman47.pcwake

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class WakeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        appWidgetIds.forEach { appWidgetId ->
            WidgetRenderer.update(context, appWidgetManager, appWidgetId)
        }
    }
}

object WidgetRenderer {
    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val component = ComponentName(context, WakeWidgetProvider::class.java)
        manager.getAppWidgetIds(component).forEach { appWidgetId ->
            update(context, manager, appWidgetId)
        }
    }

    fun update(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_wake)
        val command = Intent(context, WakeWidgetCommandReceiver::class.java).apply {
            action = WakeWidgetCommandReceiver.ACTION_SEND_WAKE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            appWidgetId,
            command,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
        views.setTextViewText(R.id.widget_caption, WakePreferences.widgetStatus(context))
        views.setContentDescription(
            R.id.widget_root,
            context.getString(R.string.widget_accessibility_description)
        )
        manager.updateAppWidget(appWidgetId, views)
    }
}
