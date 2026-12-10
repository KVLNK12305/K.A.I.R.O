import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/kairo_design_system.dart';
import '../../core/models/commitment.dart';
import '../../core/models/idea.dart';
import '../../core/models/decision_log.dart';
import '../../core/services/order_service.dart';
import '../../Nav/quick_command_sheet.dart';
import '../../main.dart';
import 'package:isar/isar.dart';

class OrderPage extends ConsumerStatefulWidget {
  const OrderPage({super.key});

  @override
  ConsumerState<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends ConsumerState<OrderPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showNewCommitmentModal(BuildContext context) async {
    final saved = await QuickCommandSheet.showQuickCommitmentSheet(context, ref);
    if (saved && mounted) {
      setState(() {});
    }
  }

  void _showParkIdeaModal(BuildContext context) {
    final titleCtrl = TextEditingController();
    final reasonCtrl = TextEditingController(text: "No active commitment requires this yet.");

    showModalBottomSheet(
      context: context,
      backgroundColor: KairoTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
        side: BorderSide(color: KairoTheme.border, width: 1),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: KairoTheme.xl,
            right: KairoTheme.xl,
            top: KairoTheme.xl,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + KairoTheme.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "PARK SPECULATIVE IDEA",
                    style: TextStyle(
                      color: KairoTheme.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'monospace',
                      letterSpacing: 1.2,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: KairoTheme.textMuted, size: 18),
                    onPressed: () => Navigator.pop(ctx),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: KairoTheme.xs),
              const Text(
                "Prevent attention drift: Park this concept until WIP limit frees up.",
                style: TextStyle(color: KairoTheme.textSecondary, fontSize: 11),
              ),
              const SizedBox(height: KairoTheme.md),
              TextField(
                controller: titleCtrl,
                style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: "IDEA / FEATURE CONCEPT",
                  labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                  hintText: "e.g. Offline sync via Bluetooth Mesh",
                  hintStyle: const TextStyle(color: KairoTheme.textFaint),
                  filled: true,
                  fillColor: KairoTheme.surfaceElevated,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                    borderSide: const BorderSide(color: KairoTheme.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                    borderSide: const BorderSide(color: KairoTheme.border),
                  ),
                ),
              ),
              const SizedBox(height: KairoTheme.sm),
              TextField(
                controller: reasonCtrl,
                style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: "PARKING REASON",
                  labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                  filled: true,
                  fillColor: KairoTheme.surfaceElevated,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                    borderSide: const BorderSide(color: KairoTheme.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                    borderSide: const BorderSide(color: KairoTheme.border),
                  ),
                ),
              ),
              const SizedBox(height: KairoTheme.lg),
              KairoButton(
                text: "PARK IN LOT",
                isPrimary: true,
                isFullWidth: true,
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  await ref.read(orderServiceProvider).parkIdea(
                    title: titleCtrl.text.trim(),
                    reason: reasonCtrl.text.trim(),
                  );
                  ref.invalidate(orderDiagnosticsProvider);
                  setState(() {});
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final diagAsync = ref.watch(orderDiagnosticsProvider);

    return Scaffold(
      backgroundColor: KairoTheme.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: KairoTheme.textPrimary,
          backgroundColor: KairoTheme.surfaceElevated,
          onRefresh: () async {
            ref.invalidate(orderDiagnosticsProvider);
            setState(() {});
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Clean Header
              Padding(
                padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.xl, KairoTheme.xl, KairoTheme.sm),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "YOUR NORTH STAR",
                            style: TextStyle(
                              color: KairoTheme.textMuted,
                              fontSize: 10,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 4),
                          Text(
                            "Commitments",
                            style: TextStyle(
                              color: KairoTheme.textPrimary,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: KairoTheme.sm),
                    KairoButton(
                      text: "COMMIT",
                      icon: Icons.add,
                      isPrimary: true,
                      onPressed: () => _showNewCommitmentModal(context),
                    ),
                  ],
                ),
              ),

              // Quiet Status Bar
              diagAsync.when(
                data: (diag) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl, vertical: KairoTheme.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${diag.openCommitmentsCount} active · ${diag.activeProjectsCount} projects · ${diag.parkedIdeasCount} parked ideas",
                        style: KairoTheme.meta,
                      ),
                      if (diag.isFragmented) ...[
                        const SizedBox(height: 6),
                        const Text(
                          "Tip: Keeping active projects ≤ 3 helps you finish faster.",
                          style: TextStyle(color: KairoTheme.recommended, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                ),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),

              // Tab Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl, vertical: KairoTheme.xs),
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: KairoTheme.textPrimary,
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelColor: KairoTheme.textPrimary,
                  unselectedLabelColor: KairoTheme.textMuted,
                  labelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.1, fontFamily: 'monospace'),
                  tabs: const [
                    Tab(text: "COMMITMENTS"),
                    Tab(text: "PARKING LOT"),
                    Tab(text: "DECISION LOGS"),
                  ],
                ),
              ),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildCommitmentsTab(),
                    _buildParkingLotTab(),
                    _buildDecisionLogsTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommitmentsTab() {
    return FutureBuilder<List<Commitment>>(
      future: isar.commitments.where().sortByTargetDeadline().findAll(),
      builder: (ctx, snap) {
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return Center(
            child: KairoEmptyState(
              title: "NO ACTIVE COMMITMENTS",
              description: "Pick one bold goal for the next 7–30 days and lock it in.",
              action: KairoButton(
                text: "MAKE A COMMITMENT",
                onPressed: () => _showNewCommitmentModal(context),
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.sm, KairoTheme.xl, 100),
          itemCount: list.length,
          itemBuilder: (context, index) {
            final c = list[index];
            final daysLeft = c.targetDeadline.difference(DateTime.now()).inDays;
            final isCompleted = c.status == CommitmentStatus.completed;

            return Padding(
              padding: const EdgeInsets.only(bottom: KairoTheme.sm),
              child: KairoCard(
                borderColor: isCompleted ? KairoTheme.success.withValues(alpha: 0.3) : KairoTheme.border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            c.title,
                            style: TextStyle(
                              color: isCompleted ? KairoTheme.textMuted : KairoTheme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              decoration: isCompleted ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                        KairoStatus(
                          label: isCompleted ? "COMPLETED" : (daysLeft < 0 ? "OVERDUE" : "$daysLeft D LEFT"),
                          type: isCompleted
                              ? KairoStatusType.success
                              : (daysLeft < 7 ? KairoStatusType.warning : KairoStatusType.observed),
                        ),
                      ],
                    ),
                    if (c.whyItMatters.isNotEmpty) ...[
                      const SizedBox(height: KairoTheme.xs),
                      Text(c.whyItMatters, style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 11)),
                    ],
                    if (c.desiredOutcome.isNotEmpty) ...[
                      const SizedBox(height: KairoTheme.xs),
                      Row(
                        children: [
                          const Text("OUTCOME: ", style: TextStyle(color: KairoTheme.success, fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
                          Expanded(
                            child: Text(
                              c.desiredOutcome,
                              style: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (!isCompleted) ...[
                      const SizedBox(height: KairoTheme.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: () async {
                              c.status = CommitmentStatus.completed;
                              c.completedAt = DateTime.now();
                              await isar.writeTxn(() async {
                                await isar.commitments.put(c);
                              });
                              ref.invalidate(activeCommitmentsProvider);
                              ref.invalidate(orderDiagnosticsProvider);
                              if (context.mounted) {
                                KairoToast.show(context, "Completed: ${c.title}", type: KairoStatusType.success);
                              }
                              setState(() {});
                            },
                            child: const Text(
                              "MARK COMPLETE",
                              style: TextStyle(
                                color: KairoTheme.success,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'monospace',
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildParkingLotTab() {
    return FutureBuilder<List<Idea>>(
      future: isar.ideas.filter().statusEqualTo('Parked').sortByCreatedAtDesc().findAll(),
      builder: (ctx, snap) {
        final ideas = snap.data ?? [];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.sm, KairoTheme.xl, KairoTheme.sm),
              child: KairoButton(
                text: "PARK A SPECULATIVE IDEA",
                icon: Icons.archive_outlined,
                isPrimary: false,
                isFullWidth: true,
                onPressed: () => _showParkIdeaModal(context),
              ),
            ),
            Expanded(
              child: ideas.isEmpty
                  ? const Center(
                      child: KairoEmptyState(
                        title: "PARKING LOT EMPTY",
                        description: "Speculative ideas are safely parked here so active work remains unfragmented.",
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(KairoTheme.xl, 0, KairoTheme.xl, 100),
                      itemCount: ideas.length,
                      itemBuilder: (context, index) {
                        final idea = ideas[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: KairoTheme.sm),
                          child: KairoCard(
                            padding: const EdgeInsets.all(KairoTheme.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  idea.title,
                                  style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: KairoTheme.xs),
                                Text(
                                  "Reason: ${idea.parkingReason}",
                                  style: const TextStyle(color: KairoTheme.textMuted, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  InputDecoration _decisionFieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
      hintText: hint,
      hintStyle: const TextStyle(color: KairoTheme.textFaint),
      filled: true,
      fillColor: KairoTheme.surfaceElevated,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
        borderSide: const BorderSide(color: KairoTheme.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
        borderSide: const BorderSide(color: KairoTheme.border),
      ),
    );
  }

  Widget _sheetHeader(BuildContext ctx, String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: KairoTheme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'monospace',
                  letterSpacing: 1.2,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: KairoTheme.textMuted, size: 18),
              onPressed: () => Navigator.pop(ctx),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        const SizedBox(height: KairoTheme.xs),
        Text(subtitle, style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 11)),
        const SizedBox(height: KairoTheme.md),
      ],
    );
  }

  void _showLogDecisionModal(BuildContext context) {
    final titleCtrl = TextEditingController();
    final contextCtrl = TextEditingController();
    final outcomeCtrl = TextEditingController();
    double confidence = 6;
    int reviewInDays = 30;

    showModalBottomSheet(
      context: context,
      backgroundColor: KairoTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
        side: BorderSide(color: KairoTheme.border, width: 1),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: KairoTheme.xl,
                right: KairoTheme.xl,
                top: KairoTheme.xl,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + KairoTheme.xl,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sheetHeader(ctx, "LOG A DECISION", "Write down your prediction now so you can check it against what actually happens."),
                    TextField(
                      controller: titleCtrl,
                      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                      decoration: _decisionFieldDecoration("DECISION", hint: "e.g. Move KlaudTrace to a monorepo"),
                    ),
                    const SizedBox(height: KairoTheme.sm),
                    TextField(
                      controller: contextCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                      decoration: _decisionFieldDecoration("CONTEXT (OPTIONAL)", hint: "Why now? What constraints apply?"),
                    ),
                    const SizedBox(height: KairoTheme.sm),
                    TextField(
                      controller: outcomeCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                      decoration: _decisionFieldDecoration("EXPECTED OUTCOME", hint: "What do you predict will happen?"),
                    ),
                    const SizedBox(height: KairoTheme.md),
                    Text(
                      "CONFIDENCE: ${confidence.round()}/10",
                      style: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                    ),
                    Slider(
                      value: confidence,
                      min: 1,
                      max: 10,
                      divisions: 9,
                      activeColor: KairoTheme.recommended,
                      onChanged: (v) => setModalState(() => confidence = v),
                    ),
                    const Text(
                      "REVIEW IN",
                      style: TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: KairoTheme.xs),
                    Wrap(
                      spacing: KairoTheme.sm,
                      children: [
                        for (final days in const [7, 30, 90])
                          ChoiceChip(
                            label: Text("$days DAYS"),
                            selected: reviewInDays == days,
                            onSelected: (_) => setModalState(() => reviewInDays = days),
                          ),
                      ],
                    ),
                    const SizedBox(height: KairoTheme.lg),
                    KairoButton(
                      text: "LOG DECISION",
                      isPrimary: true,
                      isFullWidth: true,
                      onPressed: () async {
                        if (titleCtrl.text.trim().isEmpty) return;
                        await ref.read(orderServiceProvider).logDecision(
                              title: titleCtrl.text,
                              context: contextCtrl.text,
                              expectedOutcome: outcomeCtrl.text,
                              confidence: confidence.round(),
                              reviewInDays: reviewInDays,
                            );
                        ref.invalidate(orderDiagnosticsProvider);
                        setState(() {});
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showReviewDecisionModal(BuildContext context, DecisionLog log) {
    final actualCtrl = TextEditingController();
    String verdict = OrderService.decisionVerdicts.first;

    showModalBottomSheet(
      context: context,
      backgroundColor: KairoTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
        side: BorderSide(color: KairoTheme.border, width: 1),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: KairoTheme.xl,
                right: KairoTheme.xl,
                top: KairoTheme.xl,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + KairoTheme.xl,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sheetHeader(
                      ctx,
                      "REVIEW DECISION",
                      log.expectedOutcome.isNotEmpty
                          ? "${log.title}\nYou predicted (${log.confidenceScore}/10): ${log.expectedOutcome}"
                          : log.title,
                    ),
                    TextField(
                      controller: actualCtrl,
                      maxLines: 3,
                      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                      decoration: _decisionFieldDecoration("WHAT ACTUALLY HAPPENED"),
                    ),
                    const SizedBox(height: KairoTheme.md),
                    Wrap(
                      spacing: KairoTheme.sm,
                      runSpacing: KairoTheme.xs,
                      children: [
                        for (final v in OrderService.decisionVerdicts)
                          ChoiceChip(
                            label: Text(v.toUpperCase()),
                            selected: verdict == v,
                            onSelected: (_) => setModalState(() => verdict = v),
                          ),
                      ],
                    ),
                    const SizedBox(height: KairoTheme.lg),
                    KairoButton(
                      text: "CLOSE DECISION",
                      isPrimary: true,
                      isFullWidth: true,
                      onPressed: () async {
                        await ref.read(orderServiceProvider).reviewDecision(
                              log.id,
                              actualOutcome: actualCtrl.text,
                              verdict: verdict,
                            );
                        ref.invalidate(orderDiagnosticsProvider);
                        setState(() {});
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDecisionLogsTab() {
    return FutureBuilder<List<DecisionLog>>(
      future: isar.decisionLogs.where().sortByMadeAtDesc().findAll(),
      builder: (ctx, snap) {
        final logs = snap.data ?? [];
        final now = DateTime.now();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.sm, KairoTheme.xl, KairoTheme.sm),
              child: KairoButton(
                text: "LOG A DECISION",
                icon: Icons.gavel_outlined,
                isPrimary: false,
                isFullWidth: true,
                onPressed: () => _showLogDecisionModal(context),
              ),
            ),
            Expanded(
              child: logs.isEmpty
                  ? const Center(
                      child: KairoEmptyState(
                        title: "NO DECISION LOGS",
                        description: "Record important decisions with a prediction, then compare it with what actually happened.",
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(KairoTheme.xl, 0, KairoTheme.xl, 100),
                      itemCount: logs.length,
                      itemBuilder: (context, index) {
                        final log = logs[index];
                        final isPending = log.verdict == 'Pending';
                        final isDue = isPending && !log.reviewDate.isAfter(now);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: KairoTheme.sm),
                          child: KairoCard(
                            padding: const EdgeInsets.all(KairoTheme.md),
                            onTap: isPending ? () => _showReviewDecisionModal(context, log) : null,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        log.title,
                                        style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    KairoStatus(
                                      label: isDue ? "REVIEW DUE" : log.verdict.toUpperCase(),
                                      type: log.verdict == 'Successful'
                                          ? KairoStatusType.success
                                          : (isDue ? KairoStatusType.warning : KairoStatusType.recommended),
                                    ),
                                  ],
                                ),
                                if (log.expectedOutcome.isNotEmpty) ...[
                                  const SizedBox(height: KairoTheme.xs),
                                  Text("Hypothesis: ${log.expectedOutcome}", style: const TextStyle(color: KairoTheme.textMuted, fontSize: 11)),
                                ],
                                if (log.actualOutcome.isNotEmpty) ...[
                                  const SizedBox(height: KairoTheme.xs),
                                  Text("Actual: ${log.actualOutcome}", style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 11)),
                                ],
                                if (isPending) ...[
                                  const SizedBox(height: KairoTheme.xs),
                                  Text(
                                    "Review ${DateFormat('MMM d').format(log.reviewDate)} • tap to close",
                                    style: const TextStyle(color: KairoTheme.textFaint, fontSize: 10, fontFamily: 'monospace'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
