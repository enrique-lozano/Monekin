package com.monekin.app

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

/**
 * Lets the user pick the account shown by an "Account balance" widget. The list
 * of accounts is published by the Flutter side in the `accounts_json` preference,
 * so the app does not need to be running to configure the widget.
 */
class AccountBalanceConfigActivity : Activity() {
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
        val accounts = JSONArray(prefs.getString("accounts_json", "[]"))
        val ids = List(accounts.length()) { accounts.getJSONObject(it).getString("id") }
        val names = List(accounts.length()) { accounts.getJSONObject(it).getString("name") }

        val builder = AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setOnCancelListener { finish() }

        if (ids.isEmpty()) {
            builder
                .setMessage(
                    prefs.getString("no_accounts_label", null)
                        ?: getString(R.string.widget_no_accounts),
                )
                .setPositiveButton(android.R.string.ok) { _, _ -> finish() }
        } else {
            builder
                .setTitle(
                    prefs.getString("choose_account_label", null)
                        ?: getString(R.string.widget_choose_account),
                )
                .setItems(names.toTypedArray()) { _, which -> saveAndFinish(ids[which]) }
        }

        builder.show()
    }

    private fun saveAndFinish(accountId: String) {
        val prefs = HomeWidgetPlugin.getData(this)
        prefs.edit().putString(AccountBalanceWidgetProvider.accountOfWidgetKey(appWidgetId), accountId).apply()

        AccountBalanceWidgetProvider().onUpdate(
            this,
            AppWidgetManager.getInstance(this),
            intArrayOf(appWidgetId),
            prefs,
        )

        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId))
        finish()
    }
}
