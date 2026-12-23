package com.monekin.app

import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews

/**
 * Plus state shared by the Plus widgets. The Flutter side publishes whether Plus
 * is active (`plus_active`), so the widgets can lock themselves without the app.
 */
object WidgetPlus {
    /** Whether the widgets must show the locked state. Unknown (not published yet) is not locked */
    fun isLocked(prefs: SharedPreferences): Boolean =
        prefs.contains("plus_active") && !prefs.getBoolean("plus_active", false)

    /**
     * Shows the locked state in place of the content (or the content in place of
     * the locked state). The ribbon is only for the preview of the widget picker
     */
    fun apply(context: Context, views: RemoteViews, prefs: SharedPreferences, isLocked: Boolean) {
        views.setViewVisibility(R.id.widget_plus_ribbon, View.GONE)
        views.setViewVisibility(R.id.widget_content, if (isLocked) View.GONE else View.VISIBLE)
        views.setViewVisibility(R.id.widget_locked, if (isLocked) View.VISIBLE else View.GONE)

        if (!isLocked) return

        views.setTextViewText(
            R.id.widget_locked_title,
            prefs.getString("requires_plus_label", null) ?: context.getString(R.string.widget_requires_plus),
        )
        views.setTextViewText(
            R.id.widget_locked_cta,
            prefs.getString("unlock_label", null) ?: context.getString(R.string.widget_unlock),
        )
    }
}
