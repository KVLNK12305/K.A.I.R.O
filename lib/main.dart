import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'Nav/splash_screen.dart';
import 'core/theme/app_theme.dart';
import 'core/services/finance/money_plan_service.dart';
import 'core/services/finance/money_settings.dart';
import 'core/services/kairo_isar.dart';
import 'core/services/notification_service.dart';
import 'core/services/google_api_service.dart';
import 'core/services/alarm_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/services/secret_store.dart';
import 'core/services/home_widget_sync_service.dart';
import 'core/services/financial_ledger_service.dart';
import 'core/services/accountability_service.dart';

// Create a global instance of Isar so any screen can access it easily
late Isar isar;

/// Bumped after a restore to rebuild the app with fresh providers.
final appGeneration = ValueNotifier<int>(0);

Future<void> main() async {
  // 1. Ensure Flutter engine bindings are ready before doing async native disk tasks
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Open the database (schemas are listed in kairo_isar.dart)
  isar = await openKairoIsar();
  await MoneySettings.load();

  // 3. Sync home screen widgets
  HomeWidgetSyncService.syncAllWidgets().catchError((e) {
    debugPrint("Notice: Initial widget sync error: $e");
  });

  // 4. Ingest pending payment notifications and migrate legacy kairo_node files if present
  final financeLedger = FinancialLedgerService(isar);
  financeLedger.migrateKairoNodeIfPresent().then((_) {}).catchError((e) {
    debugPrint("Notice: Kairo node expense migration warning: $e");
  });
  financeLedger.syncAndroidNotifications().then((_) {}).catchError((e) {
    debugPrint("Notice: Android payment notification sync warning: $e");
  });

  // Older versions saved API keys as plain text; encrypt any that are left
  SecretStore.moveOldKeys().catchError((_) => debugPrint('Notice: Could not encrypt saved keys yet'));

  runApp(ValueListenableBuilder<int>(
    valueListenable: appGeneration,
    builder: (_, generation, _) => ProviderScope(
      key: ValueKey(generation),
      // Failed loads show their error; don't keep retrying in the background.
      retry: (_, _) => null,
      child: const MyApp(),
    ),
  ));

  // 5. After first frame: may show permission prompts, so it must never block startup
  await _initNotifications();
}

Future<void> _initNotifications() async {
  try {
    await NotificationService().init();
    await NotificationService().scheduleContextualNotifications(isar);
    await AccountabilityService(isar).runAccountabilityChecks();
    await MoneyPlanService(isar, FinancialLedgerService(isar)).updateReminders();

    final prefs = await SharedPreferences.getInstance();
    final adaptiveEnabled = prefs.getBool('kairo_adaptive_alarms_enabled') ?? true;
    if (adaptiveEnabled) {
      GoogleApiService().reconnectSilently().then((connected) async {
        if (connected) {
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
