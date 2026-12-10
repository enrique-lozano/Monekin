package com.monekin.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home screen widget with the spending of a budget. The budget of each widget
 * is chosen in [ThisMonthConfigActivity]. The values are already formatted by
 * the Flutter side (`HomeWidgetService`), which publishes them in the shared
 * preferences of the home_widget plugin.
 */
class ThisMonthWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val theme = WidgetTheme.from(context, widgetData)

        appWidgetIds.forEach { id ->
            val budgetId = widgetData.getString(budgetOfWidgetKey(id), null)
            val prefix = "budget_${budgetId}_"
            val name = budgetId?.let { widgetData.getString(prefix + "name", null) }

            val views = RemoteViews(context.packageName, R.layout.widget_this_month)
            views.setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("monekin://budget/${budgetId ?: ""}"),
                ),
            )
            theme?.apply(views)

            if (name == null) {
                // The budget has not been published yet or it has been deleted
                views.setTextViewText(
                    R.id.widget_title,
                    widgetData.getString("open_app_label", null)
                        ?: context.getString(R.string.widget_open_app),
                )
                listOf(R.id.widget_spent, R.id.widget_limit, R.id.widget_period, R.id.widget_percent)
                    .forEach { views.setTextViewText(it, "") }
                views.setViewVisibility(R.id.widget_progress, View.GONE)
            } else {
                views.setTextViewText(R.id.widget_title, name)
                views.setTextViewText(R.id.widget_spent, widgetData.getString(prefix + "spent", ""))
                views.setTextViewText(R.id.widget_limit, widgetData.getString(prefix + "limit", ""))
                views.setTextViewText(R.id.widget_period, widgetData.getString(prefix + "period", ""))

                // The progress is not drawn in private mode, since it would reveal the amounts
                val progress = widgetData.getInt(prefix + "progress", -1)
                views.setTextViewText(R.id.widget_percent, if (progress < 0) "" else "$progress%")
                if (progress < 0) {
                    views.setViewVisibility(R.id.widget_progress, View.GONE)
                } else {
                    views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
                    views.setProgressBar(R.id.widget_progress, 100, progress.coerceAtMost(100), false)
                }
            }

            appWidgetManager.updateAppWidget(id, views)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)

        val editor = HomeWidgetPlugin.getData(context).edit()
        appWidgetIds.forEach { editor.remove(budgetOfWidgetKey(it)) }
        editor.apply()
    }

    companion object {
        fun budgetOfWidgetKey(appWidgetId: Int) = "widget_${appWidgetId}_budget"
    }
}
