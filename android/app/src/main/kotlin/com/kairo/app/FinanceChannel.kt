package com.kairo.app

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.ContactsContract.PhoneLookup
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class FinanceChannel(private val context: Context, flutterEngine: FlutterEngine) {
    private val channelName = "com.kairo.app/finance"
    private val channel: MethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
    private val mainHandler = Handler(Looper.getMainLooper())

    init {
        // Wire real-time notification + SMS capture callback to Flutter
        KairoFinanceInbox.onCaptureListener = {
            mainHandler.post {
                channel.invokeMethod("onNotificationReceived", null)
            }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkNotificationListenerPermission" -> {
                    try {
                        val cn = ComponentName(context, KairoNotificationListenerService::class.java)
                        val flat = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
                        val isGranted = flat != null && flat.contains(cn.flattenToString())
                        result.success(isGranted)
                    } catch (e: Exception) {
                        result.error("CHECK_PERMISSION_ERROR", e.message, null)
                    }
                }
                "requestNotificationListenerPermission" -> {
                    try {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("REQUEST_PERMISSION_ERROR", e.message, null)
                    }
                }
                "checkSmsPermission" -> {
                    try {
                        val receiveGranted = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.RECEIVE_SMS
                        ) == PackageManager.PERMISSION_GRANTED
                        val readGranted = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.READ_SMS
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(receiveGranted || readGranted)
                    } catch (e: Exception) {
                        result.error("CHECK_SMS_ERROR", e.message, null)
                    }
                }
                "checkReadSmsPermission" -> {
                    try {
                        val readGranted = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.READ_SMS
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(readGranted)
                    } catch (e: Exception) {
                        result.error("CHECK_READ_SMS_ERROR", e.message, null)
                    }
                }
                "confirmIdentity" -> {
                    val activity = context as? MainActivity
                    if (activity == null) result.success("cancelled") else activity.confirmIdentity { result.success(it) }
                }
                "lookupContacts" -> {
                    val numbers = call.argument<List<String>>("numbers") ?: emptyList()
                    Thread {
                        try {
                            val names = lookupContacts(numbers)
                            mainHandler.post { result.success(names) }
                        } catch (e: Exception) {
                            mainHandler.post { result.error("CONTACTS_ERROR", e.message, null) }
                        }
                    }.start()
                }
                "scanSmsInbox" -> {
                    try {
                        val readGranted = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.READ_SMS
                        ) == PackageManager.PERMISSION_GRANTED
                        if (!readGranted) {
                            result.success(
                                mapOf(
                                    "permissionDenied" to true,
                                    "scanned" to 0,
                                    "matched" to 0,
                                    "daysBack" to (call.argument<Int>("daysBack") ?: 180)
                                )
                            )
                        } else {
                            val daysBack = call.argument<Int>("daysBack") ?: 180
                            // Months of messages take a while to read; keep the UI thread free.
                            Thread {
                                val summary = KairoFinanceInbox.scanRecentSmsInbox(context, daysBack)
                                mainHandler.post { result.success(summary + ("permissionDenied" to false)) }
                            }.start()
                        }
                    } catch (e: Exception) {
                        result.error("SCAN_SMS_ERROR", e.message, null)
                    }
                }
                "isBatteryOptimizationIgnored" -> {
                    try {
                        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                        val ignored = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && pm != null) {
                            pm.isIgnoringBatteryOptimizations(context.packageName)
                        } else {
                            true
                        }
                        result.success(ignored)
                    } catch (e: Exception) {
                        result.error("BATTERY_CHECK_ERROR", e.message, null)
                    }
                }
                "openAppInfoSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.fromParts("package", context.packageName, null)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        context.startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("APP_INFO_ERROR", e.message, null)
                    }
                }
                "openBatterySettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        } else {
                            Intent(Settings.ACTION_SETTINGS)
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("BATTERY_SETTINGS_ERROR", e.message, null)
                    }
                }
                "getPendingNotifications" -> {
                    try {
                        val items = KairoNotificationListenerService.popPending(context)
                        result.success(items)
                    } catch (e: Exception) {
                        result.error("GET_PENDING_ERROR", e.message, null)
                    }
                }
                "getDiagnosticStatus" -> {
                    try {
                        val cn = ComponentName(context, KairoNotificationListenerService::class.java)
                        val flat = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
                        val isGranted = flat != null && flat.contains(cn.flattenToString())
                        val smsGranted = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.RECEIVE_SMS
                        ) == PackageManager.PERMISSION_GRANTED ||
                            ContextCompat.checkSelfPermission(
                                context,
                                Manifest.permission.READ_SMS
                            ) == PackageManager.PERMISSION_GRANTED
                        val readSmsGranted = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.READ_SMS
                        ) == PackageManager.PERMISSION_GRANTED
                        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                        val batteryUnrestricted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && pm != null) {
                            pm.isIgnoringBatteryOptimizations(context.packageName)
                        } else {
                            true
                        }
                        val diags = KairoNotificationListenerService.getDiagnostics().toMutableMap()
                        val (lastSmsSyncAt, lastSmsSyncDays) = KairoFinanceInbox.getLastSmsSyncInfo(context)
                        diags["isRegistered"] = true
                        diags["isPermissionGranted"] = isGranted
                        diags["isSmsGranted"] = smsGranted
                        diags["isReadSmsGranted"] = readSmsGranted
                        diags["isBatteryUnrestricted"] = batteryUnrestricted
                        diags["lastSmsSyncAt"] = lastSmsSyncAt
                        diags["lastSmsSyncDays"] = lastSmsSyncDays
                        result.success(diags)
                    } catch (e: Exception) {
                        result.error("GET_DIAGNOSTICS_ERROR", e.message, null)
                    }
                }
                "rebindListener" -> {
                    try {
                        val success = KairoNotificationListenerService.tryRebind(context)
                        result.success(success)
                    } catch (e: Exception) {
                        result.error("REBIND_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Asks the address book about these numbers only. Android matches loosely, so compare all ten digits. */
    private fun lookupContacts(numbers: List<String>): Map<String, String> {
        val found = HashMap<String, String>()
        for (number in numbers) {
            val uri = Uri.withAppendedPath(PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number))
            context.contentResolver.query(uri, arrayOf(PhoneLookup.DISPLAY_NAME, PhoneLookup.NUMBER), null, null, null)
                ?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val name = cursor.getString(0)?.trim().orEmpty()
                        val digits = cursor.getString(1).orEmpty().filter { it.isDigit() }
                        if (name.isNotEmpty() && digits.takeLast(10) == number) {
                            found[number] = name
                            break
                        }
                    }
                }
        }
        return found
    }
}
