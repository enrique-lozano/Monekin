package com.monekin.app

import android.content.Context
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.os.Build
import android.widget.RemoteViews

/**
 * Colors of the accent color that the user has chosen in the app. They are
 * published by the Flutter side (`WidgetThemeData`). Without them (`auto` accent)
 * the widgets keep the colors of the resources, which are the Material You
 * colors of the system on Android 12+.
 */
class WidgetTheme(
    val background: Int,
    val foreground: Int,
    val secondary: Int,
    val accent: Int,
    val onAccent: Int,
) {
    /** Paints the views of a widget. Views that are not in the layout are skipped by the system */
    fun apply(views: RemoteViews) {
        views.setInt(R.id.widget_bg, "setColorFilter", background)

        listOf(R.id.widget_title, R.id.widget_spent, R.id.widget_locked_title).forEach {
            views.setTextColor(it, foreground)
        }
        views.setTextColor(R.id.widget_percent, accent)
        views.setTextColor(R.id.widget_empty, foreground)
        budgetRows.forEach { row ->
            views.setTextColor(row.name, foreground)
            views.setTextColor(row.amounts, foreground)
            views.setTextColor(row.days, secondary)
            views.setTextColor(row.percent, secondary)
        }
        listOf(R.id.widget_limit, R.id.widget_period).forEach {
            views.setTextColor(it, secondary)
        }

        views.setInt(R.id.widget_circle, "setColorFilter", accent)
        views.setInt(R.id.widget_plus, "setColorFilter", onAccent)
        views.setInt(R.id.widget_lock, "setColorFilter", foreground)

        // Tinting the progress bar is only possible from Android 12
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorStateList(
                R.id.widget_progress,
                "setProgressTintList",
                ColorStateList.valueOf(accent),
            )
            views.setColorStateList(
                R.id.widget_progress,
                "setProgressBackgroundTintList",
                ColorStateList.valueOf(secondary),
            )
            budgetRows.forEach { row ->
                views.setColorStateList(
                    row.progress,
                    "setProgressTintList",
                    ColorStateList.valueOf(accent),
                )
                views.setColorStateList(
                    row.progress,
                    "setProgressBackgroundTintList",
                    ColorStateList.valueOf(secondary),
                )
            }
        }
    }

    /** Views of a budget row of the "Budgets progress" widget */
    class BudgetRow(
        val root: Int,
        val name: Int,
        val amounts: Int,
        val progress: Int,
        val days: Int,
        val percent: Int,
    )

    companion object {
        val budgetRows = listOf(
            BudgetRow(
                R.id.widget_budget_1,
                R.id.widget_budget_1_name,
                R.id.widget_budget_1_amounts,
                R.id.widget_budget_1_progress,
                R.id.widget_budget_1_days,
                R.id.widget_budget_1_percent,
            ),
            BudgetRow(
                R.id.widget_budget_2,
                R.id.widget_budget_2_name,
                R.id.widget_budget_2_amounts,
                R.id.widget_budget_2_progress,
                R.id.widget_budget_2_days,
                R.id.widget_budget_2_percent,
            ),
            BudgetRow(
                R.id.widget_budget_3,
                R.id.widget_budget_3_name,
                R.id.widget_budget_3_amounts,
                R.id.widget_budget_3_progress,
                R.id.widget_budget_3_days,
                R.id.widget_budget_3_percent,
            ),
        )

        fun from(context: Context, prefs: SharedPreferences): WidgetTheme? {
            val isNight =
                context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
                    Configuration.UI_MODE_NIGHT_YES
            val p = if (isNight) "theme_dark_" else "theme_light_"

            if (!prefs.contains(p + "bg")) return null

            return WidgetTheme(
                background = prefs.getInt(p + "bg", 0),
                foreground = prefs.getInt(p + "fg", 0),
                secondary = prefs.getInt(p + "secondary", 0),
                accent = prefs.getInt(p + "accent", 0),
                onAccent = prefs.getInt(p + "on_accent", 0),
            )
        }
    }
}
