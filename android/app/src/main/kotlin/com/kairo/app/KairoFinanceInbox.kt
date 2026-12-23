package com.kairo.app

import android.content.Context
import android.provider.Telephony
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Collections

/**
 * Local-first finance capture queue shared by KairoNotificationListenerService and KairoSmsReceiver.
 * Raw SMS/notification bodies never leave the device and are never written to system logs.
 */
object KairoFinanceInbox {
    private const val TAG = "KairoFinanceInbox"
    private const val BACKLOG_FILE = "kairo_notification_backlog.json"
    private const val PREFS_NAME = "kairo_finance_prefs"
    private const val KEY_LAST_SMS_SYNC_AT = "last_sms_sync_at"
    private const val KEY_LAST_SMS_SYNC_DAYS = "last_sms_sync_days"
    private const val MAX_DIAGNOSTICS = 50
    private val fileLock = Any()

    @Volatile
    var isConnected: Boolean = false

    @Volatile
    var lastConnectedTime: Long = 0L

    @Volatile
    var totalNotificationsObserved: Int = 0

    @Volatile
    var totalFinancialCaptured: Int = 0

    @Volatile
    var totalSmsObserved: Int = 0

    @Volatile
    var totalSmsCaptured: Int = 0

    val memoryQueue: MutableList<Map<String, Any>> = Collections.synchronizedList(mutableListOf())
    val diagnosticLogs: MutableList<Map<String, Any>> = Collections.synchronizedList(mutableListOf())

    var onCaptureListener: (() -> Unit)? = null

