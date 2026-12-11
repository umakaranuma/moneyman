package com.fynux.finzo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Home-screen widget with this month's spending and the next payments. The app
 * writes the text; the widget only draws what was last saved.
 */
class FinzoWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, views(context)) }
    }

    companion object {
        private const val store = "finzo_widget"
        private val fields = mapOf(
            "title" to R.id.widget_title,
            "spent" to R.id.widget_spent,
            "income" to R.id.widget_income,
            "upcoming" to R.id.widget_upcoming,
        )

        fun save(context: Context, values: Map<String, String>) {
            context.getSharedPreferences(store, Context.MODE_PRIVATE).edit().apply {
                values.forEach { (key, value) -> putString(key, value) }
                apply()
            }
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(
                ComponentName(context, FinzoWidgetProvider::class.java)
            )
            ids.forEach { manager.updateAppWidget(it, views(context)) }
        }

        private fun views(context: Context): RemoteViews {
            val saved = context.getSharedPreferences(store, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.finzo_widget)
            fields.forEach { (key, id) ->
                saved.getString(key, null)?.let { views.setTextViewText(id, it) }
            }
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            views.setOnClickPendingIntent(R.id.widget_root, open)
            return views
        }
    }
}
