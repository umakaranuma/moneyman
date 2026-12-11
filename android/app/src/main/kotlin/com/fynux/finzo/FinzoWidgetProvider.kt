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
import android.util.TypedValue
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
        "payments" to FinzoPaymentsWidgetProvider::class.java,
        "cashflow" to FinzoCashflowWidgetProvider::class.java,
        "clock" to FinzoClockWidgetProvider::class.java,
        "balance" to FinzoBalanceWidgetProvider::class.java,
        "ring" to FinzoRingWidgetProvider::class.java,
        "next" to FinzoNextWidgetProvider::class.java,
        "today" to FinzoTodayWidgetProvider::class.java,
        "dashboard" to FinzoDashboardWidgetProvider::class.java,
    )

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(NAME, Context.MODE_PRIVATE)

    /**
     * The app's own light or dark choice, which the widgets follow rather than
     * the phone's. The app writes it with the rest; dark until it says
     * otherwise, as the app itself starts.
     */
    fun isDark(context: Context): Boolean = prefs(context).getString("dark", "1") != "0"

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
    /** The layout in the light palette, and in the dark one. */
    protected abstract val layoutLight: Int
    protected abstract val layoutDark: Int
    protected abstract val description: String

    /** Height in dp to plan for until the launcher says how tall it really is. */
    abstract val defaultHeight: Int

    /** Fills the layout; [height] is the room there is, in dp. */
    protected abstract fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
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
        val dark = FinzoWidgetStore.isDark(context)
        val views = RemoteViews(context.packageName, if (dark) layoutDark else layoutLight)
        bind(context, views, FinzoWidgetStore.prefs(context), height, dark)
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

    protected fun textSize(views: RemoteViews, id: Int, sp: Float) =
        views.setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, sp)

    /** The attention count: a pill that is shown only when something waits. */
    protected fun badge(views: RemoteViews, data: SharedPreferences) {
        val waiting = text(data, "attention", "0")
        show(views, R.id.w_badge, waiting != "0")
        views.setTextViewText(R.id.w_attention, waiting)
    }

    /** The counts: dimmed when there is nothing waiting. */
    protected fun counts(views: RemoteViews, data: SharedPreferences, dark: Boolean) {
        val strong = if (dark) 0xFFF8FAFC.toInt() else 0xFF0F172A.toInt()
        val muted = if (dark) 0xFF94A3B8.toInt() else 0xFF64748B.toInt()
        mapOf(
            "payments" to R.id.w_count_payments,
            "tasks" to R.id.w_count_tasks,
            "reminders" to R.id.w_count_reminders,
        ).forEach { (key, id) ->
            val value = text(data, key, "—")
            views.setTextViewText(id, value)
            views.setTextColor(id, if (value == "0") muted else strong)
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
    override val layoutLight = R.layout.finzo_w_overview_l
    override val layoutDark = R.layout.finzo_w_overview_d
    override val description = "Finzo overview. Opens the app."
    override val defaultHeight = 220

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        put(views, data, "spentLabel", R.id.w_label, "Spent this month")
        put(views, data, "spent", R.id.w_spent, "Open Finzo")
        val roomy = height >= 140
        // The income line gives way to the bar, which says more.
        show(views, R.id.w_income, !roomy)
        put(views, data, "incomeLine", R.id.w_income, "to load your data")
        progress(views, data, roomy)
        counts(views, data, dark)
        val rows = when {
            height >= 216 -> 2
            height >= 190 -> 1
            else -> 0
        }
        coming(views, data, rows, 2)
    }
}

/** Coming up, 4 x 2: the next payments, one more for every 27 dp of height. */
class FinzoPaymentsWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_payments_l
    override val layoutDark = R.layout.finzo_w_payments_d
    override val description = "Finzo upcoming payments. Opens the app."
    override val defaultHeight = 220

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        val due = text(data, "payments", "0")
        views.setTextViewText(
            R.id.w_sub,
            if (due == "0") "Nothing due this week" else "$due due this week",
        )
        coming(views, data, ((height - 74) / 27).coerceIn(1, 5), 5)
    }
}

/** Money flow, 4 x 2: balance, then income and spending as bars. Counts from 170 dp. */
class FinzoCashflowWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_cashflow_l
    override val layoutDark = R.layout.finzo_w_cashflow_d
    override val description = "Finzo money flow. Opens the app."
    override val defaultHeight = 220

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        put(views, data, "balanceLabel", R.id.w_label, "Balance this month")
        put(views, data, "balance", R.id.w_balance, "Open Finzo")
        put(views, data, "income", R.id.w_income_amt, "—")
        put(views, data, "spent", R.id.w_spent_amt, "—")
        views.setProgressBar(R.id.w_bar_income, 100, number(data, "barIncome"), false)
        views.setProgressBar(R.id.w_bar_spent, 100, number(data, "barSpent"), false)
        val roomy = height >= 170
        show(views, R.id.w_counts, roomy)
        if (roomy) counts(views, data, dark)
    }

    private fun number(data: SharedPreferences, key: String) =
        (data.getString(key, null)?.toIntOrNull() ?: 0).coerceIn(0, 100)
}

