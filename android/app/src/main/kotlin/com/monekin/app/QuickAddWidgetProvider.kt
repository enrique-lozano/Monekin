package com.monekin.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Home screen button that opens the app straight into the new transaction form. */
class QuickAddWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val label = widgetData.getString("quick_add_label", null)
            ?: context.getString(R.string.widget_quick_add_label)

        val pendingIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("monekin://quick-add"),
        )

        val theme = WidgetTheme.from(context, widgetData)

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.widget_quick_add).apply {
                setContentDescription(R.id.widget_root, label)
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                theme?.apply(this)
            }

            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
