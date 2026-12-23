import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/architecture_artifact.dart';
import 'package:kairo/core/models/architecture_drift.dart';
import 'package:kairo/core/models/book.dart';
import 'package:kairo/core/models/brutalist_review.dart';
import 'package:kairo/core/models/clothing_item.dart';
import 'package:kairo/core/models/commitment.dart';
import 'package:kairo/core/models/core_observation.dart';
import 'package:kairo/core/models/crucible_state.dart';
import 'package:kairo/core/models/daily_metric.dart';
import 'package:kairo/core/models/daily_plan.dart';
import 'package:kairo/core/models/decision_log.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/focus_session.dart';
import 'package:kairo/core/models/gita_shloka.dart';
import 'package:kairo/core/models/idea.dart';
import 'package:kairo/core/models/liar_goal.dart';
import 'package:kairo/core/models/memory_edge.dart';
import 'package:kairo/core/models/need.dart';
import 'package:kairo/core/models/project.dart';
import 'package:kairo/core/models/psychosomatic_scan.dart';
import 'package:kairo/core/models/raw_financial_transaction.dart';
import 'package:kairo/core/models/report.dart';
import 'package:kairo/core/models/sleep_log.dart';
import 'package:kairo/core/models/task.dart';
import 'package:kairo/core/models/user_profile.dart';
import 'package:kairo/core/models/weekly_autopsy.dart';
import 'package:kairo/core/models/weekly_roulette.dart';
import 'package:kairo/core/models/workout_session.dart';
import 'package:kairo/core/services/backup_export_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/test_isar.dart';

final _schemas = <CollectionSchema<dynamic>>[
  AccountSchema, ArchitectureArtifactSchema, ArchitectureDriftSchema, BookSchema, BrutalistReviewSchema,
  ClothingItemSchema, CommitmentSchema, CoreObservationSchema, CrucibleStateSchema, DailyMetricSchema,
  DailyPlanSchema, DecisionLogSchema, FinancialEventSchema, FocusSessionSchema, GitaShlokaSchema, IdeaSchema,
  LiarGoalSchema, MemoryEdgeSchema, NeedSchema, ProjectSchema, PsychosomaticScanSchema,
  RawFinancialTransactionSchema, ReportSchema, SleepLogSchema, TaskSchema, UserProfileSchema,
  WeeklyAutopsySchema, WeeklyRouletteSchema, WorkoutSessionSchema,
];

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
    db = await openTestIsar(_schemas);
    service = BackupExportService(db);
  });
  tearDown(() => db.close(deleteFromDisk: true));

  Future<void> addPlan(String title) => db.writeTxn(() => db.dailyPlans.put(
        DailyPlan()
          ..date = DateTime(2026, 12, 23)
          ..peak1Title = title
          ..peak1Completed = true,
      ));

  test('covers every schema that main.dart opens', () {
    final opened = RegExp(r'^\s+(\w+)Schema,', multiLine: true)
        .allMatches(File('lib/main.dart').readAsStringSync())
        .map((m) => m.group(1))
        .toSet();
    expect(opened, isNotEmpty);
    expect(service.collections.values.map((c) => c.name).toSet(), opened);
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