/** Clock, 4 x 2: a large clock. The spending line from 150 dp, the counts from 210. */
class FinzoClockWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_clock_l
    override val layoutDark = R.layout.finzo_w_clock_d
    override val description = "Finzo clock. Opens the app."
    override val defaultHeight = 220

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        textSize(views, R.id.w_clock, if (height < 150) 42f else if (height < 210) 48f else 54f)
        badge(views, data)
        val tile = height >= 150
        show(views, R.id.w_tile, tile)
        if (tile) {
            put(views, data, "spentLabel", R.id.w_label, "Spent this month")
            put(views, data, "spent", R.id.w_spent, "Open Finzo")
            put(views, data, "pctLabel", R.id.w_pct, "")
        }
        val roomy = height >= 210
        show(views, R.id.w_counts, roomy)
        if (roomy) counts(views, data, dark)
    }
}

/** Balance, 2 x 2. A progress bar from about 150 dp. */
class FinzoBalanceWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_balance_l
    override val layoutDark = R.layout.finzo_w_balance_d
    override val description = "Finzo balance. Opens the app."
    override val defaultHeight = 200

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        put(views, data, "balanceLabel", R.id.w_label, "Balance this month")
        put(views, data, "balance", R.id.w_balance, "Open Finzo")
        put(views, data, "spentLine", R.id.w_spent, "to load your data")
        progress(views, data, height >= 150)
        badge(views, data)
    }
}

/** Spending ring, 2 x 2: how much of the income has gone, as a ring. */
class FinzoRingWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_ring_l
    override val layoutDark = R.layout.finzo_w_ring_d
    override val description = "Finzo spending ring. Opens the app."
    override val defaultHeight = 200

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        val pct = (data.getString("pct", null)?.toIntOrNull() ?: 0).coerceIn(0, 100)
        views.setProgressBar(R.id.w_ring, 100, pct, false)
        put(views, data, "pctText", R.id.w_pct_num, "—")
        put(views, data, "spent", R.id.w_spent, "Open Finzo")
        show(views, R.id.w_label, height >= 135)
        put(views, data, "spentLabel", R.id.w_label, "Spent this month")
        show(views, R.id.w_head, height >= 165)
        badge(views, data)
    }
}

/** Next payment, 2 x 2: the one that is due first. */
class FinzoNextWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_next_l
    override val layoutDark = R.layout.finzo_w_next_d
    override val description = "Finzo next payment. Opens the app."
    override val defaultHeight = 200

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        val name = data.getString("up1_name", null).orEmpty()
        val has = name.isNotEmpty()
        show(views, R.id.w_next_block, has)
        show(views, R.id.w_empty, !has)
        put(views, data, "upEmpty", R.id.w_empty, "Open Finzo to load your payments")
        if (!has) return
        put(views, data, "up1_date", R.id.w_next_date, "")
        views.setTextViewText(R.id.w_next_name, name)
        put(views, data, "up1_amount", R.id.w_next_amount, "")
        val more = (2..5).count { !data.getString("up${it}_name", null).isNullOrEmpty() }
        show(views, R.id.w_next_more, more > 0)
        views.setTextViewText(R.id.w_next_more, "+$more more")
    }
}

/** Today, 2 x 2: what is waiting, as three counts. */
class FinzoTodayWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_today_l
    override val layoutDark = R.layout.finzo_w_today_d
    override val description = "Finzo payments, tasks and reminders. Opens the app."
    override val defaultHeight = 200

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        show(views, R.id.w_head, height >= 128)
        badge(views, data)
        counts(views, data, dark)
        // With room to spare, the total says it at a glance.
        val roomy = height >= 190
        show(views, R.id.w_big_block, roomy)
        if (roomy) {
            val waiting = text(data, "attention", "0")
            views.setTextViewText(R.id.w_big, waiting)
            views.setTextViewText(
                R.id.w_big_cap,
                if (waiting == "0") "Nothing waiting" else "waiting for you",
            )
        }
    }
}

/** Dashboard, 4 x 3. One more payment for every 27 dp past the basics. */
class FinzoDashboardWidgetProvider : FinzoBaseWidgetProvider() {
    override val layoutLight = R.layout.finzo_w_dashboard_l
    override val layoutDark = R.layout.finzo_w_dashboard_d
    override val description = "Finzo dashboard. Opens the app."
    override val defaultHeight = 330

    override fun bind(
        context: Context,
        views: RemoteViews,
        data: SharedPreferences,
        height: Int,
        dark: Boolean,
    ) {
        put(views, data, "balanceLabel", R.id.w_label, "Balance this month")
        put(views, data, "balance", R.id.w_balance, "Open Finzo")
        put(views, data, "incomeLine", R.id.w_income, "")
        put(views, data, "spentLine", R.id.w_spent, "")
        progress(views, data, true)
        counts(views, data, dark)
        coming(views, data, ((height - 247) / 27).coerceIn(0, 5), 5)
    }
}
