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
 * Home screen widget with the balance of an account (a Monekin Plus feature).
 * The account of each widget is chosen in [AccountBalanceConfigActivity]. The
 * values are already formatted by the Flutter side (`HomeWidgetService`), which
 * publishes them in the shared preferences of the home_widget plugin.
 */
class AccountBalanceWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val theme = WidgetTheme.from(context, widgetData)

        val isLocked = WidgetPlus.isLocked(widgetData)

        appWidgetIds.forEach { id ->
            val accountId = widgetData.getString(accountOfWidgetKey(id), null)
            val prefix = "account_${accountId}_"
            val name = accountId?.let { widgetData.getString(prefix + "name", null) }

            val views = RemoteViews(context.packageName, R.layout.widget_account_balance)
            views.setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse(if (isLocked) "monekin://plus" else "monekin://account/${accountId ?: ""}"),
                ),
            )
            theme?.apply(views)

            WidgetPlus.apply(context, views, widgetData, isLocked)

            if (!isLocked && name == null) {
                // The account has not been published yet or it has been deleted
                views.setTextViewText(
                    R.id.widget_title,
                    widgetData.getString("open_app_label", null)
                        ?: context.getString(R.string.widget_open_app),
                )
                listOf(R.id.widget_spent, R.id.widget_period).forEach {
                    views.setTextViewText(it, "")
                }
                views.setViewVisibility(R.id.widget_account_dot, View.GONE)
            } else if (!isLocked) {
                views.setTextViewText(R.id.widget_title, name)
                views.setTextViewText(R.id.widget_spent, widgetData.getString(prefix + "balance", ""))
                views.setTextViewText(R.id.widget_period, widgetData.getString(prefix + "currency", ""))

                // Accounts without a color use the accent color of the widget
                val colorKey = prefix + "color"
                if (widgetData.contains(colorKey)) {
                    views.setInt(R.id.widget_account_dot, "setColorFilter", widgetData.getInt(colorKey, 0))
                }
                views.setViewVisibility(R.id.widget_account_dot, View.VISIBLE)
            }

            appWidgetManager.updateAppWidget(id, views)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)

        val editor = HomeWidgetPlugin.getData(context).edit()
        appWidgetIds.forEach { editor.remove(accountOfWidgetKey(it)) }
        editor.apply()
    }

    companion object {
        fun accountOfWidgetKey(appWidgetId: Int) = "widget_${appWidgetId}_account"
    }
}
