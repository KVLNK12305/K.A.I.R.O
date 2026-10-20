package com.kairo.app.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import android.widget.RemoteViews
import com.kairo.app.MainActivity
import com.kairo.app.R
import es.antonborri.home_widget.HomeWidgetPlugin

class StreakFlameWidgetProvider : AppWidgetProvider() {

    private fun SharedPreferences.getIntSafe(key: String, defaultValue: Int): Int {
        return try {
            getInt(key, defaultValue)
        } catch (e: ClassCastException) {
            try {
                getLong(key, defaultValue.toLong()).toInt()
            } catch (e2: Exception) {
                defaultValue
            }
        } catch (e: Exception) {
            defaultValue
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val widgetData = HomeWidgetPlugin.getData(context)

        for (appWidgetId in appWidgetIds) {
            try {
                val views = RemoteViews(context.packageName, R.layout.widget_streak_flame)

                val current = widgetData.getIntSafe("streak_current", 0)
                val best = widgetData.getIntSafe("streak_best", 0)

                views.setTextViewText(R.id.tv_streak_day, "$current")
                views.setTextViewText(
                    R.id.tv_streak_status,
                    if (current == 0) "FINISH BOTH PEAKS TO START  •  BEST $best"
                    else "DAY RUN  •  BEST $best"
                )
                views.setTextColor(
                    R.id.tv_streak_day,
                    Color.parseColor(if (current == 0) "#888888" else "#FF6B35")
                )

                // Tap to open app
                val intent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

                appWidgetManager.updateAppWidget(appWidgetId, views)
            } catch (e: Exception) {
                Log.e("StreakFlameWidget", "Error updating widget $appWidgetId", e)
            }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
    }
}
