import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:isar_community/isar.dart';
import '../../models/raw_financial_transaction.dart';
import '../notification_service.dart';
import 'contact_service.dart';
import '../../models/message_format.dart';
import 'message_format_service.dart';
import 'payment_ingestion_adapter.dart';
import 'payment_notification_parser.dart';
import 'payment_resolution_engine.dart';

class NotificationObserverDiagnostics {
  final bool isRegistered;
  final bool isPermissionGranted;
  final bool isSmsGranted;
  final bool isBatteryUnrestricted;
  final bool isConnected;
  final DateTime? lastConnectedTime;
  final DateTime? lastSmsSyncTime;
  final int lastSmsSyncDays;
  final int totalObserved;
  final int totalFinancial;
  final int queueSize;
  final List<Map<String, dynamic>> recentLogs;

  const NotificationObserverDiagnostics({
    required this.isRegistered,
    required this.isPermissionGranted,
    this.isSmsGranted = false,
    this.isBatteryUnrestricted = false,
    required this.isConnected,
    this.lastConnectedTime,
    this.lastSmsSyncTime,
    this.lastSmsSyncDays = 0,
    required this.totalObserved,
    required this.totalFinancial,
    required this.queueSize,
    required this.recentLogs,
  });

  String get stateName {
    if (!isRegistered) return "LISTENER_NOT_REGISTERED";
    if (!isPermissionGranted) return "PERMISSION_NOT_GRANTED";
    if (!isConnected) return "LISTENER_NOT_CONNECTED";
    if (totalObserved == 0) return "LISTENER_CONNECTED_NO_NOTIFICATION";
    if (totalFinancial > 0) return "PAYMENT_NOTIFICATION_DETECTED";
    return "NOTIFICATION_RECEIVED";
  }
}

class AndroidNotificationAdapter implements PaymentIngestionAdapter {
  static const MethodChannel _channel = MethodChannel('com.kairo.app/finance');
  final PaymentResolutionEngine resolutionEngine;
  final PaymentNotificationParser parser;
  static void Function()? onPaymentNotificationCaptured;

  @override
  final String sourceName = 'android_notification';

