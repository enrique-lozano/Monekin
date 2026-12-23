package com.monekin.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.util.SizeF
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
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
            // Budgets that were deleted are skipped
            val budgetIds = budgetsOfWidget(widgetData, id).filter {
                widgetData.contains("budget_${it}_name")
            }

            // With one budget the widget looks like the "This month" widget
            if (!isLocked && budgetIds.size == 1) {
                appWidgetManager.updateAppWidget(
                    id,
                    BudgetCardViews.build(context, widgetData, theme, budgetIds.first(), isPlusCard = true),
                )
                return@forEach
            }

            // The widget uses the largest layout that fits its current size
            val compact = buildRows(context, R.layout.widget_budgets, true, widgetData, theme, budgetIds, isLocked)
            val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val roomy = buildRows(context, R.layout.widget_budgets_roomy, false, widgetData, theme, budgetIds, isLocked)
                RemoteViews(mapOf(SizeF(0f, 0f) to compact, SizeF(180f, 175f) to roomy))
            } else {
                compact
            }

            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /**
     * @param inlineDays whether the days left go after the name (compact layout) or have
     *   their own line (roomy layout)
     */
    private fun buildRows(
        context: Context,
        layout: Int,
        inlineDays: Boolean,
        prefs: SharedPreferences,
        theme: WidgetTheme?,
        budgetIds: List<String>,
        isLocked: Boolean,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(R.id.widget_root, launchIntent(context, if (isLocked) "plus" else "budgets"))
        theme?.apply(views)

        WidgetPlus.apply(context, views, prefs, isLocked)

        if (!isLocked) {
            val secondary = theme?.secondary ?: context.getColor(R.color.widget_secondary)

            WidgetTheme.budgetRows.forEachIndexed { index, row ->
                val budgetId = budgetIds.getOrNull(index)
                views.setViewVisibility(row.root, if (budgetId == null) View.GONE else View.VISIBLE)
                if (budgetId != null) bindRow(context, views, row, prefs, budgetId, inlineDays, secondary)
            }

            views.setViewVisibility(R.id.widget_empty, if (budgetIds.isEmpty()) View.VISIBLE else View.GONE)
            views.setTextViewText(
                R.id.widget_empty,
                prefs.getString("open_app_label", null) ?: context.getString(R.string.widget_open_app),
            )
        }

        return views
    }

    private fun bindRow(
        context: Context,
        views: RemoteViews,
        row: WidgetTheme.BudgetRow,
        prefs: SharedPreferences,
        budgetId: String,
        inlineDays: Boolean,
        secondary: Int,
    ) {
        val prefix = "budget_${budgetId}_"

        // The days left go after the name, so they are the first thing cut when there is no room
        val name = prefs.getString(prefix + "name", "") ?: ""
        val days = prefs.getString(prefix + "days", "") ?: ""
        val title = SpannableStringBuilder(name)
        if (inlineDays && days.isNotEmpty()) {
            val start = title.length
            title.append("  ").append(days)
            title.setSpan(ForegroundColorSpan(secondary), start, title.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            title.setSpan(StyleSpan(Typeface.NORMAL), start, title.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            title.setSpan(RelativeSizeSpan(0.85f), start, title.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        views.setTextViewText(row.name, title)
        views.setTextViewText(row.amounts, "${prefs.getString(prefix + "spent", "")} / ${prefs.getString(prefix + "limit", "")}")
        views.setTextViewText(row.days, days)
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
