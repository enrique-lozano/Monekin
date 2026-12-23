package com.monekin.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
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

            appWidgetManager.updateAppWidget(
                id,
                BudgetCardViews.build(context, widgetData, theme, budgetId, isPlusCard = false),
            )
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