    // The code itself, not the "never share your OTP" line banks add to ordinary alerts.
    // Keep in step with PaymentNotificationParser.
    private val otpRegex = Regex(
        """\b\d{4,8}\s+is\b.{0,40}\b(?:otp|password|code|pin)\b|\b(?:otp|password|verification\s+code|security\s+code|pin|cvv)\b.{0,30}?(?:\bis\b|:)\s*\d{3,8}\b|\b(?:otp|password|code)\s+(?:for|to)\b|\buse\s+(?:otp|code)\b""",
        setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)
    )

    private val otpWarningRegex = Regex(
        """\botp\b|one[\s-]time\s+password|verification\s+code|security\s+code|do\s+not\s+share|\bcvv\b""",
        RegexOption.IGNORE_CASE
    )

    private val movedRegex = Regex(
        """\b(?:debited|credited|withdrawn|spent|sent|received|deposited|transferred|[dc]r)\b|\b(?:debit|credit)\s*:""",
        RegexOption.IGNORE_CASE
    )

    // "Rs:50", "INR500", "500 INR". Working out what it means is the parser's job.
    private val moneyRegex = Regex("""\b(?:rs|inr)\b\.?\s*:?\s*\d|\b(?:rs|inr)\d|\d\s*(?:rs|inr)\b""", RegexOption.IGNORE_CASE)

    private val txnVerbRegex = Regex(
        """\b(debited|credited|paid|sent|spent|withdrawn|received|transferred|refund|invested|purchase)\b""",
        RegexOption.IGNORE_CASE
    )

    private val promoOrReminderRegex = Regex(
        """(?:pre-?approved|loan\s+approved|apply\s+now|win\s+up\s+to|cashback\s+up\s+to|exclusive\s+offer|limited\s+period|minimum\s+due|total\s+due|payment\s+due|statement\s+generated)""",
        RegexOption.IGNORE_CASE
    )

    private val failedRegex = Regex(
        """\b(failed|declined|unsuccessful|cancelled|timed out)\b""",
        RegexOption.IGNORE_CASE
    )

    // A refund for a failed or cancelled order is still money received.
    private val returnedRegex = Regex("""\b(?:refund(?:ed)?|reversed|reversal|credited\s+back)\b""", RegexOption.IGNORE_CASE)

    // "If failed, you will be refunded" is a footer, not a failure.
    private val ifFailedRegex = Regex("""\bif\s+(?:\w+\s+){0,3}(?:failed|declined|unsuccessful|cancelled|timed out)\b""", RegexOption.IGNORE_CASE)

    // Anyone can write "Rs 500 debited" in a chat or an email, so only payment and bank apps count.
    // Keep in step with AndroidNotificationAdapter.isPaymentApp.
    // Exact names: "okcupid" contains "upi". Other banks are covered by their SMS.
    private val paymentApps = setOf(
        "com.google.android.apps.nbu.paisa.user",
        "com.phonepe.app",
        "net.one97.paytm",
        "in.org.npci.upiapp",
        "com.dreamplug.androidapp",
        "com.naviapp",
        "com.mobikwik_new",
        "com.freecharge.android",
        "com.snapwork.hdfc",
        "com.csam.icici.bank.imobile",
        "com.sbi.lotusintouch",
        "com.sbi.upi",
        "com.axis.mobile",
        "com.msf.kbank.mobile",
        "com.bankofbaroda.mconnect",
    )

    fun isPaymentApp(packageName: String): Boolean = packageName in paymentApps

    fun isNoiseOrOtp(text: String): Boolean {
        if (text.isBlank()) return true
        if (otpRegex.containsMatchIn(text)) return true
        if (otpWarningRegex.containsMatchIn(text) && !movedRegex.containsMatchIn(text)) return true
        if (failedRegex.containsMatchIn(text.replace(ifFailedRegex, " ")) && !returnedRegex.containsMatchIn(text)) return true
        if (promoOrReminderRegex.containsMatchIn(text) && !txnVerbRegex.containsMatchIn(text)) return true
        return false
    }

    fun findFinancialKeyword(text: String, pkgOrSender: String): String {
        val lower = text.lowercase()
        val lowerPkg = pkgOrSender.lowercase()

        if (text.contains("₹")) return "₹"
        if (moneyRegex.containsMatchIn(text)) return "currency_marker"
        if (lower.contains("rs.") || lower.contains("rs ") || lower.contains("inr")) return "currency_marker"

        if (lower.contains("debited by") || lower.contains("debited")) return "debited"
        if (lower.contains("credited by") || lower.contains("credited")) return "credited"
        if (lower.contains("paid to") || lower.contains("paid ")) return "paid"
        if (lower.contains("sent to") || lower.contains("sent rs") || lower.contains("amt sent")) return "sent"
        if (lower.contains("trf to")) return "upi_trf"
        if (lower.contains("refund")) return "refund"
        if (lower.contains("transferred")) return "transferred"
        if (lower.contains("invested")) return "invested"
        if (lower.contains("withdrawn")) return "withdrawn"
        if (lower.contains("upi ref") || lower.contains("refno") || lower.contains("utr") || lower.contains("rrn")) return "upi_ref"

        val isPaymentApp = lowerPkg.contains("paisa") ||
            lowerPkg.contains("phonepe") ||
            lowerPkg.contains("paytm") ||
            lowerPkg.contains("dreamplug") ||
            lowerPkg.contains("upiapp") ||
            lowerPkg.contains("navi") ||
            lowerPkg.contains("mobikwik") ||
            lowerPkg.contains("hdfc") ||
            lowerPkg.contains("icici") ||
            lowerPkg.contains("sbi") ||
            lowerPkg.contains("axis") ||
            lowerPkg.contains("kotak") ||
            lowerPkg.contains("bank") ||
            lowerPkg.contains("sms:")

        if (isPaymentApp) {
            if (lower.contains("success") ||
                lower.contains("completed") ||
                lower.contains("received") ||
                lower.contains("spent") ||
                lower.contains("payment") ||
                lower.contains("withdrawn") ||
                lower.contains("money sent")
            ) {
                return "payment_app_success"
            }
        }

        return ""
    }

    fun enqueueIfFinancial(
        context: Context,
        source: String,
        packageName: String,
        title: String,
        body: String,
        postTime: Long,
        id: String,
        tag: String = "",
        category: String = ""
    ): Boolean {
        val combined = "$title $body".trim()
        if (source == "SMS") {
            totalSmsObserved++
        } else {
            totalNotificationsObserved++
        }

        if (isNoiseOrOtp(combined)) {
            recordDiagnostic(
                eventType = if (source == "SMS") "SMS_IGNORED_NOISE" else "NOTIFICATION_IGNORED_NOISE",
                packageName = packageName,
                category = category,
                hasTitle = title.isNotBlank(),
                hasText = body.isNotBlank(),
                isFinancial = false,
                matchedKeyword = "filtered_noise"
            )
            return false
        }

        val matchedKeyword = findFinancialKeyword(combined, packageName)
        val isFinancial = matchedKeyword.isNotBlank()

        recordDiagnostic(
            eventType = if (isFinancial) {
                if (source == "SMS") "PAYMENT_SMS_DETECTED" else "PAYMENT_NOTIFICATION_DETECTED"
            } else {
                if (source == "SMS") "SMS_RECEIVED" else "NOTIFICATION_RECEIVED"
            },
            packageName = packageName,
            category = category,
            hasTitle = title.isNotBlank(),
            hasText = body.isNotBlank(),
            isFinancial = isFinancial,
            matchedKeyword = matchedKeyword
        )

        if (!isFinancial) return false

        if (source == "SMS") {
            totalSmsCaptured++
        } else {
            totalFinancialCaptured++
        }

        Log.i(TAG, "Captured $source financial alert from [$packageName] (keyword=$matchedKeyword)")

        val item = mapOf<String, Any>(
            "source" to source,
            "packageName" to packageName,
            "title" to title,
            "body" to body,
            "postTime" to postTime,
            "id" to id,
            "tag" to tag,
            "category" to category
        )

        synchronized(memoryQueue) {
            memoryQueue.add(item)
        }
        appendToDisk(context.applicationContext, item)

        try {
            onCaptureListener?.invoke()
        } catch (e: Exception) {
            Log.e(TAG, "Error invoking capture callback: ${e.message}")
        }

        return true
    }

    fun popPending(context: Context): List<Map<String, Any>> {
        val results = mutableListOf<Map<String, Any>>()
        val seenKeys = HashSet<String>()

        fun addUnique(item: Map<String, Any>) {
            val key = "${item["source"]}|${item["id"]}|${item["postTime"]}"
            if (seenKeys.add(key)) {
                results.add(item)
            }
        }

        synchronized(memoryQueue) {
            for (item in memoryQueue) {
                addUnique(item)
            }
            memoryQueue.clear()
        }

        synchronized(fileLock) {
            try {
                val file = File(context.filesDir, BACKLOG_FILE)
                if (file.exists()) {
                    val content = file.readText()
                    if (content.isNotBlank()) {
                        val array = JSONArray(content)
                        for (i in 0 until array.length()) {
                            val obj = array.getJSONObject(i)
                            val map = mutableMapOf<String, Any>()
                            val keys = obj.keys()
                            while (keys.hasNext()) {
                                val k = keys.next()
                                map[k] = obj.get(k)
                            }
                            addUnique(map)
                        }
                    }
                    file.delete()
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error reading backlog: ${e.message}")
            }
        }

        return results
    }

    /**
     * Scans messages in the local SMS inbox (`content://sms/inbox`) across [daysBack] days
     * (default 180 = 6 months) completely on-device without logging bodies.
     * Batches disk persistence once after cursor traversal for fast multi-month scraping.
     */
    fun scanRecentSmsInbox(context: Context, daysBack: Int = 180): Map<String, Any> {
        val safeDays = daysBack.coerceIn(1, 730)
        var scanned = 0
        var matched = 0
        var oldestMs = 0L
        var newestMs = 0L
        var scanError: String? = null
        val batchItems = mutableListOf<Map<String, Any>>()

        val cutoffMillis = System.currentTimeMillis() - (safeDays.toLong() * 24L * 60L * 60L * 1000L)
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE
        )
        val selection = "${Telephony.Sms.DATE} >= ?"
        val selectionArgs = arrayOf(cutoffMillis.toString())
        val sortOrder = "${Telephony.Sms.DATE} DESC"

        try {
            context.contentResolver.query(
                Telephony.Sms.Inbox.CONTENT_URI,
                projection,
                selection,
                selectionArgs,
                sortOrder
            )?.use { cursor ->
                val idIdx = cursor.getColumnIndex(Telephony.Sms._ID)
                val addrIdx = cursor.getColumnIndex(Telephony.Sms.ADDRESS)
                val bodyIdx = cursor.getColumnIndex(Telephony.Sms.BODY)
                val dateIdx = cursor.getColumnIndex(Telephony.Sms.DATE)

                while (cursor.moveToNext() && scanned < 20000) {
                    scanned++
                    val smsId = if (idIdx >= 0) cursor.getString(idIdx) else scanned.toString()
                    val sender = (if (addrIdx >= 0) cursor.getString(addrIdx) else null) ?: "BANK_SMS"
                    val body = (if (bodyIdx >= 0) cursor.getString(bodyIdx) else null)?.trim() ?: ""
                    val dateMs = if (dateIdx >= 0) cursor.getLong(dateIdx) else System.currentTimeMillis()

                    if (body.isEmpty()) continue
                    if (newestMs == 0L || dateMs > newestMs) newestMs = dateMs
                    if (oldestMs == 0L || dateMs < oldestMs) oldestMs = dateMs

                    totalSmsObserved++
                    val combined = "$sender $body".trim()
                    if (isNoiseOrOtp(combined)) continue

                    val matchedKeyword = findFinancialKeyword(combined, "sms:$sender")
                    if (matchedKeyword.isBlank()) continue

                    matched++
                    totalSmsCaptured++
                    batchItems.add(
                        mapOf(
                            "source" to "SMS",
                            "packageName" to "sms:$sender",
                            "title" to sender,
                            "body" to body,
                            "postTime" to dateMs,
                            "id" to "sms_inbox_$smsId",
                            "tag" to "",
                            "category" to "sms_inbox"
                        )
                    )
                }
            }
        } catch (e: Exception) {
            scanError = e.message ?: e.javaClass.simpleName
            Log.e(TAG, "SMS inbox scan failed: $scanError")
        }

        if (batchItems.isNotEmpty()) {
            synchronized(memoryQueue) {
                memoryQueue.addAll(batchItems)
            }
            appendBatchToDisk(context.applicationContext, batchItems)
        }

        val syncedAt = System.currentTimeMillis()
        try {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putLong(KEY_LAST_SMS_SYNC_AT, syncedAt)
                .putInt(KEY_LAST_SMS_SYNC_DAYS, safeDays)
                .apply()
        } catch (_: Exception) {}

        recordDiagnostic(
            eventType = "SMS_HISTORY_SYNC",
            packageName = "sms:inbox_${safeDays}d",
            category = "sync",
            hasTitle = false,
            hasText = matched > 0,
            isFinancial = matched > 0,
            matchedKeyword = "scanned=$scanned,matched=$matched"
        )

        return mapOf(
            "scanned" to scanned,
            "matched" to matched,
            "daysBack" to safeDays,
            "oldestTimestamp" to oldestMs,
            "newestTimestamp" to newestMs,
            "syncedAt" to syncedAt,
            "error" to (scanError ?: "")
        )
    }

    private fun appendToDisk(context: Context, item: Map<String, Any>) {
        appendBatchToDisk(context, listOf(item))
    }

    private fun appendBatchToDisk(context: Context, items: List<Map<String, Any>>) {
        if (items.isEmpty()) return
        synchronized(fileLock) {
            try {
                val file = File(context.filesDir, BACKLOG_FILE)
                val array = if (file.exists() && file.length() > 0) {
                    try {
                        JSONArray(file.readText())
                    } catch (_: Exception) {
                        JSONArray()
                    }
                } else {
                    JSONArray()
                }
                for (item in items) {
                    array.put(JSONObject(item))
                }
                file.writeText(array.toString())
            } catch (e: Exception) {
                Log.e(TAG, "Error writing backlog batch: ${e.message}")
            }
        }
    }

    fun recordDiagnostic(
        eventType: String,
        packageName: String,
        category: String,
        hasTitle: Boolean,
        hasText: Boolean,
        isFinancial: Boolean,
        matchedKeyword: String
    ) {
        val diag = mapOf<String, Any>(
            "eventType" to eventType,
            "packageName" to packageName,
            "category" to category,
            "hasTitle" to hasTitle,
            "hasText" to hasText,
            "isFinancial" to isFinancial,
            "matchedKeyword" to matchedKeyword,
            "timestamp" to System.currentTimeMillis()
        )
        synchronized(diagnosticLogs) {
            if (diagnosticLogs.size >= MAX_DIAGNOSTICS) {
                diagnosticLogs.removeAt(0)
            }
            diagnosticLogs.add(diag)
        }
    }

    fun getLastSmsSyncInfo(context: Context): Pair<Long, Int> {
        return try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            Pair(
                prefs.getLong(KEY_LAST_SMS_SYNC_AT, 0L),
                prefs.getInt(KEY_LAST_SMS_SYNC_DAYS, 0)
            )
        } catch (_: Exception) {
            Pair(0L, 0)
        }
    }

    fun getDiagnostics(): Map<String, Any> {
        return mapOf(
            "isConnected" to isConnected,
            "lastConnectedTime" to lastConnectedTime,
            "totalObserved" to (totalNotificationsObserved + totalSmsObserved),
            "totalFinancial" to (totalFinancialCaptured + totalSmsCaptured),
            "totalSmsObserved" to totalSmsObserved,
            "totalSmsCaptured" to totalSmsCaptured,
            "queueSize" to memoryQueue.size,
            "recentLogs" to synchronized(diagnosticLogs) { ArrayList(diagnosticLogs) }
        )
    }
}
