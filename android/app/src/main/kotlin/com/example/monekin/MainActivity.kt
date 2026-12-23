package com.monekin.app

import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.monekin.app/widgets")
            .setMethodCallHandler { call, result ->
                if (call.method == "setPlusPreviews") {
                    setPlusPreviews(call.argument<Boolean>("isPlus") ?: false)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /**
     * The widget picker shows a "Plus" ribbon in the previews of the Plus widgets.
     * Android 15+ lets the app generate the previews, so the ribbon is hidden for
     * users that already have Plus. Older versions always show the ribbon
     */
    private fun setPlusPreviews(isPlus: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) return

        // The number of calls to set the previews is limited by the system, so
        // they are only generated again when Plus or the installed version change
        // (a preview refers to resource ids, which change between versions)
        val prefs = HomeWidgetPlugin.getData(this)
        val state = "$isPlus-${packageManager.getPackageInfo(packageName, 0).lastUpdateTime}"
        if (prefs.getString("preview_state", null) == state) return

        val preview = RemoteViews(packageName, R.layout.widget_account_balance)
        preview.setViewVisibility(R.id.widget_plus_ribbon, if (isPlus) View.GONE else View.VISIBLE)

        val applied = getSystemService(android.appwidget.AppWidgetManager::class.java).setWidgetPreview(
            ComponentName(this, AccountBalanceWidgetProvider::class.java),
            AppWidgetProviderInfo.WIDGET_CATEGORY_HOME_SCREEN,
            preview,
        )

        if (applied) prefs.edit().putString("preview_state", state).apply()
    }
}
