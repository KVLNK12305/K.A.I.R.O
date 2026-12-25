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

/** Balance, and a button that opens straight into adding a transaction. */
class MoneyWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val balance = HomeWidgetPlugin.getData(context).getString("money_balance", null) ?: "Open to set up"
        for (id in ids) {
            try {
                val views = RemoteViews(context.packageName, R.layout.widget_money)
                views.setTextViewText(R.id.tv_money_balance, balance)
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("kairo://money"))
                )
                views.setOnClickPendingIntent(
                    R.id.btn_money_add,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("kairo://money/add"))
                )
                manager.updateAppWidget(id, views)
            } catch (e: Exception) {
                Log.e("MoneyWidget", "Error updating widget $id", e)
            }
        }
    }
}
