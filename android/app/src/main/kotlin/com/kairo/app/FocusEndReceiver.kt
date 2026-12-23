package com.kairo.app

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/** Turns DND on for a focus session and puts back whatever the user had before. */
object FocusDnd {
    private const val PREFS = "kairo_focus_dnd"
    private const val KEY_PREVIOUS = "previous_filter"

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun alarmIntent(context: Context) = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, FocusEndReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun enable(context: Context, endsAtMillis: Long?) {
        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val prefs = prefs(context)
        // Don't overwrite the saved setting if a session is already holding DND.
        if (!prefs.contains(KEY_PREVIOUS)) {
            prefs.edit().putInt(KEY_PREVIOUS, notifications.currentInterruptionFilter).commit()
        }
        notifications.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)

        if (endsAtMillis != null) {
            val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endsAtMillis, alarmIntent(context))
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endsAtMillis, alarmIntent(context))
            }
        }
    }

    /** No-op unless a focus session changed DND, so the user's own DND is left alone. */
    fun restore(context: Context) {
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(alarmIntent(context))
        val prefs = prefs(context)
        if (!prefs.contains(KEY_PREVIOUS)) return
        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (notifications.isNotificationPolicyAccessGranted) {
            var previous = prefs.getInt(KEY_PREVIOUS, NotificationManager.INTERRUPTION_FILTER_ALL)
            if (previous == NotificationManager.INTERRUPTION_FILTER_UNKNOWN) {
                previous = NotificationManager.INTERRUPTION_FILTER_ALL
            }
            notifications.setInterruptionFilter(previous)
        }
        prefs.edit().remove(KEY_PREVIOUS).commit()
    }
}

class FocusEndReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = FocusDnd.restore(context)
}