  AndroidNotificationAdapter({
    required this.resolutionEngine,
    PaymentNotificationParser? parser,
  }) : parser = parser ?? PaymentNotificationParser() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onNotificationReceived') {
      await ingest();
      onPaymentNotificationCaptured?.call();
    }
  }

  /// Check if K.A.I.R.O. has Notification Listener permission in Android Settings
  static Future<bool> isPermissionGranted() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkNotificationListenerPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Launch Android Notification Access settings screen
  static Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? opened = await _channel.invokeMethod<bool>('requestNotificationListenerPermission');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Check if RECEIVE_SMS runtime permission is granted on Android
  static Future<bool> isSmsPermissionGranted() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkSmsPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Check specifically if READ_SMS permission is granted for inbox history sync
  static Future<bool> isReadSmsPermissionGranted() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkReadSmsPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Prompt Android runtime RECEIVE_SMS permission
  static Future<bool> requestSmsPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final status = await Permission.sms.request();
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }

  /// Check if K.A.I.R.O. is exempt from Android battery optimizations (Unrestricted)
  static Future<bool> isBatteryUnrestricted() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? ignored = await _channel.invokeMethod<bool>('isBatteryOptimizationIgnored');
      return ignored ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Scans SMS from the local inbox (on-device only) up to [daysBack] days (default 180 = 6 months).
  static Future<({
    bool permissionGranted,
    int scanned,
    int matched,
    int daysBack,
    DateTime? oldestTimestamp,
    DateTime? newestTimestamp,
    String? errorMessage,
  })> scanSmsInbox({
    int daysBack = 180,
  }) async {
    if (!Platform.isAndroid) {
      return (
        permissionGranted: false,
        scanned: 0,
        matched: 0,
        daysBack: daysBack,
        oldestTimestamp: null,
        newestTimestamp: null,
        errorMessage: 'SMS sync is only supported on Android.',
      );
    }
    try {
      bool granted;
      try {
        granted = await isReadSmsPermissionGranted();
      } catch (_) {
        granted = await Permission.sms.isGranted;
      }
      if (!granted) {
        granted = await requestSmsPermission();
        if (granted) {
          try {
            granted = await isReadSmsPermissionGranted();
          } catch (_) {
            granted = await Permission.sms.isGranted;
          }
        }
      }
      if (!granted) {
        return (
          permissionGranted: false,
          scanned: 0,
          matched: 0,
          daysBack: daysBack,
          oldestTimestamp: null,
          newestTimestamp: null,
          errorMessage: null,
        );
      }
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'scanSmsInbox',
        {'daysBack': daysBack},
      );
      final map = res != null ? Map<String, dynamic>.from(res) : <String, dynamic>{};
      if (map['permissionDenied'] == true) {
        return (
          permissionGranted: false,
          scanned: 0,
          matched: 0,
          daysBack: daysBack,
          oldestTimestamp: null,
          newestTimestamp: null,
          errorMessage: null,
        );
      }
      final nativeErr = (map['error'] ?? '').toString().trim();
      final oldestMs = map['oldestTimestamp'] is int ? map['oldestTimestamp'] as int : 0;
      final newestMs = map['newestTimestamp'] is int ? map['newestTimestamp'] as int : 0;
      return (
        permissionGranted: true,
        scanned: (map['scanned'] as int?) ?? 0,
        matched: (map['matched'] as int?) ?? 0,
        daysBack: (map['daysBack'] as int?) ?? daysBack,
        oldestTimestamp: oldestMs > 0 ? DateTime.fromMillisecondsSinceEpoch(oldestMs) : null,
        newestTimestamp: newestMs > 0 ? DateTime.fromMillisecondsSinceEpoch(newestMs) : null,
        errorMessage: nativeErr.isEmpty ? null : nativeErr,
      );
    } catch (e) {
      return (
        permissionGranted: true,
        scanned: 0,
        matched: 0,
        daysBack: daysBack,
        oldestTimestamp: null,
        newestTimestamp: null,
        errorMessage: e.toString(),
      );
    }
  }

  /// Open App Info (needed on Android 15+ to tap ⋮ -> "Allow restricted settings" for sideloaded APKs)
  static Future<bool> openAppInfoSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? opened = await _channel.invokeMethod<bool>('openAppInfoSettings');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Open Android Battery Optimization settings
  static Future<bool> openBatterySettings() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? opened = await _channel.invokeMethod<bool>('openBatterySettings');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Request Android OS to rebind the NotificationListenerService
  static Future<bool> rebindService() async {
    if (!Platform.isAndroid) return false;
    try {
      final bool? result = await _channel.invokeMethod<bool>('rebindListener');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Get live diagnostic state of the Android notification observer
  static Future<NotificationObserverDiagnostics> getDiagnostics() async {
    if (!Platform.isAndroid) {
      return const NotificationObserverDiagnostics(
        isRegistered: false,
        isPermissionGranted: false,
        isConnected: false,
        totalObserved: 0,
        totalFinancial: 0,
        queueSize: 0,
        recentLogs: [],
      );
    }

    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('getDiagnosticStatus');
      if (res == null) throw Exception("Null response from getDiagnosticStatus");

      final map = Map<String, dynamic>.from(res);
      final lastTimeMs = map['lastConnectedTime'] as int? ?? 0;
      final lastSyncMs = map['lastSmsSyncAt'] as int? ?? 0;
      final rawLogs = (map['recentLogs'] as List<dynamic>?) ?? [];
      final logs = rawLogs.map((item) => Map<String, dynamic>.from(item as Map)).toList();

      return NotificationObserverDiagnostics(
        isRegistered: map['isRegistered'] as bool? ?? true,
        isPermissionGranted: map['isPermissionGranted'] as bool? ?? false,
        isSmsGranted: map['isSmsGranted'] as bool? ?? false,
        isBatteryUnrestricted: map['isBatteryUnrestricted'] as bool? ?? false,
        isConnected: map['isConnected'] as bool? ?? false,
        lastConnectedTime: lastTimeMs > 0 ? DateTime.fromMillisecondsSinceEpoch(lastTimeMs) : null,
        lastSmsSyncTime: lastSyncMs > 0 ? DateTime.fromMillisecondsSinceEpoch(lastSyncMs) : null,
        lastSmsSyncDays: map['lastSmsSyncDays'] as int? ?? 0,
        totalObserved: map['totalObserved'] as int? ?? 0,
        totalFinancial: map['totalFinancial'] as int? ?? 0,
        queueSize: map['queueSize'] as int? ?? 0,
        recentLogs: logs,
      );
    } catch (_) {
      return const NotificationObserverDiagnostics(
        isRegistered: true,
        isPermissionGranted: false,
        isConnected: false,
        totalObserved: 0,
        totalFinancial: 0,
        queueSize: 0,
        recentLogs: [],
      );
    }
  }

  @override
  Future<IngestionResult> ingest({bool suppressReviewNotifications = false}) async {
    if (!Platform.isAndroid) {
      return const IngestionResult(
        source: 'android_notification',
        totalReceived: 0,
        newPersisted: 0,
        duplicatesSkipped: 0,
        resolvedEventsCreated: 0,
        ignoredOrFailed: 0,
        errorMessages: ['Notification ingestion is only available on Android'],
      );
    }

    List<dynamic> rawList = [];
    try {
      final res = await _channel.invokeMethod<List<dynamic>>('getPendingNotifications');
      if (res != null) rawList = res;
    } catch (e) {
      return IngestionResult(
        source: sourceName,
        totalReceived: 0,
        newPersisted: 0,
        duplicatesSkipped: 0,
        resolvedEventsCreated: 0,
        ignoredOrFailed: 0,
        errorMessages: ['Error fetching pending notifications: $e'],
      );
    }

    return record(rawList, suppressReviewNotifications: suppressReviewNotifications);
  }

  /// Reads and saves what Android handed over.
  Future<IngestionResult> record(List<dynamic> rawList, {bool suppressReviewNotifications = false}) async {
    if (rawList.isEmpty) {
      return const IngestionResult(
        source: 'android_notification',
        totalReceived: 0,
        newPersisted: 0,
        duplicatesSkipped: 0,
        resolvedEventsCreated: 0,
        ignoredOrFailed: 0,
      );
    }

    final messages = MessageFormatService(resolutionEngine.isar);
    final formats = await messages.formats();
    final unread = <UnreadMessage>[];
    final rawTxns = <RawFinancialTransaction>[];
    int ignored = 0;

    for (final item in rawList) {
      if (item is! Map) {
        ignored++;
        continue;
      }

      final packageName = (item['packageName'] ?? '').toString();
      final title = (item['title'] ?? '').toString();
      final body = (item['body'] ?? '').toString();
      final postTimeRaw = item['postTime'];
      final postTime = postTimeRaw is int
          ? DateTime.fromMillisecondsSinceEpoch(postTimeRaw)
          : DateTime.now();

      final isSms = (item['source'] ?? 'NOTIFICATION').toString() == 'SMS';
      if (!isSms && !isPaymentApp(packageName)) {
        ignored++;
        continue;
      }
      final reading = isSms ? readMessage(parser, formats, title, body, postTime) : null;
      if (reading != null && reading.askUser) unread.add(MessageFormatService.unreadFrom(title, body, postTime));
      final parsed = isSms
          ? reading!.parsed
          : parser.parse(packageName: packageName, title: title, body: body, timestamp: postTime);

      if (parsed == null || parsed.status == ParsedPaymentStatus.failed) {
        ignored++;
        continue;
      }

      final raw = rawFrom(parsed, isSms ? 'SMS' : 'NOTIFICATION', title, body, postTime)
        ..rawPayload = jsonEncode(Map<String, dynamic>.from(item));

      rawTxns.add(raw);
    }

    // Foreign payments the user already dealt with are kept by their hash.
    final open = <UnreadMessage>[];
    for (final m in unread) {
      final hash = PaymentNotificationParser.computeRawHash(
          packageName: 'sms:${m.title}', title: m.title, body: m.body, timestamp: m.timestamp);
      if (await resolutionEngine.isar.rawFinancialTransactions.filter()
              .rawHashEqualTo(hash)
              .or()
              .group((q) => q
                  .rawBodyEqualTo(m.body)
                  .timestampBetween(m.timestamp.subtract(const Duration(days: 1)), m.timestamp.add(const Duration(days: 1))))
              .count() ==
          0) {
        open.add(m);
      }
    }
    await messages.saveUnread(open);
    return await resolutionEngine.resolveBatch(
      rawTxns,
      sourceName: sourceName,
      initialIgnoredCount: ignored,
      onNeedsReview: suppressReviewNotifications
          ? null
          : (event) async {
              await ContactService(resolutionEngine.isar).sync([event]).catchError((_) => 0);
              await NotificationService().showReviewTransactionNotification(event);
            },
    );
  }

  // Keep in step with KairoFinanceInbox.kt.
  static const _paymentApps = {
    'com.google.android.apps.nbu.paisa.user',
    'com.phonepe.app',
    'net.one97.paytm',
    'in.org.npci.upiapp',
    'com.dreamplug.androidapp',
    'com.naviapp',
    'com.mobikwik_new',
    'com.freecharge.android',
    'com.snapwork.hdfc',
    'com.csam.icici.bank.imobile',
    'com.sbi.lotusintouch',
    'com.sbi.upi',
    'com.axis.mobile',
    'com.msf.kbank.mobile',
    'com.bankofbaroda.mconnect',
  };

  static int get paymentAppCount => _paymentApps.length;

  /// Anyone can write "Rs 500 debited" in a chat or an email, so only payment and bank apps count.
  static bool isPaymentApp(String packageName) => _paymentApps.contains(packageName);

  /// Reads one SMS: the user's own lessons first, then the general rules.
  static ({ParsedPaymentInfo? parsed, bool askUser}) readMessage(
    PaymentNotificationParser parser,
    List<MessageFormat> formats,
    String title,
    String body,
    DateTime at,
  ) {
    if (MessageFormatService.isPerson(title)) return (parsed: null, askUser: false);
    final packageName = 'sms:$title';
    final taught = MessageFormatService.read(formats, title, body);
    if (taught != null) {
      return (
        parsed: taught.ignore
            ? null
            : parser.fromReading(taught, packageName: packageName, title: title, body: body, timestamp: at),
        askUser: false,
      );
    }
    final parsed = parser.parse(packageName: packageName, title: title, body: body, timestamp: at);
    return (parsed: parsed, askUser: parsed == null && PaymentNotificationParser.isWorthAsking(title, body));
  }

  static RawFinancialTransaction rawFrom(ParsedPaymentInfo parsed, String source, String title, String body, DateTime at) =>
      RawFinancialTransaction()
        ..source = source
        ..timestamp = parsed.timestamp ?? at
        ..amount = parsed.amount
        ..currency = parsed.currency
        ..direction = parsed.canonicalDirection
        ..rawTitle = title
        ..rawBody = body
        ..rawMerchant = parsed.merchantOrEntity
        ..vpa = parsed.vpa ?? ''
        ..paymentMethod = parsed.paymentMethod
        ..sourceAccountHint = parsed.sourceAccountHint
        ..accountLast4 = parsed.accountLast4
        ..referenceNumber = parsed.referenceNumber
        ..utrRrn = parsed.utrRrn
        ..rawHash = parsed.rawHash
        ..statedBalance = source == 'SMS' ? parsed.statedBalance : null // Only the bank's own SMS sets a balance
        ..isAtmWithdrawal = parsed.isAtmWithdrawal
        ..isUpiLiteTopup = parsed.isUpiLiteTopup
        ..isUpiLiteSpend = parsed.isUpiLiteSpend
        ..ingestedAt = DateTime.now();
}
