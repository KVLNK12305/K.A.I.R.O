import 'dart:convert';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'finance/money_settings.dart';
import 'kairo_context_service.dart';
import 'workout_service.dart';
import '../models/account.dart';
import '../models/architecture_artifact.dart';
import '../models/architecture_drift.dart';
import '../models/book.dart';
import '../models/brutalist_review.dart';
import '../models/clothing_item.dart';
import '../models/commitment.dart';
import '../models/core_observation.dart';
import '../models/crucible_state.dart';
import '../models/daily_metric.dart';
import '../models/daily_plan.dart';
import '../models/decision_log.dart';
import '../models/financial_event.dart';
import '../models/focus_session.dart';
import '../models/gita_shloka.dart';
import '../models/idea.dart';
import '../models/knowledge_note.dart';
import '../models/liar_goal.dart';
import '../models/memory_edge.dart';
import '../models/message_format.dart';
import '../models/money_category.dart';
import '../models/money_plan.dart';
import '../models/need.dart';
import '../models/project.dart';
import '../models/psychosomatic_scan.dart';
import '../models/raw_financial_transaction.dart';
import '../models/report.dart';
import '../models/sleep_log.dart';
import '../models/task.dart';
import '../models/user_profile.dart';
import '../models/vpa_rule.dart';
import '../models/weekly_autopsy.dart';
import '../models/weekly_roulette.dart';
import '../models/workout_routine.dart';
import '../models/workout_session.dart';

class BackupFormatException implements Exception {
  final String message;
  const BackupFormatException(this.message);

  @override
  String toString() => message;
}

/// A backup that has been read and checked but not yet written to the database.
class ParsedBackup {
  final DateTime? exportedAt;
  final Map<String, List<Map<String, dynamic>>> collections;
  final Map<String, dynamic> settings;

  const ParsedBackup({required this.exportedAt, required this.collections, required this.settings});

  int get recordCount => collections.values.fold(0, (sum, rows) => sum + rows.length);
}

class BackupExportService {
  static const int formatVersion = 4;

  /// Settings worth carrying over. API keys and tokens are deliberately left out so a
  /// backup file is safe to keep in cloud storage.
  static const List<String> _settingKeys = [
    'kairo_sleep_hours_per_night',
    'kairo_urgent_overrides',
    'kairo_urgent_week_start',
    'kairo_custom_recurring_blocks',
    'kairo_adaptive_alarms_enabled',
    MoneySettings.storageKey,
    WorkoutService.goalKey,
    WorkoutService.restKey,
  ];

  final Isar isar;
  BackupExportService(this.isar);

  /// Every collection in the database. backup_restore_test.dart fails if a schema opened
  /// in kairo_isar.dart is missing here.
  Map<String, IsarCollection<dynamic>> get collections => {
        'accounts': isar.accounts,
        'architectureArtifacts': isar.architectureArtifacts,
        'architectureDrifts': isar.architectureDrifts,
        'books': isar.books,
        'brutalistReviews': isar.brutalistReviews,
        'clothingItems': isar.clothingItems,
        'commitments': isar.commitments,
        'coreObservations': isar.coreObservations,
        'crucibleStates': isar.crucibleStates,
        'dailyMetrics': isar.dailyMetrics,
        'dailyPlans': isar.dailyPlans,
        'decisionLogs': isar.decisionLogs,
        'financialEvents': isar.financialEvents,
        'focusSessions': isar.focusSessions,
        'gitaShlokas': isar.gitaShlokas,
        'ideas': isar.ideas,
        'knowledgeNotes': isar.knowledgeNotes,
        'liarGoals': isar.liarGoals,
        'memoryEdges': isar.memoryEdges,
        'messageFormats': isar.messageFormats,
        'loanRepayments': isar.loanRepayments,
        'moneyBudgets': isar.moneyBudgets,
        'moneyCategorys': isar.moneyCategorys,
        'moneyLoans': isar.moneyLoans,
        'plannedPayments': isar.plannedPayments,
        'needs': isar.needs,
        'projects': isar.projects,
        'psychosomaticScans': isar.psychosomaticScans,
        'rawFinancialTransactions': isar.rawFinancialTransactions,
        'reports': isar.reports,
        'sleepLogs': isar.sleepLogs,
        'tasks': isar.tasks,
        'unreadMessages': isar.unreadMessages,
        'userProfiles': isar.userProfiles,
        'vpaRules': isar.vpaRules,
        'weeklyAutopsys': isar.weeklyAutopsys,
        'weeklyRoulettes': isar.weeklyRoulettes,
        'workoutRoutines': isar.workoutRoutines,
        'workoutSessions': isar.workoutSessions,
      };

  Future<String> buildBackupJson() async {
    final data = <String, dynamic>{};
    for (final entry in collections.entries) {
      data[entry.key] = await entry.value.where().exportJson();
    }

    final prefs = await SharedPreferences.getInstance();
    return const JsonEncoder.withIndent(' ').convert({
      'app': 'kairo',
      'formatVersion': formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'collections': data,
      'settings': {
        for (final key in _settingKeys)
          if (prefs.get(key) != null) key: prefs.get(key),
      },
    });
  }

  /// Checks a backup file without touching the database.
  ParsedBackup parse(String source) {
    final Object? root;
    try {
      root = jsonDecode(source);
    } on FormatException {
      throw const BackupFormatException('This file is not valid JSON.');
    }
    if (root is! Map<String, dynamic> || root['app'] != 'kairo' || root['collections'] is! Map<String, dynamic>) {
      throw const BackupFormatException('This is not a restorable K.A.I.R.O. backup.');
    }
    final version = root['formatVersion'];
    if (version is! int || version > formatVersion) {
      throw const BackupFormatException('This backup was made by a newer version of the app.');
    }

    final parsed = <String, List<Map<String, dynamic>>>{};
    for (final entry in (root['collections'] as Map<String, dynamic>).entries) {
      final rows = entry.value;
      if (!collections.containsKey(entry.key) || rows is! List || rows.any((r) => r is! Map<String, dynamic>)) {
        throw BackupFormatException('Unrecognised data in "${entry.key}".');
      }
      parsed[entry.key] = rows.cast<Map<String, dynamic>>();
    }

    final settings = root['settings'];
    return ParsedBackup(
      exportedAt: DateTime.tryParse(root['exportedAt']?.toString() ?? ''),
      collections: parsed,
      settings: settings is Map<String, dynamic> ? settings : const {},
    );
  }

  /// Replaces the collections in [backup] in one transaction, so a failure part-way
  /// leaves the existing data untouched.
  Future<void> restore(ParsedBackup backup) async {
    await isar.writeTxn(() async {
      for (final entry in backup.collections.entries) {
        final collection = collections[entry.key]!;
        await collection.clear();
        await collection.importJson(entry.value);
      }
    });

    // A lock belongs to a phone, not to a backup, so this phone's stays as it is
    final locked = (await MoneySettings.load()).locked;
    final prefs = await SharedPreferences.getInstance();
    for (final key in _settingKeys) {
      final value = backup.settings[key];
      if (value is bool) await prefs.setBool(key, value);
      if (value is num) await prefs.setDouble(key, value.toDouble());
      if (value is String) await prefs.setString(key, value);
      if (value is List) await prefs.setStringList(key, value.map((v) => v.toString()).toList());
    }
    await (await MoneySettings.load()).copyWith(locked: locked).save();
  }

  Future<String> buildDossierMarkdown() async {
    final dossier = await KairoContextService(isar).buildSystemicDossier();
    return dossier.toFormattedPromptContext();
  }
}
