package com.fynux.finzo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.view.View
import android.widget.RemoteViews

/**
 * The text the widgets show. The app writes it, because a widget cannot run
 * Dart; the clock and date draw themselves.
 */
object FinzoWidgetStore {
    private const val NAME = "finzo_widget"

    /** Design id used by the app, and the provider that draws it. */
    val providers: Map<String, Class<out FinzoBaseWidgetProvider>> = mapOf(
        "overview" to FinzoWidgetProvider::class.java,
        "balance" to FinzoBalanceWidgetProvider::class.java,
        "dashboard" to FinzoDashboardWidgetProvider::class.java,
    )

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(NAME, Context.MODE_PRIVATE)

    fun save(context: Context, values: Map<String, String>) {
        prefs(context).edit().apply {
            clear()
            values.forEach { (key, value) -> putString(key, value) }
            apply()
        }
        refreshAll(context)
    }

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        providers.values.forEach { type ->
            val ids = manager.getAppWidgetIds(ComponentName(context, type))
            if (ids.isEmpty()) return@forEach
            val views = type.getDeclaredConstructor().newInstance().build(context)
            ids.forEach { manager.updateAppWidget(it, views) }
        }
    }

    /** How many of each design are on a home screen. */
    fun placed(context: Context): Map<String, Int> {
        val manager = AppWidgetManager.getInstance(context) ?: return emptyMap()
        return providers.mapValues { (_, type) ->
            manager.getAppWidgetIds(ComponentName(context, type)).size
        }
    }
}

abstract class FinzoBaseWidgetProvider : AppWidgetProvider() {
    protected abstract val layout: Int
    protected abstract val description: String

    protected abstract fun bind(context: Context, views: RemoteViews, data: SharedPreferences)

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = build(context)
        ids.forEach { manager.updateAppWidget(it, views) }
    }

    fun build(context: Context): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        bind(context, views, FinzoWidgetStore.prefs(context))
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        views.setOnClickPendingIntent(R.id.widget_root, open)
        views.setContentDescription(R.id.widget_root, description)
        return views
    }

    protected fun text(data: SharedPreferences, key: String, fallback: String = "—") =
        data.getString(key, null)?.takeIf { it.isNotEmpty() } ?: fallback

    protected fun put(
        views: RemoteViews,
        data: SharedPreferences,
        key: String,
        id: Int,
        fallback: String = "—",
    ) = views.setTextViewText(id, text(data, key, fallback))

    /** The counts: dimmed when there is nothing waiting. */
    protected fun counts(context: Context, views: RemoteViews, data: SharedPreferences) {
        mapOf(
            "payments" to R.id.w_count_payments,
            "tasks" to R.id.w_count_tasks,
            "reminders" to R.id.w_count_reminders,
        ).forEach { (key, id) ->
            val value = text(data, key, "—")
            views.setTextViewText(id, value)
            // Both shades are given, so the colour follows the phone's dark mode
            // while the widget is on screen. Older phones keep the layout's colour.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val none = value == "0"
                views.setColorInt(
                    id,
                    "setTextColor",
                    if (none) 0xFF64748B.toInt() else 0xFF0F172A.toInt(),
                    if (none) 0xFF94A3B8.toInt() else 0xFFF8FAFC.toInt(),
                )
            }
        }
    }
}

/** Overview, 4 x 2. */
class FinzoWidgetProvider : FinzoBaseWidgetProvider() {
    override val layout = R.layout.finzo_widget
    override val description = "Finzo overview. Opens the app."

    override fun bind(context: Context, views: RemoteViews, data: SharedPreferences) {
        put(views, data, "spentLabel", R.id.w_label, "Spent this month")
        put(views, data, "spent", R.id.w_spent, "Open Finzo")
        put(views, data, "incomeLine", R.id.w_income, "to load your data")
        counts(context, views, data)
    }
}

/** Balance, 2 x 2. */
class FinzoBalanceWidgetProvider : FinzoBaseWidgetProvider() {
    override val layout = R.layout.finzo_widget_balance
    override val description = "Finzo balance. Opens the app."

    override fun bind(context: Context, views: RemoteViews, data: SharedPreferences) {
        put(views, data, "balanceLabel", R.id.w_label, "Balance this month")
        put(views, data, "balance", R.id.w_balance, "Open Finzo")
        put(views, data, "spentLine", R.id.w_spent, "to load your data")
        val waiting = text(data, "attention", "0")
        views.setViewVisibility(R.id.w_badge, if (waiting == "0") View.GONE else View.VISIBLE)
        views.setTextViewText(R.id.w_attention, waiting)
    }
}

/** Dashboard, 4 x 3. */
class FinzoDashboardWidgetProvider : FinzoBaseWidgetProvider() {
    override val layout = R.layout.finzo_widget_dashboard
    override val description = "Finzo dashboard. Opens the app."

    private val rows = listOf(
        Triple(R.id.w_up1_date, R.id.w_up1_name, R.id.w_up1_amount),
        Triple(R.id.w_up2_date, R.id.w_up2_name, R.id.w_up2_amount),
        Triple(R.id.w_up3_date, R.id.w_up3_name, R.id.w_up3_amount),
    )
    private val rowIds = listOf(R.id.w_row1, R.id.w_row2, R.id.w_row3)

    override fun bind(context: Context, views: RemoteViews, data: SharedPreferences) {
        put(views, data, "balanceLabel", R.id.w_label, "Balance this month")
        put(views, data, "balance", R.id.w_balance, "Open Finzo")
        put(views, data, "incomeLine", R.id.w_income, "")
        put(views, data, "spentLine", R.id.w_spent, "")
        counts(context, views, data)

        var shown = 0
        rows.forEachIndexed { index, (date, name, amount) ->
            val n = index + 1
            val label = data.getString("up${n}_name", null).orEmpty()
            val visible = label.isNotEmpty()
            views.setViewVisibility(rowIds[index], if (visible) View.VISIBLE else View.GONE)
            if (visible) {
                shown++
                views.setTextViewText(date, text(data, "up${n}_date", ""))
                views.setTextViewText(name, label)
                views.setTextViewText(amount, text(data, "up${n}_amount", ""))
            }
        }
        views.setViewVisibility(R.id.w_empty, if (shown == 0) View.VISIBLE else View.GONE)
        views.setTextViewText(
            R.id.w_empty,
            text(
                data,
                "upEmpty",
                "Open Finzo to load your payments",
            ),
        )
    }
}
