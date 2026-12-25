import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/daily_plan.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/services/backup_export_service.dart';
import 'package:kairo/core/services/finance/money_settings.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/test_isar.dart';


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Isar db;
  late BackupExportService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'kairo_sleep_hours_per_night': 7.5,
      'kairo_custom_recurring_blocks': <String>['{"id":"1","title":"Work"}'],
      'groq_api_key': 'secret-key',
      'github_token': 'secret-token',
    });
    db = await openTestIsar(kairoIsarSchemas);
    service = BackupExportService(db);
  });
  tearDown(() => db.close(deleteFromDisk: true));

  Future<void> addPlan(String title) => db.writeTxn(() => db.dailyPlans.put(
        DailyPlan()
          ..date = DateTime(2026, 12, 23)
          ..peak1Title = title
          ..peak1Completed = true,
      ));

  test('covers every schema the app opens', () {
    expect(
      service.collections.values.map((c) => c.name).toSet(),
      kairoIsarSchemas.map((s) => s.name).toSet(),
    );
  });

  test('restores peaks, money and settings after the data is wiped', () async {
    await addPlan('Ship it');
    final when = DateTime(2026, 12, 22, 9, 30);
    await db.writeTxn(() => db.financialEvents.put(FinancialEvent()
      ..amount = 249.75
      ..type = FinancialEventType.outflow
      ..category = 'Food'
      ..timestamp = when));
    final backup = await service.buildBackupJson();

    await db.writeTxn(() => db.clear());
    SharedPreferences.setMockInitialValues({});
    await service.restore(service.parse(backup));

    final plan = (await db.dailyPlans.where().findAll()).single;
    expect(plan.date, DateTime(2026, 12, 23));
    expect(plan.peak1Title, 'Ship it');
    expect(plan.peak1Completed, isTrue);
    final event = (await db.financialEvents.where().findAll()).single;
    expect((event.amount, event.type, event.timestamp), (249.75, FinancialEventType.outflow, when));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('kairo_sleep_hours_per_night'), 7.5);
    expect(prefs.getStringList('kairo_custom_recurring_blocks'), hasLength(1));
  });

  test('a restore cannot switch off this phone’s Money lock', () async {
    await const MoneySettings().save();
    final backup = await service.buildBackupJson();
    await const MoneySettings(locked: true).save();
    await service.restore(service.parse(backup));
    expect((await MoneySettings.load()).locked, isTrue);
    MoneySettings.current = const MoneySettings();
  });

  test('replaces current records instead of merging', () async {
    await addPlan('Old');
    final backup = await service.buildBackupJson();
    await db.writeTxn(() => db.dailyPlans.put(DailyPlan()..date = DateTime(2026, 12, 24)));
    await service.restore(service.parse(backup));
    expect((await db.dailyPlans.where().findAll()).single.peak1Title, 'Old');
  });

  test('never contains API keys', () async {
    expect(await service.buildBackupJson(), isNot(contains('secret')));
  });

  test('rejects files that are not backups', () {
    for (final bad in [
      'not json',
      '[]',
      '{"tasks": []}',
      jsonEncode({'app': 'kairo', 'formatVersion': 99, 'collections': {}}),
      jsonEncode({'app': 'kairo', 'formatVersion': 3, 'collections': {'mystery': []}}),
    ]) {
      expect(() => service.parse(bad), throwsA(isA<BackupFormatException>()), reason: bad);
    }
  });

  test('a failed restore leaves existing data alone', () async {
    await addPlan('Keep me');
    final backup = ParsedBackup(exportedAt: null, settings: const {}, collections: {
      'dailyPlans': const [],
      'tasks': [
        {'title': 42},
      ],
    });
    await expectLater(service.restore(backup), throwsA(anything));
    expect((await db.dailyPlans.where().findAll()).single.peak1Title, 'Keep me');
  });
}
