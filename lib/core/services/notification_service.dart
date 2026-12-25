import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:isar_community/isar.dart';
import '../models/daily_plan.dart';
import '../models/decision_log.dart';
import '../models/financial_event.dart';
import '../models/money_plan.dart';
import 'finance/contact_service.dart';
import 'finance/money_settings.dart';
import 'finance/review_action_handler.dart';
import 'kairo_isar.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  Future<void>? _initializing;

  static const int focusEndId = 300;

  /// Safe to call concurrently; permission prompts are only shown once.
  Future<void> init() async {
    if (_initialized) return;
    try {
      await (_initializing ??= _init());
    } finally {
      _initializing = null;
    }
  }

  Future<void> _init() async {

    tz.initializeTimeZones();
    try {
      final timeZoneName = (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (e) {
      debugPrint("Could not set local timezone: $e. Falling back to UTC.");
      tz.setLocalLocation(tz.UTC);
    }

    if (Platform.isAndroid) {
      final status = await Permission.notification.status;
      if (status.isDenied) {
        await Permission.notification.request();
      }
      final androidPlugin = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestExactAlarmsPermission();
    }

    const androidSettings = AndroidInitializationSettings('@drawable/ic_notification');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) async {
        if (response.actionId?.isNotEmpty ?? false) {
          await ReviewActionHandler.handleResponse(response);
          if (response.id != null) await _notifications.cancel(id: response.id!);
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    _initialized = true;
    debugPrint("NotificationService initialized successfully.");
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  /// Evaluates user's live database state and generates customized, non-generic reminders.
  /// Cancels previously scheduled static slots before rescheduling to prevent ghost notifications.
  Future<void> scheduleContextualNotifications(Isar isar) async {
    if (!_initialized) await init();

    // Cancel stale daily static notifications (IDs 1-3) and contextual slots (IDs 10-13;
    // 12 and 13 belonged to the retired scan / liar-goal checks and are cancelled for upgraders)
    // so old slots don't ghost when state changes between app launches
    for (final id in [1, 2, 3, 10, 11, 12, 13]) {
      await _notifications.cancel(id: id);
    }

    final now = DateTime.now();
    // Generic prompts repeat daily; anything naming a specific Peak or decision fires once,
    // because its text goes stale.
    final slots = <Map<String, dynamic>>[
      {'id': 1, 'hour': 7, 'min': 0, 'repeats': true, 'title': 'K.A.I.R.O — 🌅 Daily Anchor', 'body': 'What is your single non-negotiable objective today?'},
      {'id': 3, 'hour': 18, 'min': 30, 'repeats': true, 'title': 'K.A.I.R.O — 🧘 Evening Reflection', 'body': 'Close the day: did you do it, and what matters tomorrow?'},
    ];

    // 1. Check for Pending Overdue Decision Logs
    try {
      final overdueDecisions = await isar.decisionLogs
          .where()
          .filter()
          .verdictEqualTo('Pending')
          .and()
          .reviewDateLessThan(now)
          .findAll();

      if (overdueDecisions.isNotEmpty) {
        final d = overdueDecisions.first;
        slots.add({
          'id': 10,
          'hour': 12,
          'min': 30,
          'title': 'K.A.I.R.O — 🎯 Decision Retrospective',
          'body': 'Outcome due: Did your prediction for "${d.title}" match reality?',
        });
      }
    } catch (e) {
      debugPrint("Notice: Contextual decision query failed: $e");
    }

    // 2. Check for an incomplete Peak 1 in today's DailyPlan
    try {
      final todayStart = DateTime(now.year, now.month, now.day);
      final plan = await isar.dailyPlans.filter().dateEqualTo(todayStart).findFirst();

      if (shouldRemindPeak1(plan, now)) {
        slots.add({
          'id': 11,
          'hour': 14,
          'min': 45,
          'title': 'K.A.I.R.O — ⚡ Peak 1 Momentum',
          'body': 'Circadian drop ahead: Priority "${plan!.peak1Title.trim()}" is still unfinished.',
        });
      }
    } catch (e) {
      debugPrint("Notice: Contextual peak query failed: $e");
    }

    await _scheduleSlots(slots);
  }

  /// Only for today's unfinished Peak 1, and only while the 14:45 slot is still ahead.
  static bool shouldRemindPeak1(DailyPlan? plan, DateTime now) {
    return plan != null &&
        plan.peak1Title.trim().isNotEmpty &&
        !plan.peak1Completed &&
        now.isBefore(DateTime(now.year, now.month, now.day, 14, 45));
  }

  /// Alerts when a focus session's time is up. Uses the alarm category so it can sound
  /// through the DND mode the session itself turned on.
  Future<void> scheduleFocusEnd(DateTime endsAt, String title) async {
    if (!_initialized) await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kairo_focus_end_v1',
        'Focus Session Complete',
        channelDescription: 'Alerts you when a focus session ends',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        icon: '@drawable/ic_notification',
      ),
    );
    Future<void> schedule(AndroidScheduleMode mode) => _notifications.zonedSchedule(
          id: focusEndId,
          title: 'K.A.I.R.O — Focus complete',
          body: title,
          scheduledDate: tz.TZDateTime.from(endsAt, tz.local),
          notificationDetails: details,
          androidScheduleMode: mode,
        );
    try {
      await schedule(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (_) {
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  static const _plannedIds = 90000;

  /// One reminder on the morning each planned payment is due. Replaces all earlier ones.
  Future<void> schedulePlannedReminders(List<PlannedPayment> plans) async {
    if (!Platform.isAndroid) return;
    if (!_initialized) await init();
    for (final waiting in await _notifications.pendingNotificationRequests()) {
      if (waiting.id >= _plannedIds) await _notifications.cancel(id: waiting.id);
    }
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kairo_planned_payment_v1',
        'Planned payments',
        channelDescription: 'Reminds you on the day a planned payment is due',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@drawable/ic_notification',
        visibility: NotificationVisibility.private,
      ),
    );
    for (final p in plans.where((p) => p.remind)) {
      final at = tz.TZDateTime(tz.local, p.nextDue.year, p.nextDue.month, p.nextDue.day, 9);
      if (at.isBefore(tz.TZDateTime.now(tz.local))) continue;
      final incoming = p.type == FinancialEventType.inflow;
      await _notifications.zonedSchedule(
        id: _plannedIds + p.id,
        title: '${p.title} is ${incoming ? 'expected' : 'due'} today',
        body: MoneySettings.current.hidden || MoneySettings.current.locked ? 'Open Money to see it' : '₹${p.amount.toStringAsFixed(0)}',
        scheduledDate: at,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> cancelFocusEnd() => _notifications.cancel(id: focusEndId);

  Future<void> _scheduleSlots(List<Map<String, dynamic>> slots) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kairo_discipline_engine_v2',
        'K.A.I.R.O Intelligence Engine',
        channelDescription: 'Situational habit and executive decision reminders',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        color: Color(0xFF1CB0F6),
      ),
    );

    for (final slot in slots) {
      try {
        await _notifications.zonedSchedule(
          id: slot['id'] as int,
          title: slot['title'] as String,
          body: slot['body'] as String,
          scheduledDate: _nextInstanceOfTime(slot['hour'] as int, slot['min'] as int),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: slot['repeats'] == true ? DateTimeComponents.time : null,
        );
      } catch (e) {
        await _notifications.zonedSchedule(
          id: slot['id'] as int,
          title: slot['title'] as String,
          body: slot['body'] as String,
          scheduledDate: _nextInstanceOfTime(slot['hour'] as int, slot['min'] as int),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: slot['repeats'] == true ? DateTimeComponents.time : null,
        );
      }
    }
  }

  Future<void> showInstantNotification(String title, String body, {int? id}) async {
    // Use time-based hash if no explicit ID provided to prevent silent overwrites on rapid calls
    id ??= DateTime.now().millisecondsSinceEpoch % 100000;
    if (!_initialized) await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kairo_instant_v2',
        'System Alerts',
        channelDescription: 'Instant system alerts and notifications',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      ),
    );
    final formattedTitle = title.startsWith('K.A.I.R.O') ? title : 'K.A.I.R.O — $title';
    await _notifications.show(id: id, title: formattedTitle, body: body, notificationDetails: details);
  }

  Future<void> showAdaptiveAlarmRecommendation(String reason) async {
    if (!_initialized) await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kairo_adaptive_alarms_v2',
        'Adaptive Alarm Recommendations',
        channelDescription: 'Dynamic alarm suggestions based on Google Calendar schedule',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        color: Color(0xFFFFA000),
      ),
    );
    await _notifications.show(
      id: 200,
      title: "K.A.I.R.O — ⚡ Adaptive Alarm Adjustment",
      body: reason,
      notificationDetails: details,
    );
  }

  /// Asks for a tag on an unrecognised expense, straight from the notification shade.
  Future<void> showReviewTransactionNotification(FinancialEvent event) async {
    if (!Platform.isAndroid) return;
    if (!_initialized) await init();

    final label = event.payeeName;
    final tags = await ReviewActionHandler.tagsForNotification(await openKairoIsar());
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kairo_expense_review_v1',
        'Expense Quick Tagging',
        channelDescription: 'One-tap tagging for unrecognised expenses',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@drawable/ic_notification',
        // Amounts and payees stay off the lock screen.
        visibility: NotificationVisibility.private,
        actions: [
          for (final t in tags)
            AndroidNotificationAction(t.actionId, t.label, showsUserInterface: false, cancelNotification: true),
        ],
      ),
    );
    await _notifications.show(
      id: 50000 + (event.id % 40000),
      title: 'Tag ₹${event.amount.toStringAsFixed(0)} • $label',
      body: 'Tap a tag. K.A.I.R.O. will remember it for next time.',
      notificationDetails: details,
      payload: ReviewActionHandler.encodePayload(eventId: event.id, vpaOrMerchant: event.vpaOrMerchant),
    );
  }

  Future<void> cancelAll() async {
    await _notifications.cancelAll();
  }
}
