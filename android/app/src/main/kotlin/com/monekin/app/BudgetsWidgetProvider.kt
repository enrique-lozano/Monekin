package com.monekin.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home screen widget with the progress of up to [MAX_BUDGETS] budgets (a Monekin
 * Plus feature). The budgets of each widget are chosen in
 * [BudgetsWidgetConfigActivity]. The values are already formatted by the Flutter
 * side (`HomeWidgetService`), which publishes them in the shared preferences of
 * the home_widget plugin.
 */
class BudgetsWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val theme = WidgetTheme.from(context, widgetData)
        val isLocked = WidgetPlus.isLocked(widgetData)

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.widget_budgets)
            views.setOnClickPendingIntent(R.id.widget_root, launchIntent(context, if (isLocked) "plus" else "budgets"))
            theme?.apply(views)

            WidgetPlus.apply(context, views, widgetData, isLocked)

            if (!isLocked) {
                // Budgets that were deleted are skipped
                val budgetIds = budgetsOfWidget(widgetData, id).filter {
                    widgetData.contains("budget_${it}_name")
                }

                WidgetTheme.budgetRows.forEachIndexed { index, row ->
                    val budgetId = budgetIds.getOrNull(index)
                    views.setViewVisibility(row.root, if (budgetId == null) View.GONE else View.VISIBLE)
                    if (budgetId != null) bindRow(context, views, row, widgetData, budgetId)
                }

                views.setViewVisibility(R.id.widget_empty, if (budgetIds.isEmpty()) View.VISIBLE else View.GONE)
                views.setTextViewText(
                    R.id.widget_empty,
                    widgetData.getString("open_app_label", null) ?: context.getString(R.string.widget_open_app),
                )
            }

            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private fun bindRow(
        context: Context,
        views: RemoteViews,
        row: WidgetTheme.BudgetRow,
        prefs: SharedPreferences,
        budgetId: String,
    ) {
        val prefix = "budget_${budgetId}_"

        views.setTextViewText(row.name, prefs.getString(prefix + "name", ""))
        views.setTextViewText(row.amounts, "${prefs.getString(prefix + "spent", "")} / ${prefs.getString(prefix + "limit", "")}")
        views.setTextViewText(row.days, prefs.getString(prefix + "days", ""))
        views.setOnClickPendingIntent(row.root, launchIntent(context, "budget/$budgetId"))

        // The progress is not drawn in private mode, since it would reveal the amounts
        val progress = prefs.getInt(prefix + "progress", -1)
        views.setTextViewText(row.percent, if (progress < 0) "" else "$progress%")
        if (progress < 0) {
            views.setViewVisibility(row.progress, View.GONE)
            return
        }

        views.setViewVisibility(row.progress, View.VISIBLE)
        views.setProgressBar(row.progress, 100, progress.coerceAtMost(100), false)

        // Same colors as the status of the budget in the app (tinting is only possible from Android 12)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && prefs.contains(prefix + "status_color")) {
            views.setColorStateList(
                row.progress,
                "setProgressTintList",
                ColorStateList.valueOf(prefs.getInt(prefix + "status_color", 0)),
            )
        }
    }

    private fun launchIntent(context: Context, path: String) = HomeWidgetLaunchIntent.getActivity(
        context,
        MainActivity::class.java,
        Uri.parse("monekin://$path"),
    )

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)

        val editor = HomeWidgetPlugin.getData(context).edit()
        appWidgetIds.forEach { editor.remove(budgetsOfWidgetKey(it)) }
        editor.apply()
    }

    companion object {
        const val MAX_BUDGETS = 3

        fun budgetsOfWidgetKey(appWidgetId: Int) = "widget_${appWidgetId}_budgets"

        /** Ids of the budgets chosen for a widget, in the order they are shown */
        fun budgetsOfWidget(prefs: SharedPreferences, appWidgetId: Int): List<String> =
            prefs.getString(budgetsOfWidgetKey(appWidgetId), null)
                ?.split(',')
                ?.filter { it.isNotEmpty() }
                ?: emptyList()
    }
}
