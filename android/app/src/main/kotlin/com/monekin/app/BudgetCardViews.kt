package com.monekin.app

import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/**
 * The card of a single budget (name, spent / limit and progress bar), shared by
 * the "This month" widget and the "Budgets progress" widget when it has only one
 * budget. From Android 12 it has a compact layout for widgets of one cell of height.
 */
object BudgetCardViews {
    /**
     * @param budgetId the budget to show, or `null` if it has not been published yet or was deleted
     * @param isPlusCard shows the days left instead of the period, as the "Budgets progress" widget does
     */
    fun build(
        context: Context,
        prefs: SharedPreferences,
        theme: WidgetTheme?,
        budgetId: String?,
        isPlusCard: Boolean,
    ): RemoteViews {
        val full = bind(context, R.layout.widget_this_month, prefs, theme, budgetId, isPlusCard)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return full

        val compact = bind(context, R.layout.widget_this_month_compact, prefs, theme, budgetId, isPlusCard)

        // The widget uses the largest layout that fits its current size
        return RemoteViews(mapOf(SizeF(0f, 0f) to compact, SizeF(180f, 100f) to full))
    }

    private fun bind(
        context: Context,
        layout: Int,
        prefs: SharedPreferences,
        theme: WidgetTheme?,
        budgetId: String?,
        isPlusCard: Boolean,
    ): RemoteViews {
        val prefix = "budget_${budgetId}_"
        val name = budgetId?.let { prefs.getString(prefix + "name", null) }

        val views = RemoteViews(context.packageName, layout)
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
            views.setTextViewText(
                R.id.widget_title,
                prefs.getString("open_app_label", null) ?: context.getString(R.string.widget_open_app),
            )
            listOf(R.id.widget_spent, R.id.widget_limit, R.id.widget_period, R.id.widget_percent)
                .forEach { views.setTextViewText(it, "") }
            views.setViewVisibility(R.id.widget_progress, View.GONE)
            return views
        }

        val limit = prefs.getString(prefix + "limit", "")
        views.setTextViewText(R.id.widget_title, name)
        views.setTextViewText(R.id.widget_spent, prefs.getString(prefix + "spent", ""))
        views.setTextViewText(R.id.widget_limit, if (limit.isNullOrEmpty()) "" else "/ $limit")
        views.setTextViewText(
            R.id.widget_period,
            prefs.getString(prefix + if (isPlusCard) "days" else "period", ""),
        )

        // The progress is not drawn in private mode, since it would reveal the amounts
        val progress = prefs.getInt(prefix + "progress", -1)
        views.setTextViewText(R.id.widget_percent, if (progress < 0) "" else "$progress%")
        if (progress < 0) {
            views.setViewVisibility(R.id.widget_progress, View.GONE)
            return views
        }

        views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
        views.setProgressBar(R.id.widget_progress, 100, progress.coerceAtMost(100), false)

        return views
    }
}
