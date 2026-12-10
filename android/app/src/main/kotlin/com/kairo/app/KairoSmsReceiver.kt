package com.kairo.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.util.Log

/**
 * Local-first BroadcastReceiver for bank debit/credit SMS alerts.
 * Concatenates multipart SMS from the same sender and filters OTPs/promos before persistence.
 */
class KairoSmsReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "KairoSmsReceiver"
    }

    override fun onReceive(context: Context?, intent: Intent?) {
        if (context == null || intent == null) return
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        try {
            val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
            if (messages.isEmpty()) return

            // Group multipart SMS fragments by sender so split bank messages stay intact
            val groupedBodies = linkedMapOf<String, StringBuilder>()
            var latestTimestamp = System.currentTimeMillis()

            for (sms in messages) {
                val sender = sms.displayOriginatingAddress ?: sms.originatingAddress ?: "BANK_SMS"
                val part = sms.displayMessageBody ?: sms.messageBody ?: ""
                if (sms.timestampMillis > 0) {
                    latestTimestamp = sms.timestampMillis
                }
                groupedBodies.getOrPut(sender) { StringBuilder() }.append(part)
            }

            for ((sender, bodyBuilder) in groupedBodies) {
                val body = bodyBuilder.toString().trim()
                if (body.isEmpty()) continue
                KairoFinanceInbox.enqueueIfFinancial(
                    context = context,
                    source = "SMS",
                    packageName = "sms:$sender",
                    title = sender,
                    body = body,
                    postTime = latestTimestamp,
                    id = "sms_${latestTimestamp}_${sender.hashCode()}",
                    category = "sms"
                )
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error handling SMS broadcast: ${e.message}")
        }
    }
}
