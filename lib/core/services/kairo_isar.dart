import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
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

final List<CollectionSchema<dynamic>> kairoIsarSchemas = [
  // V2 Core Schemas
  CommitmentSchema,
  DailyPlanSchema,
  FinancialEventSchema,
  RawFinancialTransactionSchema,
  AccountSchema,
  VpaRuleSchema,
  MoneyCategorySchema,
  PlannedPaymentSchema,
  MoneyBudgetSchema,
  MoneyLoanSchema,
  LoanRepaymentSchema,
  MessageFormatSchema,
  UnreadMessageSchema,
  ReportSchema,
  WeeklyRouletteSchema,
  CoreObservationSchema,
  WorkoutSessionSchema,
  WorkoutRoutineSchema,
  KnowledgeNoteSchema,
  NeedSchema,
  ArchitectureArtifactSchema,
  ArchitectureDriftSchema,

  // Legacy schemas preserved for non-breaking migration
  TaskSchema,
  DailyMetricSchema,
  ClothingItemSchema,
  BrutalistReviewSchema,
  PsychosomaticScanSchema,
  LiarGoalSchema,
  CrucibleStateSchema,
  UserProfileSchema,
  MemoryEdgeSchema,
  BookSchema,
  IdeaSchema,
  ProjectSchema,
  GitaShlokaSchema,
  DecisionLogSchema,
  WeeklyAutopsySchema,
  FocusSessionSchema,
  SleepLogSchema,
];

/// Opens (or returns the already-open) default Isar instance.
/// Safe to call from both the main isolate and background notification isolates
/// without racing lock acquisition when the app launches concurrently.
Future<Isar> openKairoIsar() async {
  final existing = Isar.getInstance();
  if (existing != null && existing.isOpen) {
    return existing;
  }

  final dir = await getApplicationDocumentsDirectory();
  Object? lastError;
  for (int attempt = 0; attempt < 3; attempt++) {
    final concurrent = Isar.getInstance();
    if (concurrent != null && concurrent.isOpen) {
      return concurrent;
    }
    try {
      return await Isar.open(
        kairoIsarSchemas,
        directory: dir.path,
        name: Isar.defaultName,
      );
    } catch (e) {
      lastError = e;
      await Future<void>.delayed(Duration(milliseconds: 120 * (attempt + 1)));
    }
  }

  final fallback = Isar.getInstance();
  if (fallback != null && fallback.isOpen) {
    return fallback;
  }
  throw lastError ?? StateError('Failed to open Kairo Isar database');
}
