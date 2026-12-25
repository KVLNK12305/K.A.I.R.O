package com.kairo.app.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.util.Log
import android.widget.RemoteViews
import com.kairo.app.MainActivity
import com.kairo.app.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.TemporalAdjusters

/** How full the rest of the week is. Old numbers are dropped once their week is over. */
class CookedWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val data = HomeWidgetPlugin.getData(context)
        fun text(key: String) = data.getString(key, null) ?: ""
        val monday = LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).toString()
        val current = text("cooked_week") == monday
        val nextAt = text("cooked_next_at").toLongOrNull() ?: 0L
        for (id in ids) {
            try {
                val views = RemoteViews(context.packageName, R.layout.widget_cooked)
                views.setTextViewText(
                    R.id.tv_cooked_level,
                    if (current) text("cooked_level") else context.getString(R.string.widget_cooked_label)
                )
                val share = if (current) text("cooked_share").toIntOrNull() ?: 0 else 0
                views.setProgressBar(R.id.pb_cooked, 100, share.coerceIn(0, 100), false)
                views.setTextViewText(
                    R.id.tv_cooked_free,
                    if (current) context.getString(R.string.widget_cooked_free, "$share", text("cooked_free"), text("cooked_as_of"))
                    else context.getString(R.string.widget_cooked_open)
                )
                views.setTextViewText(
                    R.id.tv_cooked_next,
                    when {
                        current && text("cooked_calendar") == "failed" -> context.getString(R.string.widget_cooked_no_calendar)
                        current && nextAt > System.currentTimeMillis() -> context.getString(R.string.widget_cooked_next, text("cooked_next"))
                        else -> ""
                    }
                )
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("kairo://time"))
                )
                manager.updateAppWidget(id, views)
            } catch (e: Exception) {
                Log.e("CookedWidget", "Error updating widget $id", e)
            }
        }
    }
}
