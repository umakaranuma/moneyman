package com.fynux.finzo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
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
            val provider = type.getDeclaredConstructor().newInstance()
            manager.getAppWidgetIds(ComponentName(context, type)).forEach { id ->
                manager.updateAppWidget(id, provider.build(context, provider.heightOf(manager, id)))
            }
        }
    }

    /** How many of each design are on a home screen. */
    fun placed(context: Context): Map<String, Int> {
        val manager = AppWidgetManager.getInstance(context) ?: return emptyMap()
        return providers.mapValues { (_, type) ->
            manager.getAppWidgetIds(ComponentName(context, type)).size
        }
    }

    /**
     * Asks the launcher to add a widget. The sheet that opens belongs to the
     * phone; the picture in it is the widget as it will look, with this
     * person's own figures. False when the phone has no such sheet.
     */
    fun requestPin(context: Context, design: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val type = providers[design] ?: return false
        val manager = AppWidgetManager.getInstance(context) ?: return false
        if (!manager.isRequestPinAppWidgetSupported) return false
        val provider = type.getDeclaredConstructor().newInstance()
        val extras = Bundle()
        extras.putParcelable(
            AppWidgetManager.EXTRA_APPWIDGET_PREVIEW,
            provider.build(context, provider.defaultHeight),
        )
        return manager.requestPinAppWidget(ComponentName(context, type), extras, null)
    }
}

abstract class FinzoBaseWidgetProvider : AppWidgetProvider() {
    protected abstract val layout: Int
    protected abstract val description: String

    /** Height in dp to plan for until the launcher says how tall it really is. */
    abstract val defaultHeight: Int

    /** Fills the layout; [height] is the room there is, in dp. */
    protected abstract fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
    )

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, build(context, heightOf(manager, it))) }
    }

    /** A stretched or shrunk widget has room for more, or less. */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        newOptions: Bundle,
    ) {
        manager.updateAppWidget(id, build(context, heightOf(newOptions)))
    }

    fun heightOf(manager: AppWidgetManager, id: Int): Int =
        heightOf(manager.getAppWidgetOptions(id))

    private fun heightOf(options: Bundle?): Int {
        val reported = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT) ?: 0
        // Zero means the size is not known yet.
        return if (reported > 0) reported else defaultHeight
    }

    fun build(context: Context, height: Int = defaultHeight): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        bind(context, views, FinzoWidgetStore.prefs(context), height)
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

    protected fun show(views: RemoteViews, id: Int, visible: Boolean) =
        views.setViewVisibility(id, if (visible) View.VISIBLE else View.GONE)

    /** The counts: dimmed when there is nothing waiting. */
    protected fun counts(views: RemoteViews, data: SharedPreferences) {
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

    /** How much of the income has been spent, as a bar and a line of words. */
    protected fun progress(views: RemoteViews, data: SharedPreferences, visible: Boolean) {
        show(views, R.id.w_progress_block, visible)
        if (!visible) return
        val pct = data.getString("pct", null)?.toIntOrNull() ?: 0
        views.setProgressBar(R.id.w_bar, 100, pct.coerceIn(0, 100), false)
        put(views, data, "pctLabel", R.id.w_pct, "")
    }

    /** The next payments: [rows] of them, as many as there is room for. */
    protected fun coming(
        views: RemoteViews,
        data: SharedPreferences,
        rows: Int,
        maxRows: Int,
    ) {
        show(views, R.id.w_coming, rows > 0)
        if (rows <= 0) return
        val ids = listOf(
            Triple(R.id.w_up1_date, R.id.w_up1_name, R.id.w_up1_amount),
            Triple(R.id.w_up2_date, R.id.w_up2_name, R.id.w_up2_amount),
            Triple(R.id.w_up3_date, R.id.w_up3_name, R.id.w_up3_amount),
            Triple(R.id.w_up4_date, R.id.w_up4_name, R.id.w_up4_amount),
            Triple(R.id.w_up5_date, R.id.w_up5_name, R.id.w_up5_amount),
        )
        val rowIds = listOf(R.id.w_row1, R.id.w_row2, R.id.w_row3, R.id.w_row4, R.id.w_row5)
        var shown = 0
        for (index in 0 until maxRows) {
            val n = index + 1
            val name = data.getString("up${n}_name", null).orEmpty()
            val visible = index < rows && name.isNotEmpty()
            show(views, rowIds[index], visible)
            if (visible) {
                shown++
                val (date, label, amount) = ids[index]
                views.setTextViewText(date, text(data, "up${n}_date", ""))
                views.setTextViewText(label, name)
                views.setTextViewText(amount, text(data, "up${n}_amount", ""))
            }
        }
        show(views, R.id.w_empty, shown == 0)
        put(views, data, "upEmpty", R.id.w_empty, "Open Finzo to load your payments")
    }
}

/** Overview, 4 x 2. A progress bar from about 140 dp, payments from about 190. */
class FinzoWidgetProvider : FinzoBaseWidgetProvider() {
    override val layout = R.layout.finzo_widget
    override val description = "Finzo overview. Opens the app."
    override val defaultHeight = 190

    override fun bind(context: Context, views: RemoteViews, data: SharedPreferences, height: Int) {
        put(views, data, "spentLabel", R.id.w_label, "Spent this month")
        put(views, data, "spent", R.id.w_spent, "Open Finzo")
        val roomy = height >= 140
        // The income line gives way to the bar, which says more.
        show(views, R.id.w_income, !roomy)
        put(views, data, "incomeLine", R.id.w_income, "to load your data")
        progress(views, data, roomy)
        counts(views, data)
        val rows = when {
            height >= 216 -> 2
            height >= 190 -> 1
            else -> 0
        }
        coming(views, data, rows, 2)
    }
}

/** Balance, 2 x 2. A progress bar from about 150 dp. */
class FinzoBalanceWidgetProvider : FinzoBaseWidgetProvider() {
    override val layout = R.layout.finzo_widget_balance
    override val description = "Finzo balance. Opens the app."
    override val defaultHeight = 170

    override fun bind(context: Context, views: RemoteViews, data: SharedPreferences, height: Int) {
        put(views, data, "balanceLabel", R.id.w_label, "Balance this month")
        put(views, data, "balance", R.id.w_balance, "Open Finzo")
        put(views, data, "spentLine", R.id.w_spent, "to load your data")
        progress(views, data, height >= 150)
        val waiting = text(data, "attention", "0")
        show(views, R.id.w_badge, waiting != "0")
        views.setTextViewText(R.id.w_attention, waiting)
    }
}

/** Dashboard, 4 x 3. One more payment for every 27 dp past the basics. */
class FinzoDashboardWidgetProvider : FinzoBaseWidgetProvider() {
    override val layout = R.layout.finzo_widget_dashboard
    override val description = "Finzo dashboard. Opens the app."
    override val defaultHeight = 300

    override fun bind(context: Context, views: RemoteViews, data: SharedPreferences, height: Int) {
        put(views, data, "balanceLabel", R.id.w_label, "Balance this month")
        put(views, data, "balance", R.id.w_balance, "Open Finzo")
        put(views, data, "incomeLine", R.id.w_income, "")
        put(views, data, "spentLine", R.id.w_spent, "")
        progress(views, data, true)
        counts(views, data)
        coming(views, data, ((height - 247) / 27).coerceIn(0, 5), 5)
    }
}
