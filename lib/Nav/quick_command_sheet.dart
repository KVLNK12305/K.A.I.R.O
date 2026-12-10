import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/models/account.dart';
import '../core/models/commitment.dart';
import '../core/models/financial_event.dart';
import '../core/models/sleep_log.dart';
import '../core/models/task.dart';
import '../core/services/daily_plan_service.dart';
import '../core/services/financial_ledger_service.dart';
import '../core/services/focus_timer_service.dart';
import '../core/services/ledger_service.dart';
import '../core/services/order_service.dart';
import '../core/services/sleep_intelligence_service.dart';
import '../core/services/time_audit_service.dart';
import '../core/services/wellbeing_service.dart';
import '../core/theme/kairo_design_system.dart';
import '../features/needs/needs_page.dart';
import '../features/profile/profile_page.dart';
import '../features/projects/projects_page.dart';
import '../features/today/widgets/daily_shloka_modal.dart';
import '../features/wardrobe/wardrobe_page.dart';
import '../features/workout/workout_page.dart';
import '../main.dart';
import 'smooth_page_route.dart';

class _CommandItem {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String group;
  final Future<void> Function(BuildContext rootContext, WidgetRef ref) onRun;

  const _CommandItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.group,
    required this.onRun,
  });
}

/// cmdk-inspired quick command and fast-capture palette.
/// Lets the user log expenses, tasks, focus blocks, sleep, or jump anywhere in 2 taps.
class QuickCommandSheet {
  static Future<void> show(
    BuildContext context, {
    required WidgetRef ref,
    ValueChanged<int>? onSwitchTab,
  }) async {
    final searchCtrl = TextEditingController();

    final items = <_CommandItem>[
      _CommandItem(
        id: 'commitment',
        title: 'Make a Commitment',
        subtitle: 'Lock in a bold 7–90 day goal & deadline',
        icon: Icons.flag_outlined,
        accent: KairoTheme.success,
        group: 'QUICK CAPTURE',
        onRun: (ctx, r) async {
          await showQuickCommitmentSheet(ctx, r);
        },
      ),
      _CommandItem(
        id: 'expense',
        title: 'Log Expense (₹)',
        subtitle: '2-tap spend capture into your local ledger',
        icon: Icons.currency_rupee_rounded,
        accent: KairoTheme.warning,
        group: 'QUICK CAPTURE',
        onRun: (ctx, r) => showQuickExpenseSheet(ctx, r),
      ),
      _CommandItem(
        id: 'cash',
        title: 'Quick Cash Spend (₹)',
        subtitle: 'Amount → Emoji tag → Deduct from Cash Wallet',
        icon: Icons.payments_outlined,
        accent: KairoTheme.success,
        group: 'QUICK CAPTURE',
        onRun: (ctx, r) => showQuickCashSheet(ctx, r),
      ),
      _CommandItem(
        id: 'task',
        title: 'Add Quick Task',
        subtitle: 'Drop a task directly onto Today',
        icon: Icons.add_task_rounded,
        accent: KairoTheme.recommended,
        group: 'QUICK CAPTURE',
        onRun: (ctx, r) => showQuickTaskSheet(ctx, r),
      ),
      _CommandItem(
        id: 'focus',
        title: 'Start Focus Block',
        subtitle: '25m / 45m / 90m timed deep work with DND',
        icon: Icons.play_circle_outline_rounded,
        accent: KairoTheme.observed,
        group: 'QUICK CAPTURE',
        onRun: (ctx, r) => showQuickFocusSheet(ctx, r),
      ),
      _CommandItem(
        id: 'sleep',
        title: 'Log Sleep',
        subtitle: 'Record hours slept & quality rating',
        icon: Icons.bedtime_outlined,
        accent: KairoTheme.inferred,
        group: 'QUICK CAPTURE',
        onRun: (ctx, r) => showQuickSleepSheet(ctx, r),
      ),
      if (onSwitchTab != null) ...[
        _CommandItem(
          id: 'tab_today',
          title: 'Go to Today',
          subtitle: 'Peaks, open tasks & daily telemetry',
          icon: Icons.adjust_rounded,
          accent: KairoTheme.textSecondary,
          group: 'NAVIGATE',
          onRun: (_, _) async => onSwitchTab(0),
        ),
        _CommandItem(
          id: 'tab_money',
          title: 'Go to Money',
          subtitle: 'Ledger, accounts & CSV / notification sync',
          icon: Icons.account_balance_wallet_outlined,
          accent: KairoTheme.textSecondary,
          group: 'NAVIGATE',
          onRun: (_, _) async => onSwitchTab(2),
        ),
        _CommandItem(
          id: 'tab_work',
          title: 'Go to Work',
          subtitle: 'Commitments, parked ideas & decision log',
          icon: Icons.shield_outlined,
          accent: KairoTheme.textSecondary,
          group: 'NAVIGATE',
          onRun: (_, _) async => onSwitchTab(3),
        ),
      ],
      _CommandItem(
        id: 'needs',
        title: 'Needs Inbox',
        subtitle: 'Triage wants, buys & promote to tasks',
        icon: Icons.inventory_2_outlined,
        accent: KairoTheme.textSecondary,
        group: 'TOOLS',
        onRun: (ctx, r) async {
          await Navigator.push(ctx, SmoothPageRoute(page: const NeedsPage()));
          r.invalidate(openTasksProvider);
        },
      ),
      _CommandItem(
        id: 'workout',
        title: 'Workout Crucible',
        subtitle: 'Log sets, tonnage & progressive overload',
        icon: Icons.fitness_center_rounded,
        accent: KairoTheme.observed,
        group: 'TOOLS',
        onRun: (ctx, _) async {
          await Navigator.push(ctx, SmoothPageRoute(page: const WorkoutPage()));
        },
      ),
      _CommandItem(
        id: 'projects',
        title: 'Projects & DNA',
        subtitle: 'Architecture specs, drift & commits',
        icon: Icons.hub_outlined,
        accent: KairoTheme.textSecondary,
        group: 'TOOLS',
        onRun: (ctx, _) async {
          await Navigator.push(ctx, SmoothPageRoute(page: const ProjectsPage()));
        },
      ),
      _CommandItem(
        id: 'wardrobe',
        title: 'Wardrobe',
        subtitle: 'Rotation & outfit inventory',
        icon: Icons.checkroom_outlined,
        accent: KairoTheme.textSecondary,
        group: 'TOOLS',
        onRun: (ctx, _) async {
          await Navigator.push(ctx, SmoothPageRoute(page: const WardrobePage()));
        },
      ),
      _CommandItem(
        id: 'shloka',
        title: 'Daily Gita Shloka',
        subtitle: 'Read today\'s verse & reflection',
        icon: Icons.auto_stories_rounded,
        accent: KairoTheme.recommended,
        group: 'TOOLS',
        onRun: (ctx, _) => DailyShlokaModal.show(ctx),
      ),
      _CommandItem(
        id: 'profile',
        title: 'Profile & Settings',
        subtitle: 'API keys, permissions, backups & telemetry',
        icon: Icons.person_outline_rounded,
        accent: KairoTheme.textSecondary,
        group: 'TOOLS',
        onRun: (ctx, _) async {
          await Navigator.push(ctx, SmoothPageRoute(page: const ProfilePage()));
        },
      ),
    ];

    final _CommandItem? chosen = await KairoSheet.show<_CommandItem>(
      context: context,
      title: 'Quick Command',
      subtitle: 'Fast capture & navigation without digging through menus.',
      disposeOnClose: [searchCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              final query = searchCtrl.text.trim().toLowerCase();
              final filtered = query.isEmpty
                  ? items
                  : items.where((i) {
                      return i.title.toLowerCase().contains(query) ||
                          i.subtitle.toLowerCase().contains(query) ||
                          i.group.toLowerCase().contains(query);
                    }).toList();

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: searchCtrl,
                    autofocus: true,
                    hint: 'Type to filter (e.g. expense, focus, sleep, workout)...',
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: KairoTheme.md),
                  if (filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: KairoTheme.xl),
                      child: Center(
                        child: Text('No matching commands.', style: KairoTheme.meta),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final item = filtered[idx];
                          return InkWell(
                            borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
                            onTap: () {
                              FocusManager.instance.primaryFocus?.unfocus();
                              Navigator.pop(sheetCtx, item);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: KairoTheme.surfaceElevated,
                                borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
                                border: Border.all(color: KairoTheme.border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      color: item.accent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                                      border: Border.all(color: item.accent.withValues(alpha: 0.35)),
                                    ),
                                    child: Icon(item.icon, size: 15, color: item.accent),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          style: const TextStyle(
                                            color: KairoTheme.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          item.subtitle,
                                          style: KairoTheme.meta,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: KairoTheme.textFaint),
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
        },
      );

    if (chosen != null && context.mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (context.mounted) {
        await chosen.onRun(context, ref);
      }
    }
  }

  static Future<void> showQuickExpenseSheet(BuildContext context, WidgetRef ref) async {
    final amountCtrl = TextEditingController();
    final merchantCtrl = TextEditingController();
    final ledger = ref.read(financialLedgerServiceProvider);
    final accounts = await ledger.getAccounts();
    if (!context.mounted) {
      amountCtrl.dispose();
      merchantCtrl.dispose();
      return;
    }

    String category = 'Food';
    int? accountId = accounts.isNotEmpty ? accounts.first.id : null;
    String? errorText;
    const categories = ['Food', 'Transport', 'Bills', 'Shopping', 'Health', 'General'];

    await KairoSheet.show<void>(
      context: context,
      title: 'Quick Expense',
      subtitle: 'Logs an outflow directly to your local ledger.',
      disposeOnClose: [amountCtrl, merchantCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: amountCtrl,
                    autofocus: true,
                    label: 'AMOUNT',
                    prefixText: '₹ ',
                    hint: '0',
                    errorText: errorText,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(
                      color: KairoTheme.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'monospace',
                    ),
                    onChanged: (_) {
                      if (errorText != null) setModalState(() => errorText = null);
                    },
                  ),
                  const SizedBox(height: KairoTheme.md),
                  const Text('CATEGORY', style: KairoTheme.sectionHeader),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: categories.map((cat) {
                      final selected = category == cat;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) => setModalState(() => category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: KairoTheme.md),
                  KairoTextField(
                    controller: merchantCtrl,
                    label: 'MERCHANT / NOTE (OPTIONAL)',
                    hint: 'e.g. Chai, Uber, Groceries',
                  ),
                  if (accounts.isNotEmpty) ...[
                    const SizedBox(height: KairoTheme.md),
                    const Text('ACCOUNT', style: KairoTheme.sectionHeader),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: accounts.map((acc) {
                        final selected = accountId == acc.id;
                        return ChoiceChip(
                          label: Text(acc.name),
                          selected: selected,
                          onSelected: (_) => setModalState(() => accountId = acc.id),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: KairoTheme.xl),
                  KairoButton(
                    text: 'SAVE EXPENSE',
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      final amount = double.tryParse(amountCtrl.text.trim());
                      if (amount == null || amount <= 0) {
                        setModalState(() => errorText = 'Enter an amount greater than 0');
                        return;
                      }
                      await ledger.logTransaction(
                        amount: amount,
                        type: FinancialEventType.outflow,
                        category: category,
                        merchantOrEntity: merchantCtrl.text.trim(),
                        sourceAccountId: accountId,
                      );
                      _invalidateFinanceProviders(ref);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      if (context.mounted) {
                        KairoToast.show(
                          context,
                          'Logged ₹${amount.toStringAsFixed(0)} ($category)',
                          type: KairoStatusType.success,
                        );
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

  static void _invalidateFinanceProviders(WidgetRef ref) {
    ref.invalidate(financialOverviewProvider);
    ref.invalidate(recentFinancialEventsProvider);
    ref.invalidate(availableMonthsProvider);
    ref.invalidate(accountsProvider);
    ref.invalidate(cashWalletProvider);
    ref.invalidate(upiLiteWalletProvider);
    ref.invalidate(needsReviewEventsProvider);
    ref.invalidate(financeAnalyticsProvider);
    final now = DateTime.now();
    ref.invalidate(monthlySummaryProvider(DateTime(now.year, now.month)));
    ref.invalidate(monthlySummaryProvider(ref.read(selectedMonthProvider)));
  }

  static Future<void> showQuickCashSheet(BuildContext context, WidgetRef ref) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ledger = ref.read(financialLedgerServiceProvider);
    final wallet = await ledger.getOrCreateCashWallet();
    if (!context.mounted) {
      amountCtrl.dispose();
      noteCtrl.dispose();
      return;
    }

    const cashTags = [
      (tagId: 'Food', emoji: '🍔'),
      (tagId: 'Chai', emoji: '☕'),
      (tagId: 'Transport', emoji: '🚕'),
      (tagId: 'Groceries', emoji: '🛒'),
      (tagId: 'Split', emoji: '💸'),
      (tagId: 'Bills', emoji: '🧾'),
    ];
    var selectedTag = cashTags.first;
    String? errorText;

    await KairoSheet.show<void>(
      context: context,
      title: 'Quick Cash Spend',
      subtitle:
          'Deducts directly from Physical Cash Wallet (₹${wallet.currentBalance.toStringAsFixed(0)}).',
      disposeOnClose: [amountCtrl, noteCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: amountCtrl,
                    autofocus: true,
                    label: 'CASH AMOUNT',
                    prefixText: '₹ ',
                    hint: '0',
                    errorText: errorText,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(
                      color: KairoTheme.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'monospace',
                    ),
                    onChanged: (_) {
                      if (errorText != null) setModalState(() => errorText = null);
                    },
                  ),
                  const SizedBox(height: KairoTheme.md),
                  const Text('EMOJI TAG', style: KairoTheme.sectionHeader),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: cashTags.map((tag) {
                      final isSelected = selectedTag.tagId == tag.tagId;
                      return ChoiceChip(
                        label: Text('${tag.emoji} ${tag.tagId}'),
                        selected: isSelected,
                        onSelected: (_) => setModalState(() => selectedTag = tag),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: KairoTheme.md),
                  KairoTextField(
                    controller: noteCtrl,
                    label: 'NOTE (OPTIONAL)',
                    hint: 'e.g. Tapri chai, Auto rickshaw',
                  ),
                  const SizedBox(height: KairoTheme.xl),
                  KairoButton(
                    text: 'SAVE ${selectedTag.emoji} ${selectedTag.tagId.toUpperCase()}',
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      final amount = double.tryParse(amountCtrl.text.trim());
                      if (amount == null || amount <= 0) {
                        setModalState(() => errorText = 'Enter an amount greater than 0');
                        return;
                      }
                      await ledger.logQuickCashSpend(
                        amount: amount,
                        tagId: selectedTag.tagId,
                        emoji: selectedTag.emoji,
                        note: noteCtrl.text,
                      );
                      _invalidateFinanceProviders(ref);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      if (context.mounted) {
                        KairoToast.show(
                          context,
                          '${selectedTag.emoji} ₹${amount.toStringAsFixed(0)} deducted from Cash Wallet',
                          type: KairoStatusType.success,
                        );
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

  static Future<void> showReconcileCashSheet(
    BuildContext context,
    WidgetRef ref,
    Account wallet, {
    bool isUpiLite = false,
  }) async {
    final balanceCtrl = TextEditingController(
      text: wallet.currentBalance.toStringAsFixed(0),
    );
    final ledger = ref.read(financialLedgerServiceProvider);
    String? errorText;
    final sheetTitle = isUpiLite ? 'Reconcile UPI Lite Balance' : 'Reconcile Cash Balance';
    final balanceLabel = isUpiLite ? 'ACTUAL UPI LITE BALANCE' : 'ACTUAL POCKET CASH';
    final emptyPrompt = isUpiLite
        ? 'Enter actual UPI Lite balance shown in GPay/Paytm/PhonePe.'
        : 'Enter actual counted cash in wallet/pocket.';
    final shortageLabel = isUpiLite
        ? 'unlogged UPI Lite spend (⚡ UPI Lite Adjustment)'
        : 'unlogged cash spend (🪙 Cash Adjustment)';
    final surplusLabel = isUpiLite
        ? 'extra UPI Lite balance (⚡ UPI Lite Top-Up)'
        : 'extra cash inflow (🪙 Cash In)';

    await KairoSheet.show<void>(
      context: context,
      title: sheetTitle,
      subtitle:
          'Adjust unlogged spends in one step (Recorded: ₹${wallet.currentBalance.toStringAsFixed(0)}).',
      disposeOnClose: [balanceCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              final parsed = double.tryParse(balanceCtrl.text.trim());
              final deltaPreview = parsed != null
                  ? FinancialLedgerService.computeCashReconciliationDelta(
                      wallet.currentBalance,
                      parsed,
                    )
                  : null;

              String previewText = emptyPrompt;
              Color previewColor = KairoTheme.textMuted;
              if (deltaPreview != null) {
                if (deltaPreview.isBalanced) {
                  previewText = 'Matches ledger exactly. Timestamp will be refreshed.';
                  previewColor = KairoTheme.success;
                } else if (deltaPreview.delta < 0) {
                  previewText =
                      'Logs ₹${deltaPreview.absoluteAdjustment.toStringAsFixed(0)} $shortageLabel.';
                  previewColor = KairoTheme.warning;
                } else {
                  previewText =
                      'Logs ₹${deltaPreview.absoluteAdjustment.toStringAsFixed(0)} $surplusLabel.';
                  previewColor = KairoTheme.observed;
                }
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: balanceCtrl,
                    autofocus: true,
                    label: balanceLabel,
                    prefixText: '₹ ',
                    hint: '0',
                    errorText: errorText,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(
                      color: KairoTheme.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'monospace',
                    ),
                    onChanged: (_) => setModalState(() => errorText = null),
                  ),
                  const SizedBox(height: KairoTheme.sm),
                  Text(
                    previewText,
                    style: TextStyle(
                      color: previewColor,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: KairoTheme.xl),
                  KairoButton(
                    text: isUpiLite ? 'RECONCILE UPI LITE' : 'RECONCILE CASH BALANCE',
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      final actual = double.tryParse(balanceCtrl.text.trim());
                      if (actual == null || actual < 0) {
                        setModalState(() => errorText = 'Enter a non-negative balance');
                        return;
                      }
                      if (isUpiLite) {
                        await ledger.reconcileUpiLiteBalance(actualBalance: actual);
                      } else {
                        await ledger.reconcileCashBalance(actualBalance: actual);
                      }
                      _invalidateFinanceProviders(ref);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      if (context.mounted) {
                        KairoToast.show(
                          context,
                          '${isUpiLite ? "UPI Lite" : "Cash Wallet"} reconciled to ₹${actual.toStringAsFixed(0)}',
                          type: KairoStatusType.success,
                        );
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

  static Future<void> showQuickTaskSheet(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    EnergySlot slot = EnergySlot.unassigned;
    String? errorText;

    await KairoSheet.show<void>(
      context: context,
      title: 'Add Task',
      subtitle: 'Shows up immediately in Today\'s open tasks.',
      disposeOnClose: [titleCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: titleCtrl,
                    autofocus: true,
                    label: 'TASK',
                    hint: 'e.g. Pay electricity bill',
                    errorText: errorText,
                    onChanged: (_) {
                      if (errorText != null) setModalState(() => errorText = null);
                    },
                  ),
                  const SizedBox(height: KairoTheme.md),
                  const Text('ENERGY SLOT', style: KairoTheme.sectionHeader),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: const [
                      (EnergySlot.unassigned, 'Anytime'),
                      (EnergySlot.peak1, 'Peak 1'),
                      (EnergySlot.peak2, 'Peak 2'),
                      (EnergySlot.recovery, 'Recovery'),
                    ].map((pair) {
                      return ChoiceChip(
                        label: Text(pair.$2),
                        selected: slot == pair.$1,
                        onSelected: (_) => setModalState(() => slot = pair.$1),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: KairoTheme.xl),
                  KairoButton(
                    text: 'ADD TASK',
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      final title = titleCtrl.text.trim();
                      if (title.isEmpty) {
                        setModalState(() => errorText = 'Enter a task title');
                        return;
                      }
                      final task = Task(title, 'Personal')..energySlot = slot;
                      await isar.writeTxn(() async {
                        await isar.tasks.put(task);
                      });
                      ref.invalidate(openTasksProvider);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      if (context.mounted) {
                        KairoToast.show(context, 'Added: $title', type: KairoStatusType.success);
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

  static Future<void> showQuickFocusSheet(BuildContext context, WidgetRef ref) async {
    final currentFocus = ref.read(focusTimerProvider);
    if (currentFocus.isRunning) {
      KairoToast.show(
        context,
        'A focus session is already active. End or pause it first.',
        type: KairoStatusType.recommended,
      );
      return;
    }

    final titleCtrl = TextEditingController();
    int selectedMinutes = 45;

    await KairoSheet.show<void>(
      context: context,
      title: 'Start Focus Block',
      subtitle: 'Single-session timer with distraction & DND support.',
      disposeOnClose: [titleCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: titleCtrl,
                    autofocus: true,
                    label: 'WHAT ARE YOU WORKING ON? (OPTIONAL)',
                    hint: 'Deep Work Block',
                  ),
                  const SizedBox(height: KairoTheme.md),
                  const Text('DURATION', style: KairoTheme.sectionHeader),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [25, 45, 60, 90].map((m) {
                      return ChoiceChip(
                        label: Text('${m}m'),
                        selected: selectedMinutes == m,
                        onSelected: (_) => setModalState(() => selectedMinutes = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: KairoTheme.xl),
                  KairoButton(
                    text: 'START ${selectedMinutes}M FOCUS',
                    icon: Icons.play_arrow_rounded,
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      final hasDnd = await WellbeingService.checkDndPermission();
                      final title = titleCtrl.text.trim().isEmpty ? 'Deep Work Block' : titleCtrl.text.trim();
                      ref.read(focusTimerProvider.notifier).startSession(
                            title,
                            durationMinutes: selectedMinutes,
                          );
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      if (context.mounted) {
                        KairoToast.show(
                          context,
                          hasDnd ? 'Focus started (DND on) • $title' : 'Focus started • $title',
                          type: KairoStatusType.observed,
                        );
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

  static Future<void> showQuickSleepSheet(BuildContext context, WidgetRef ref, {SleepLog? existing}) async {
    final baseline = await TimeAuditService().getSleepBaseline();
    final log = existing ?? await SleepIntelligenceService(isar).getTodayLog();
    if (!context.mounted) return;

    double hours = log?.hoursSlept ?? baseline;
    int quality = log?.qualityRating ?? 3;

    await KairoSheet.show<void>(
      context: context,
      title: 'Log Sleep',
      subtitle: 'Updates today\'s readiness and 168h ledger.',
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('HOURS SLEPT', style: KairoTheme.sectionHeader),
                    Text(
                      '${hours.toStringAsFixed(1)}h',
                      style: KairoTheme.monoNumber.copyWith(color: KairoTheme.inferred),
                    ),
                  ],
                ),
                Slider(
                  value: hours.clamp(3.0, 12.0),
                  min: 3.0,
                  max: 12.0,
                  divisions: 18,
                  activeColor: KairoTheme.inferred,
                  inactiveColor: KairoTheme.border,
                  onChanged: (v) => setModalState(() => hours = v),
                ),
                const SizedBox(height: KairoTheme.sm),
                const Text('QUALITY (1–5)', style: KairoTheme.sectionHeader),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (int q = 1; q <= 5; q++)
                      Padding(
                        padding: const EdgeInsets.only(right: KairoTheme.sm),
                        child: ChoiceChip(
                          label: Text('$q'),
                          selected: quality == q,
                          onSelected: (_) => setModalState(() => quality = q),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: KairoTheme.xl),
                KairoButton(
                  text: 'SAVE SLEEP LOG',
                  isPrimary: true,
                  isFullWidth: true,
                  onPressed: () async {
                    await SleepIntelligenceService(isar).logSleep(
                      date: DateTime.now(),
                      hours: hours,
                      quality: quality,
                    );
                    ref.invalidate(todaySleepLogProvider);
                    ref.invalidate(weeklyLedgerProvider);
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    if (context.mounted) {
                      KairoToast.show(
                        context,
                        'Sleep logged: ${hours.toStringAsFixed(1)}h (Quality $quality/5)',
                        type: KairoStatusType.success,
                      );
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

  static Future<bool> showQuickCommitmentSheet(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final whyCtrl = TextEditingController();
    final outcomeCtrl = TextEditingController();
    int? presetDays = 30;
    DateTime deadline = DateTime.now().add(const Duration(days: 30));
    bool showDetails = false;
    String? errorText;
    bool saved = false;

    await KairoSheet.show<void>(
      context: context,
      title: 'Make a Commitment',
      subtitle: 'Pick one goal you refuse to drift on. Details are optional.',
      disposeOnClose: [titleCtrl, whyCtrl, outcomeCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: titleCtrl,
                    autofocus: true,
                    label: 'WHAT ARE YOU COMMITTING TO?',
                    hint: 'e.g. Solve 150 DSA problems, Ship Capstone MVP',
                    errorText: errorText,
                    onChanged: (_) {
                      if (errorText != null) setModalState(() => errorText = null);
                    },
                  ),
                  const SizedBox(height: KairoTheme.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('DEADLINE', style: KairoTheme.sectionHeader),
                      Text(
                        DateFormat('MMM d, yyyy').format(deadline),
                        style: const TextStyle(
                          color: KairoTheme.recommended,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final days in [7, 14, 30, 60])
                        ChoiceChip(
                          label: Text('${days}d'),
                          selected: presetDays == days,
                          onSelected: (_) {
                            setModalState(() {
                              presetDays = days;
                              deadline = DateTime.now().add(Duration(days: days));
                            });
                          },
                        ),
                      ActionChip(
                        label: const Text('Pick date'),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: modalCtx,
                            initialDate: deadline,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null) {
                            setModalState(() {
                              presetDays = null;
                              deadline = picked;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: KairoTheme.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setModalState(() => showDetails = !showDetails),
                      icon: Icon(
                        showDetails ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 16,
                      ),
                      label: Text(showDetails ? 'HIDE WHY & MILESTONE' : 'ADD WHY & MILESTONE (OPTIONAL)'),
                    ),
                  ),
                  if (showDetails) ...[
                    KairoTextField(
                      controller: whyCtrl,
                      label: 'WHY IT MATTERS',
                      hint: 'What changes if you finish this?',
                    ),
                    const SizedBox(height: KairoTheme.sm),
                    KairoTextField(
                      controller: outcomeCtrl,
                      label: 'HOW YOU KNOW IT IS DONE',
                      hint: 'e.g. Demo live + repo pushed',
                    ),
                  ],
                  const SizedBox(height: KairoTheme.lg),
                  KairoButton(
                    text: 'LOCK IN COMMITMENT',
                    icon: Icons.flag_rounded,
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      final title = titleCtrl.text.trim();
                      if (title.isEmpty) {
                        setModalState(() => errorText = 'Name your commitment first');
                        return;
                      }
                      final commitment = Commitment()
                        ..title = title
                        ..whyItMatters = whyCtrl.text.trim()
                        ..desiredOutcome = outcomeCtrl.text.trim()
                        ..targetDeadline = deadline
                        ..status = CommitmentStatus.active;

                      await isar.writeTxn(() async {
                        await isar.commitments.put(commitment);
                      });

                      ref.invalidate(activeCommitmentsProvider);
                      ref.invalidate(orderDiagnosticsProvider);
                      saved = true;
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      if (context.mounted) {
                        KairoToast.show(
                          context,
                          'Commitment locked in: $title',
                          type: KairoStatusType.success,
                        );
                      }
                    },
                  ),
                ],
              );
            },
          );
        },
      );
    return saved;
  }
}
