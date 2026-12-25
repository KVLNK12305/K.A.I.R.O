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
import java.time.LocalDate

/** Days in a row with everything planned done. A missed day ends the run even if the app stays closed. */
class StreakFlameWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val data = HomeWidgetPlugin.getData(context)
        fun number(key: String) = (data.all[key] as? Number)?.toInt() ?: 0
        val today = LocalDate.now()
        val last = data.getString("streak_last_day", null) ?: ""
        val doneToday = last == today.toString()
        val days = if (doneToday || last == today.minusDays(1).toString()) number("streak_current") else 0
        val next = listOf(3, 7, 14, 21, 30, 50, 75).firstOrNull { it > days } ?: (days / 100 + 1) * 100
        for (id in ids) {
            try {
                val views = RemoteViews(context.packageName, R.layout.widget_streak_flame)
                views.setTextViewText(
                    R.id.tv_streak_day,
                    if (days == 0) context.getString(R.string.widget_streak_none)
                    else context.resources.getQuantityString(R.plurals.widget_streak_days, days, days)
                )
                views.setProgressBar(R.id.pb_streak, next, days, false)
                views.setTextViewText(
                    R.id.tv_streak_status,
                    when {
                        doneToday -> context.getString(R.string.widget_streak_done, number("streak_best"))
                        days > 0 -> context.getString(R.string.widget_streak_keep)
                        else -> context.getString(R.string.widget_streak_start)
                    }
                )
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("kairo://today"))
                )
                manager.updateAppWidget(id, views)
            } catch (e: Exception) {
                Log.e("StreakWidget", "Error updating widget $id", e)
            }
        }
    }
}
