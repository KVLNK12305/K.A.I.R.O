package com.kairo.app

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

class KairoNotificationListenerService : NotificationListenerService() {

    companion object {
        private const val TAG = "KairoNotifListener"
        private const val REBIND_COOLDOWN_MS = 10_000L

        @Volatile
        private var lastAutoRebindAt: Long = 0L

        fun getDiagnostics(): Map<String, Any> = KairoFinanceInbox.getDiagnostics()

        fun hasNotificationListenerPermission(context: Context): Boolean {
            return try {
                val cn = ComponentName(context, KairoNotificationListenerService::class.java)
                val flat = Settings.Secure.getString(
                    context.contentResolver,
                    "enabled_notification_listeners"
                )
                flat != null && flat.contains(cn.flattenToString())
            } catch (_: Exception) {
                false
            }
        }

        fun tryRebind(context: Context): Boolean {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                try {
                    val cn = ComponentName(context, KairoNotificationListenerService::class.java)
                    requestRebind(cn)
                    Log.i(TAG, "Requested rebind for KairoNotificationListenerService")
                    return true
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to request rebind: ${e.message}")
                }
            }
            return false
        }

        fun popPending(context: Context): List<Map<String, Any>> = KairoFinanceInbox.popPending(context)
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        KairoFinanceInbox.isConnected = true
        KairoFinanceInbox.lastConnectedTime = System.currentTimeMillis()
        Log.i(TAG, ">>> KairoNotificationListenerService CONNECTED <<<")
        KairoFinanceInbox.recordDiagnostic(
            eventType = "LISTENER_CONNECTED",
            packageName = packageName ?: "com.kairo.app",
            category = "system",
            hasTitle = false,
            hasText = false,
            isFinancial = false,
            matchedKeyword = "none"
        )
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        KairoFinanceInbox.isConnected = false
        Log.w(TAG, ">>> KairoNotificationListenerService DISCONNECTED <<<")
        KairoFinanceInbox.recordDiagnostic(
            eventType = "LISTENER_DISCONNECTED",
            packageName = packageName ?: "com.kairo.app",
            category = "system",
            hasTitle = false,
            hasText = false,
            isFinancial = false,
            matchedKeyword = "none"
        )

        val now = System.currentTimeMillis()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
            hasNotificationListenerPermission(applicationContext) &&
            now - lastAutoRebindAt >= REBIND_COOLDOWN_MS
        ) {
            lastAutoRebindAt = now
            try {
                requestRebind(ComponentName(this, KairoNotificationListenerService::class.java))
                Log.i(TAG, "Auto-requested listener rebind after disconnect")
            } catch (e: Exception) {
                Log.e(TAG, "Auto-rebind failed: ${e.message}")
            }
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return

        try {
            val pkg = sbn.packageName ?: ""
            // Never capture K.A.I.R.O.'s own review notifications
            if (pkg == applicationContext.packageName) return
            if (!KairoFinanceInbox.isPaymentApp(pkg)) return

            val notification = sbn.notification ?: return
            val extras = notification.extras ?: return
            val postTime = sbn.postTime
            val category = notification.category ?: ""

            val title = extractTitle(extras)
            val body = extractBody(extras)

            KairoFinanceInbox.enqueueIfFinancial(
                context = applicationContext,
                source = "NOTIFICATION",
                packageName = pkg,
                title = title,
                body = body,
                postTime = postTime,
                id = sbn.id.toString(),
                tag = sbn.tag ?: "",
                category = category
            )
        } catch (e: Exception) {
            Log.e(TAG, "Error in onNotificationPosted: ${e.message}")
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {}

    private fun extractTitle(extras: android.os.Bundle): String {
        val titleBig = extras.getCharSequence(Notification.EXTRA_TITLE_BIG)?.toString()
        if (!titleBig.isNullOrBlank()) return titleBig

        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
        if (!title.isNullOrBlank()) return title

        return ""
    }

    private fun extractBody(extras: android.os.Bundle): String {
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
        if (!bigText.isNullOrBlank()) return bigText

        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
        if (!text.isNullOrBlank()) return text

        val textLines = extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
        if (textLines != null && textLines.isNotEmpty()) {
            val sb = java.lang.StringBuilder()
            for (line in textLines) {
                if (line != null && line.isNotBlank()) {
                    if (sb.isNotEmpty()) sb.append(" ")
                    sb.append(line.toString().trim())
                }
            }
            if (sb.isNotBlank()) return sb.toString()
        }

        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()
        val infoText = extras.getCharSequence(Notification.EXTRA_INFO_TEXT)?.toString()
        val summaryText = extras.getCharSequence(Notification.EXTRA_SUMMARY_TEXT)?.toString()

        val fallback = listOfNotNull(subText, infoText, summaryText).filter { it.isNotBlank() }.joinToString(" ")
        if (fallback.isNotBlank()) return fallback

        return ""
    }
}
