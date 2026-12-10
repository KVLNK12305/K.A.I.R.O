import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/kairo_design_system.dart';
import '../../core/models/daily_plan.dart';
import '../../core/models/task.dart';
import '../../core/services/focus_timer_service.dart';
import '../../core/services/sleep_intelligence_service.dart';
import '../../core/services/ledger_service.dart';
import '../../core/services/daily_plan_service.dart';
import '../../core/services/financial_ledger_service.dart';
import '../../core/services/order_service.dart';
import '../../core/services/wellbeing_service.dart';
import '../../core/providers/wakatime_provider.dart';
import '../profile/profile_page.dart';
import '../../Nav/quick_command_sheet.dart';
import '../../Nav/smooth_page_route.dart';

class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key});

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage> {
  double _screenTimeHours = 0.0;
  bool _hasUsagePerm = false;
  bool _dndActive = false;
  bool _showDeviceStats = false;

  @override
  void initState() {
    super.initState();
    _loadTelemetry();
  }

  Future<void> _loadTelemetry() async {
    final hasPerm = await WellbeingService.checkUsagePermission();
    if (mounted) setState(() => _hasUsagePerm = hasPerm);
    if (hasPerm) {
      final hours = await WellbeingService.getDailyScreenTime();
      if (mounted) setState(() => _screenTimeHours = hours);
    }
    final dnd = await WellbeingService.checkDndPermission();
    if (mounted) setState(() => _dndActive = dnd);
  }

  Future<void> _showSetPeaksDialog(BuildContext context, DailyPlan? existing) async {
    final p1TitleCtrl = TextEditingController(text: existing?.peak1Title ?? '');
    final p1OutcomeCtrl = TextEditingController(text: existing?.peak1Outcome ?? '');
    final p2TitleCtrl = TextEditingController(text: existing?.peak2Title ?? '');
    final p2OutcomeCtrl = TextEditingController(text: existing?.peak2Outcome ?? '');
    String? p1Error;
    bool showDetails = (existing?.peak1Outcome.isNotEmpty ?? false) ||
        (existing?.peak2Outcome.isNotEmpty ?? false);

    await KairoSheet.show<void>(
      context: context,
      title: "Today's Peaks",
      subtitle: "Pick 1 or 2 things that actually matter today. Outcomes are optional.",
      disposeOnClose: [p1TitleCtrl, p1OutcomeCtrl, p2TitleCtrl, p2OutcomeCtrl],
      builder: (ctx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: p1TitleCtrl,
                    autofocus: true,
                    label: "01 // PRIMARY PEAK (REQUIRED)",
                    hint: "e.g. Ship Expense Quick-Log",
                    errorText: p1Error,
                    onChanged: (_) {
                      if (p1Error != null) setModalState(() => p1Error = null);
                    },
                  ),
                  if (showDetails) ...[
                    const SizedBox(height: KairoTheme.sm),
                    KairoTextField(
                      controller: p1OutcomeCtrl,
                      hint: "Done looks like: e.g. All tests green",
                    ),
                  ],
                  const SizedBox(height: KairoTheme.md),
                  KairoTextField(
                    controller: p2TitleCtrl,
                    label: "02 // SECONDARY PEAK (OPTIONAL)",
                    hint: "Leave blank if you only want 1 Peak today",
                  ),
                  if (showDetails) ...[
                    const SizedBox(height: KairoTheme.sm),
                    KairoTextField(
                      controller: p2OutcomeCtrl,
                      hint: "Done looks like (optional)",
                    ),
                  ],
                  const SizedBox(height: KairoTheme.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setModalState(() => showDetails = !showDetails),
                      icon: Icon(
                        showDetails ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 16,
                      ),
                      label: Text(showDetails ? "HIDE OUTCOME FIELDS" : "ADD VERIFIABLE OUTCOMES"),
                    ),
                  ),
                  const SizedBox(height: KairoTheme.md),
                  KairoButton(
                    text: "LOCK IN TODAY",
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      if (p1TitleCtrl.text.trim().isEmpty) {
                        setModalState(() => p1Error = "Enter at least Peak 01");
                        return;
                      }
                      await ref.read(dailyPlanServiceProvider).setTodayPeaks(
                            peak1Title: p1TitleCtrl.text.trim(),
                            peak1Outcome: p1OutcomeCtrl.text.trim(),
                            peak2Title: p2TitleCtrl.text.trim(),
                            peak2Outcome: p2OutcomeCtrl.text.trim(),
                          );
                      ref.invalidate(todayPlanProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        KairoToast.show(context, "Today's Peaks saved", type: KairoStatusType.success);
                      }
                    },
                  ),
                ],
              );
            },
          );
        },
      );
  }

  Future<void> _startFocusMode({required String peakTitle, required String peakId, required int minutes}) async {
    final timer = ref.read(focusTimerProvider);
    if (timer.isRunning) {
      _showSnack("A focus session is already running. End it first.", type: KairoStatusType.recommended);
      return;
    }
    final hasDnd = await WellbeingService.checkDndPermission();
    ref.read(focusTimerProvider.notifier).startSession(
          peakTitle,
          peakTaskId: peakId,
          durationMinutes: minutes > 0 ? minutes : 90,
        );
    if (hasDnd && mounted) setState(() => _dndActive = true);
    _showSnack(
      hasDnd
          ? "Focus started (DND on) • $peakTitle"
          : "Focus started • $peakTitle (enable DND in Profile if needed)",
      type: KairoStatusType.observed,
    );
  }

  void _showSnack(String message, {KairoStatusType type = KairoStatusType.observed}) {
    if (!mounted) return;
    KairoToast.show(context, message, type: type);
  }

  Future<void> _endFocusSession() async {
    final session = await ref.read(focusTimerProvider.notifier).completeSession();
    if (session != null) {
      ref.invalidate(weeklyLedgerProvider);
      ref.invalidate(todayFocusMinutesProvider);
      _showSnack("Logged ${session.actualDurationMinutes}m of focus • ${session.title}", type: KairoStatusType.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateStr = DateFormat('EEEE, MMM d').format(now).toUpperCase();
    final planAsync = ref.watch(todayPlanProvider);
    final commitmentsAsync = ref.watch(activeCommitmentsProvider);
    final openTasks = ref.watch(openTasksProvider).valueOrNull ?? const <Task>[];
    final focusState = ref.watch(focusTimerProvider);
    final sleepAsync = ref.watch(todaySleepLogProvider);
    final focusMinutesAsync = ref.watch(todayFocusMinutesProvider);
    final financeAsync = ref.watch(financialOverviewProvider);
    final wakatimeAsync = ref.watch(wakatimeProvider);

    return Scaffold(
      backgroundColor: KairoTheme.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: KairoTheme.textPrimary,
          backgroundColor: KairoTheme.surfaceElevated,
          onRefresh: () async {
            ref.invalidate(todayPlanProvider);
            ref.invalidate(activeCommitmentsProvider);
            ref.invalidate(openTasksProvider);
            ref.invalidate(todaySleepLogProvider);
            ref.invalidate(todayFocusMinutesProvider);
            ref.invalidate(financialOverviewProvider);
            ref.invalidate(wakatimeProvider);
            await _loadTelemetry();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              // Clean Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.xl, KairoTheme.xl, KairoTheme.md),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dateStr,
                            style: const TextStyle(
                              color: KairoTheme.textMuted,
                              fontSize: 10,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            "Today",
                            style: TextStyle(
                              color: KairoTheme.textPrimary,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_dndActive)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: KairoTheme.success.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                                border: Border.all(color: KairoTheme.success.withValues(alpha: 0.35)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.do_not_disturb_on_total_silence, color: KairoTheme.success, size: 11),
                                  SizedBox(width: 4),
                                  Text(
                                    "DND",
                                    style: TextStyle(
                                      color: KairoTheme.success,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          IconButton(
                            tooltip: "Profile & Settings",
                            icon: const Icon(Icons.person_outline_rounded, color: KairoTheme.textSecondary, size: 22),
                            onPressed: () {
                              Navigator.push(context, SmoothPageRoute(page: const ProfilePage()));
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // HERO 1: ACTIVE COMMITMENT (North Star)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(KairoTheme.xl, 0, KairoTheme.xl, KairoTheme.md),
                  child: commitmentsAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (commitments) {
                      if (commitments.isEmpty) {
                        return KairoCard(
                          borderColor: KairoTheme.success.withValues(alpha: 0.3),
                          padding: const EdgeInsets.all(KairoTheme.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.flag_outlined, color: KairoTheme.success, size: 15),
                                  const SizedBox(width: 8),
                                  const Text(
                                    "YOUR NORTH STAR",
                                    style: TextStyle(
                                      color: KairoTheme.success,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: 'monospace',
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: KairoTheme.sm),
                              const Text(
                                "Make one clear commitment for the next few weeks so every day moves the needle.",
                                style: TextStyle(color: KairoTheme.textSecondary, fontSize: 13, height: 1.4),
                              ),
                              const SizedBox(height: KairoTheme.md),
                              KairoButton(
                                text: "Make a Commitment",
                                icon: Icons.flag_rounded,
                                isPrimary: true,
                                onPressed: () => QuickCommandSheet.showQuickCommitmentSheet(context, ref),
                              ),
                            ],
                          ),
                        );
                      }

                      final primary = commitments.first;
                      final daysLeft = primary.targetDeadline.difference(DateTime.now()).inDays;
                      return KairoCard(
                        padding: const EdgeInsets.all(KairoTheme.lg),
                        borderColor: KairoTheme.borderActive,
                        onTap: () => QuickCommandSheet.showQuickCommitmentSheet(context, ref),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        "ACTIVE COMMITMENT",
                                        style: TextStyle(
                                          color: KairoTheme.textMuted,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          fontFamily: 'monospace',
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                      if (commitments.length > 1) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          "+${commitments.length - 1} more",
                                          style: const TextStyle(color: KairoTheme.textFaint, fontSize: 10),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    primary.title,
                                    style: const TextStyle(
                                      color: KairoTheme.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: KairoTheme.md),
                            KairoStatus(
                              label: daysLeft < 0 ? "DUE" : "${daysLeft}D LEFT",
                              type: daysLeft < 5 ? KairoStatusType.recommended : KairoStatusType.success,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

              // HERO 2: TODAY'S FOCUS (1 OR 2 PEAKS)
              SliverToBoxAdapter(
                child: planAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(KairoTheme.xl),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: KairoTheme.textMuted)),
                  ),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.all(KairoTheme.xl),
                    child: Text("Error: $err", style: const TextStyle(color: KairoTheme.warning)),
                  ),
                  data: (plan) {
                    final hasPlan = plan != null && (plan.peak1Title.isNotEmpty || plan.peak2Title.isNotEmpty);
                    if (!hasPlan) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
                        child: KairoCard(
                          padding: const EdgeInsets.all(KairoTheme.lg),
                          borderColor: KairoTheme.recommended.withValues(alpha: 0.3),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.bolt_rounded, color: KairoTheme.recommended, size: 16),
                                  SizedBox(width: 8),
                                  Text(
                                    "TODAY'S PRIORITIES",
                                    style: TextStyle(
                                      color: KairoTheme.recommended,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: 'monospace',
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: KairoTheme.sm),
                              const Text(
                                "Pick 1 or 2 wins that will make today count.",
                                style: TextStyle(color: KairoTheme.textSecondary, fontSize: 13, height: 1.4),
                              ),
                              const SizedBox(height: KairoTheme.md),
                              KairoButton(
                                text: "Set Today's Focus",
                                icon: Icons.add_task_rounded,
                                isPrimary: false,
                                onPressed: () => _showSetPeaksDialog(context, plan),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        KairoSectionHeader(
                          title: "TODAY'S FOCUS",
                          padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.xs, KairoTheme.xl, KairoTheme.sm),
                          trailing: GestureDetector(
                            onTap: () => _showSetPeaksDialog(context, plan),
                            child: const Text(
                              "EDIT",
                              style: TextStyle(
                                color: KairoTheme.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'monospace',
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
                          child: Column(
                            children: [
                              if (plan.peak1Title.trim().isNotEmpty)
                                _buildPeakCard(
                                  peakNumber: "01",
                                  title: plan.peak1Title,
                                  outcome: plan.peak1Outcome,
                                  isDone: plan.peak1Completed,
                                  accentColor: KairoTheme.recommended,
                                  onToggle: () async {
                                    await ref.read(dailyPlanServiceProvider).togglePeak(peakNumber: 1);
                                    ref.invalidate(todayPlanProvider);
                                  },
                                  onStartFocus: () => _startFocusMode(
                                    peakTitle: plan.peak1Title,
                                    peakId: 'peak1',
                                    minutes: plan.peak1DurationMinutes,
                                  ),
                                ),
                              if (plan.peak1Title.trim().isNotEmpty && plan.peak2Title.trim().isNotEmpty)
                                const SizedBox(height: KairoTheme.md),
                              if (plan.peak2Title.trim().isNotEmpty)
                                _buildPeakCard(
                                  peakNumber: "02",
                                  title: plan.peak2Title,
                                  outcome: plan.peak2Outcome,
                                  isDone: plan.peak2Completed,
                                  accentColor: KairoTheme.observed,
                                  onToggle: () async {
                                    await ref.read(dailyPlanServiceProvider).togglePeak(peakNumber: 2);
                                    ref.invalidate(todayPlanProvider);
                                  },
                                  onStartFocus: () => _startFocusMode(
                                    peakTitle: plan.peak2Title,
                                    peakId: 'peak2',
                                    minutes: plan.peak2DurationMinutes,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // ACTIVE FOCUS SESSION
              if (focusState.activeSession != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.lg, KairoTheme.xl, 0),
                    child: _buildActiveFocusCard(focusState),
                  ),
                ),

              // OPEN TASKS (with quiet + ADD)
              if (openTasks.isNotEmpty)
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KairoSectionHeader(
                        title: "TASKS (${openTasks.length})",
                        trailing: GestureDetector(
                          onTap: () => QuickCommandSheet.showQuickTaskSheet(context, ref),
                          child: const Text(
                            "+ ADD",
                            style: TextStyle(
                              color: KairoTheme.textMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              fontFamily: 'monospace',
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
                        child: Column(
                          children: [
                            for (final task in openTasks) ...[
                              _buildTaskRow(task),
                              const SizedBox(height: KairoTheme.sm),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // CALM DAILY PULSE STRIP (3 spacious metrics in 1 clean card)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.xl, KairoTheme.xl, 0),
                  child: KairoCard(
                    padding: const EdgeInsets.symmetric(vertical: KairoTheme.lg, horizontal: KairoTheme.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: _PulseCell(
                            label: "FOCUS",
                            color: KairoTheme.observed,
                            onTap: () => QuickCommandSheet.showQuickFocusSheet(context, ref),
                            valueWidget: KairoAnimatedNumber(
                              value: (focusMinutesAsync.valueOrNull ?? 0) / 60.0,
                              formatter: (v) => "${v.toStringAsFixed(1)}h",
                              style: const TextStyle(
                                color: KairoTheme.observed,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                        Container(width: 1, height: 34, color: KairoTheme.border),
                        Expanded(
                          child: _PulseCell(
                            label: "SPEND",
                            color: KairoTheme.warning,
                            onTap: () => QuickCommandSheet.showQuickExpenseSheet(context, ref),
                            valueWidget: KairoAnimatedNumber(
                              value: financeAsync.valueOrNull?.todayBurn ?? 0.0,
                              formatter: (v) => "₹${v.toStringAsFixed(0)}",
                              style: const TextStyle(
                                color: KairoTheme.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                        Container(width: 1, height: 34, color: KairoTheme.border),
                        Expanded(
                          child: _PulseCell(
                            label: "SLEEP",
                            color: KairoTheme.inferred,
                            onTap: () => QuickCommandSheet.showQuickSleepSheet(
                              context,
                              ref,
                              existing: sleepAsync.valueOrNull,
                            ),
                            valueWidget: Text(
                              sleepAsync.valueOrNull != null
                                  ? "${sleepAsync.value!.hoursSlept.toStringAsFixed(1)}h"
                                  : "Log",
                              style: TextStyle(
                                color: sleepAsync.valueOrNull != null ? KairoTheme.inferred : KairoTheme.textMuted,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // OPTIONAL COLLAPSED DEVICE TELEMETRY (hidden by default so Today stays clean)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.md, KairoTheme.xl, 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                        onTap: () => setState(() => _showDeviceStats = !_showDeviceStats),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _showDeviceStats ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                size: 16,
                                color: KairoTheme.textMuted,
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                "DEVICE & IDE STATS",
                                style: TextStyle(
                                  color: KairoTheme.textMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'monospace',
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showDeviceStats) ...[
                        const SizedBox(height: KairoTheme.sm),
                        Row(
                          children: [
                            Expanded(
                              child: KairoCard(
                                padding: const EdgeInsets.all(KairoTheme.md),
                                onTap: _hasUsagePerm
                                    ? null
                                    : () => Navigator.push(context, SmoothPageRoute(page: const ProfilePage())),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("SCREEN TIME", style: KairoTheme.sectionHeader),
                                    const SizedBox(height: 6),
                                    Text(
                                      _hasUsagePerm ? "${_screenTimeHours.toStringAsFixed(1)}h" : "Not granted",
                                      style: const TextStyle(
                                        color: KairoTheme.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: KairoTheme.sm),
                            Expanded(
                              child: KairoCard(
                                padding: const EdgeInsets.all(KairoTheme.md),
                                onTap: wakatimeAsync.hasError
                                    ? () => Navigator.push(context, SmoothPageRoute(page: const ProfilePage()))
                                    : null,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("WAKATIME IDE", style: KairoTheme.sectionHeader),
                                    const SizedBox(height: 6),
                                    Text(
                                      wakatimeAsync.when(
                                        data: (t) => t,
                                        loading: () => "Loading...",
                                        error: (_, _) => "Not connected",
                                      ),
                                      style: TextStyle(
                                        color: wakatimeAsync.hasValue ? KairoTheme.observed : KairoTheme.textMuted,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveFocusCard(FocusTimerState focus) {
    final session = focus.activeSession!;
    final mm = (focus.secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final ss = (focus.secondsRemaining % 60).toString().padLeft(2, '0');
    final totalSeconds = (session.plannedDurationMinutes * 60).clamp(1, 86400);
    final progress = (1.0 - (focus.secondsRemaining / totalSeconds)).clamp(0.0, 1.0);
    final timer = ref.read(focusTimerProvider.notifier);

    return KairoCard(
      borderColor: focus.isPaused
          ? KairoTheme.recommended.withValues(alpha: 0.45)
          : KairoTheme.observed.withValues(alpha: 0.55),
      child: Row(
        children: [
          _FocusPulseRing(
            progress: progress,
            isActive: !focus.isPaused,
          ),
          const SizedBox(width: KairoTheme.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  focus.isPaused ? "FOCUS PAUSED" : "FOCUS ACTIVE",
                  style: TextStyle(
                    color: focus.isPaused ? KairoTheme.recommended : KairoTheme.observed,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  session.title,
                  style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  "$mm:$ss remaining • ${focus.distractionCount} app exits",
                  style: const TextStyle(color: KairoTheme.textMuted, fontSize: 11, fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: focus.isPaused ? "Resume" : "Pause",
            icon: Icon(focus.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded, color: KairoTheme.textSecondary),
            onPressed: () {
              HapticFeedback.selectionClick();
              focus.isPaused ? timer.resumeSession() : timer.pauseSession();
            },
          ),
          IconButton(
            tooltip: "End and log session",
            icon: const Icon(Icons.stop_rounded, color: KairoTheme.textSecondary),
            onPressed: () {
              HapticFeedback.lightImpact();
              _endFocusSession();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTaskRow(Task task) {
    final slotLabel = switch (task.energySlot) {
      EnergySlot.peak1 => "PEAK 1",
      EnergySlot.peak2 => "PEAK 2",
      EnergySlot.recovery => "RECOVERY",
      EnergySlot.unassigned => null,
    };

    return KairoCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: const TextStyle(
                    color: KairoTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (task.category.isNotEmpty || slotLabel != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    [if (slotLabel != null) slotLabel, if (task.category.isNotEmpty) task.category.toUpperCase()].join("  //  "),
                    style: const TextStyle(
                      color: KairoTheme.textMuted,
                      fontSize: 10,
                      fontFamily: 'monospace',
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: "Mark complete",
            icon: const Icon(Icons.radio_button_unchecked_rounded, color: KairoTheme.textMuted, size: 20),
            onPressed: () async {
              HapticFeedback.lightImpact();
              await ref.read(dailyPlanServiceProvider).setTaskCompleted(task.id, true);
              ref.invalidate(openTasksProvider);
              if (!mounted) return;
              KairoToast.show(
                context,
                "Completed: ${task.title}",
                type: KairoStatusType.success,
                actionLabel: "UNDO",
                onAction: () async {
                  await ref.read(dailyPlanServiceProvider).setTaskCompleted(task.id, false);
                  ref.invalidate(openTasksProvider);
                },
              );
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildPeakCard({
    required String peakNumber,
    required String title,
    required String outcome,
    required bool isDone,
    required Color accentColor,
    required VoidCallback onToggle,
    required VoidCallback onStartFocus,
  }) {
    return KairoCard(
      borderColor: isDone ? KairoTheme.border : accentColor.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isDone ? KairoTheme.surfaceElevated : accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                  border: Border.all(color: isDone ? KairoTheme.border : accentColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  peakNumber,
                  style: TextStyle(
                    color: isDone ? KairoTheme.textMuted : accentColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isDone ? KairoTheme.textMuted : KairoTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    decoration: isDone ? TextDecoration.lineThrough : null,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                  child: Icon(
                    isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    key: ValueKey<bool>(isDone),
                    color: isDone ? KairoTheme.success : KairoTheme.textMuted,
                    size: 20,
                  ),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onToggle();
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          if (outcome.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              "TARGET: $outcome",
              style: TextStyle(
                color: isDone ? KairoTheme.textFaint : KairoTheme.textMuted,
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
          ],
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: isDone
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: KairoTheme.md),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onStartFocus();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                              border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.play_arrow_rounded, color: accentColor, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  "START FOCUS (DND)",
                                  style: TextStyle(
                                    color: accentColor,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    fontFamily: 'monospace',
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PulseCell extends StatelessWidget {
  final String label;
  final Color color;
  final Widget valueWidget;
  final VoidCallback onTap;

  const _PulseCell({
    required this.label,
    required this.color,
    required this.valueWidget,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: const TextStyle(
                    color: KairoTheme.textMuted,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: valueWidget,
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusPulseRing extends StatefulWidget {
  final double progress;
  final bool isActive;

  const _FocusPulseRing({
    required this.progress,
    required this.isActive,
  });

  @override
  State<_FocusPulseRing> createState() => _FocusPulseRingState();
}

class _FocusPulseRingState extends State<_FocusPulseRing> with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isActive) {
      _pulseCtrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _FocusPulseRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        _pulseCtrl.repeat(reverse: true);
      } else {
        _pulseCtrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.isActive ? KairoTheme.observed : KairoTheme.recommended;
    return SizedBox(
      width: 38,
      height: 38,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: widget.progress,
            strokeWidth: 2.5,
            backgroundColor: KairoTheme.border,
            valueColor: AlwaysStoppedAnimation<Color>(accent),
          ),
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (context, _) {
              final scale = widget.isActive ? (0.75 + (_pulseCtrl.value * 0.35)) : 0.75;
              final opacity = widget.isActive ? (0.55 + (_pulseCtrl.value * 0.45)) : 0.5;
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: opacity),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
