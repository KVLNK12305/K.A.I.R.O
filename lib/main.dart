import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'Nav/splash_screen.dart';
import 'core/theme/app_theme.dart';
import 'core/services/kairo_isar.dart';
import 'core/services/notification_service.dart';
import 'core/services/google_api_service.dart';
import 'core/services/alarm_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/services/home_widget_sync_service.dart';
import 'core/services/financial_ledger_service.dart';
import 'core/services/accountability_service.dart';

// Create a global instance of Isar so any screen can access it easily
late Isar isar;

Future<void> main() async {
  // 1. Ensure Flutter engine bindings are ready before doing async native disk tasks
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notifications
  try {
    await NotificationService().init();

    final prefs = await SharedPreferences.getInstance();
    final adaptiveEnabled = prefs.getBool('kairo_adaptive_alarms_enabled') ?? true;
    if (adaptiveEnabled) {
      GoogleApiService().signInSilently().then((account) async {
        if (account != null) {
          final tomorrowEvents = await GoogleApiService().fetchTomorrowEvents();
          final rec = await AlarmService().analyzeAndRecommendAlarm(tomorrowEvents);
          if (rec.hour != 6 || rec.minute != 0) {
            await NotificationService().showAdaptiveAlarmRecommendation(rec.reason);
          }
        }
      }).catchError((e) {
        debugPrint("Notice: Adaptive alarm check error: $e");
      });
    }
  } catch (e) {
    debugPrint("Notice: Notification/Streak init warning: $e");
  }

  // 2. Open the local Isar database (shared schema list across foreground + background isolates)
  isar = await openKairoIsar();


  // 4. Schedule situational contextual notifications based on live DB state
  NotificationService().scheduleContextualNotifications(isar).catchError((e) {
    debugPrint("Notice: Contextual notification scheduling error: $e");
  });

  // 5. Sync home screen widgets
  HomeWidgetSyncService.syncAllWidgets().catchError((e) {
    debugPrint("Notice: Initial widget sync error: $e");
  });

  // 6. Run accountability checks (weekly peak execution rate)
  AccountabilityService(isar).runAccountabilityChecks().catchError((e) {
    debugPrint("Notice: Accountability check error: $e");
    return <String>[];
  });

  // 7. Ingest pending payment notifications and migrate legacy kairo_node files if present
  final financeLedger = FinancialLedgerService(isar);
  financeLedger.migrateKairoNodeIfPresent().then((_) {}).catchError((e) {
    debugPrint("Notice: Kairo node expense migration warning: $e");
  });
  financeLedger.syncAndroidNotifications().then((_) {}).catchError((e) {
    debugPrint("Notice: Android payment notification sync warning: $e");
  });

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K.A.I.R.O',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.brutalist,
      home: const SplashScreen(),
    );
  }
}
