package com.monekin.app

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

/**
 * Lets the user pick the budgets (up to [BudgetsWidgetProvider.MAX_BUDGETS]) shown
 * by a "Budgets progress" widget. The list of budgets is published by the Flutter
 * side in the `budgets_json` preference, so the app does not need to be running
 * to configure the widget.
 */
class BudgetsWidgetConfigActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        appWidgetId = intent?.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val prefs = HomeWidgetPlugin.getData(this)
        val budgets = JSONArray(prefs.getString("budgets_json", "[]"))
        val ids = List(budgets.length()) { budgets.getJSONObject(it).getString("id") }
        val names = List(budgets.length()) { budgets.getJSONObject(it).getString("name") }

        val builder = AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setOnCancelListener { finish() }

        if (ids.isEmpty()) {
            builder
                .setMessage(
                    prefs.getString("no_budgets_label", null)
                        ?: getString(R.string.widget_no_budgets),
                )
                .setPositiveButton(android.R.string.ok) { _, _ -> finish() }
            builder.show()
            return
        }

        // When reconfiguring, the budgets already chosen are checked
        val selected = BudgetsWidgetProvider.budgetsOfWidget(prefs, appWidgetId).toMutableList()
        val checked = BooleanArray(ids.size) { ids[it] in selected }

        val dialog = builder
            .setTitle(prefs.getString("choose_budgets_label", null) ?: getString(R.string.widget_choose_budgets))
            .setMultiChoiceItems(names.toTypedArray(), checked) { dialog, which, isChecked ->
                if (isChecked) {
                    selected.add(ids[which])
                } else {
                    selected.remove(ids[which])
                }

                val alert = dialog as AlertDialog
                if (selected.size > BudgetsWidgetProvider.MAX_BUDGETS) {
                    selected.remove(ids[which])
                    alert.listView.setItemChecked(which, false)
                }

                alert.getButton(AlertDialog.BUTTON_POSITIVE).isEnabled = selected.isNotEmpty()
            }
            .setPositiveButton(android.R.string.ok) { _, _ -> saveAndFinish(selected) }
            .create()

        dialog.setOnShowListener {
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).isEnabled = selected.isNotEmpty()
        }
        dialog.show()
    }

    private fun saveAndFinish(budgetIds: List<String>) {
        val prefs = HomeWidgetPlugin.getData(this)
        prefs.edit()
            .putString(BudgetsWidgetProvider.budgetsOfWidgetKey(appWidgetId), budgetIds.joinToString(","))
            .apply()

        BudgetsWidgetProvider().onUpdate(
            this,
            AppWidgetManager.getInstance(this),
            intArrayOf(appWidgetId),
            prefs,
        )

        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId))
        finish()
    }
}
