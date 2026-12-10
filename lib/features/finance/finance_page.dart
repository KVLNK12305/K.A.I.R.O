import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/kairo_design_system.dart';
import '../../core/models/financial_event.dart';
import '../../core/models/account.dart';
import '../../core/services/financial_ledger_service.dart';
import '../../core/services/finance/android_notification_adapter.dart';
import '../../core/services/finance/review_action_handler.dart';
import '../../Nav/quick_command_sheet.dart';
import '../../main.dart' show isar;
import 'widgets/finance_analytics_charts.dart';

class FinancePage extends ConsumerStatefulWidget {
  const FinancePage({super.key});

  @override
  ConsumerState<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends ConsumerState<FinancePage> with WidgetsBindingObserver {
  final NumberFormat _currencyFormat = NumberFormat.currency(symbol: '₹', decimalDigits: 0);
  bool _isObserverGranted = false;
  bool _isObserverConnected = false;
  bool _isCheckingObserver = true;
  bool _isImporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AndroidNotificationAdapter.onPaymentNotificationCaptured = () {
      if (mounted) _refreshAllProviders();
    };
    ReviewActionHandler.onTransactionTagged = () {
      if (mounted) _refreshAllProviders();
    };
    _checkObserverStatus();
    _syncPendingNotifications();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AndroidNotificationAdapter.onPaymentNotificationCaptured = null;
    ReviewActionHandler.onTransactionTagged = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkObserverStatus();
      _syncPendingNotifications();
    }
  }

  Future<void> _syncPendingNotifications() async {
    try {
      await ref.read(financialLedgerServiceProvider).syncAndroidNotifications();
      _refreshAllProviders();
    } catch (_) {}
  }

  Future<void> _checkObserverStatus() async {
    if (!Platform.isAndroid) {
      if (mounted) setState(() => _isCheckingObserver = false);
      return;
    }
    final diags = await AndroidNotificationAdapter.getDiagnostics();
    if (mounted) {
      setState(() {
        _isObserverGranted = diags.isPermissionGranted;
        _isObserverConnected = diags.isConnected;
        _isCheckingObserver = false;
      });
    }
  }

  Future<void> _showObserverDiagnosticsModal(BuildContext context) async {
    final diags = await AndroidNotificationAdapter.getDiagnostics();
    if (!context.mounted) return;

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
            final timeStr = diags.lastConnectedTime != null
                ? DateFormat('MMM d, HH:mm:ss').format(diags.lastConnectedTime!)
                : "NEVER";

            return Padding(
              padding: const EdgeInsets.all(KairoTheme.xl),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "ON-DEVICE INGESTION & PERMISSIONS",
                          style: TextStyle(
                            color: KairoTheme.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'monospace',
                            letterSpacing: 1.1,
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
                    const SizedBox(height: KairoTheme.md),

                    // Diagnostic Metric Badges
                    Container(
                      padding: const EdgeInsets.all(KairoTheme.md),
                      decoration: BoxDecoration(
                        color: KairoTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                        border: Border.all(color: KairoTheme.border),
                      ),
                      child: Column(
                        children: [
                          _buildDiagRow("LISTENER STATUS", diags.stateName, diags.isConnected ? KairoTheme.success : KairoTheme.warning),
                          const SizedBox(height: 6),
                          _buildDiagRow("NOTIFICATION ACCESS", diags.isPermissionGranted ? "GRANTED" : "OFF", diags.isPermissionGranted ? KairoTheme.success : KairoTheme.warning),
                          const SizedBox(height: 6),
                          _buildDiagRow("BANK SMS (RECEIVE_SMS)", diags.isSmsGranted ? "GRANTED" : "OFF", diags.isSmsGranted ? KairoTheme.success : KairoTheme.recommended),
                          const SizedBox(height: 6),
                          _buildDiagRow("BATTERY", diags.isBatteryUnrestricted ? "UNRESTRICTED" : "OPTIMIZED", diags.isBatteryUnrestricted ? KairoTheme.success : KairoTheme.recommended),
                          const SizedBox(height: 6),
                          _buildDiagRow("LAST CONNECTED", timeStr, KairoTheme.textSecondary),
                          const SizedBox(height: 6),
                          _buildDiagRow("EVENTS OBSERVED", "${diags.totalObserved}", KairoTheme.textPrimary),
                          const SizedBox(height: 6),
                          _buildDiagRow("PAYMENTS CAPTURED", "${diags.totalFinancial}", KairoTheme.observed),
                        ],
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Android 15+ Sideloaded APK & Unrestricted Battery Guide
                    Container(
                      padding: const EdgeInsets.all(KairoTheme.md),
                      decoration: BoxDecoration(
                        color: KairoTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                        border: Border.all(color: KairoTheme.borderActive),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "ANDROID 15+ SIDELOAD SETUP",
                            style: TextStyle(
                              color: KairoTheme.recommended,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                              letterSpacing: 1.0,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            "1. Tap APP INFO -> top-right ⋮ menu -> Allow restricted settings.\n"
                            "2. Enable Notification Access (for UPI apps like Navi/GPay) & Grant SMS.\n"
                            "3. Set Battery usage to Unrestricted so background capture isn't killed.",
                            style: TextStyle(color: KairoTheme.textSecondary, fontSize: 11, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Permission & Service Actions
                    Row(
                      children: [
                        Expanded(
                          child: KairoButton(
                            text: "APP INFO",
                            icon: Icons.admin_panel_settings_outlined,
                            isPrimary: false,
                            onPressed: () async {
                              await AndroidNotificationAdapter.openAppInfoSettings();
                            },
                          ),
                        ),
                        const SizedBox(width: KairoTheme.sm),
                        Expanded(
                          child: KairoButton(
                            text: diags.isSmsGranted ? "BATTERY" : "GRANT SMS",
                            icon: diags.isSmsGranted ? Icons.battery_saver_outlined : Icons.sms_outlined,
                            isPrimary: false,
                            onPressed: () async {
                              if (!diags.isSmsGranted) {
                                final ok = await AndroidNotificationAdapter.requestSmsPermission();
                                if (context.mounted) {
                                  KairoToast.show(
                                    context,
                                    ok ? "SMS capture enabled." : "Grant SMS permission in App Info.",
                                    type: ok ? KairoStatusType.success : KairoStatusType.recommended,
                                  );
                                }
                              } else {
                                await AndroidNotificationAdapter.openBatterySettings();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: KairoTheme.sm),
                    Row(
                      children: [
                        Expanded(
                          child: KairoButton(
                            text: "REBIND",
                            icon: Icons.refresh,
                            isPrimary: false,
                            onPressed: () async {
                              final success = await AndroidNotificationAdapter.rebindService();
                              await _checkObserverStatus();
                              if (ctx.mounted) {
                                Navigator.pop(ctx);
                                KairoToast.show(
                                  context,
                                  success ? "Requested Android to rebind notification listener." : "Rebind request sent.",
                                  type: KairoStatusType.observed,
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: KairoTheme.sm),
                        Expanded(
                          child: KairoButton(
                            text: "NOTIF ACCESS",
                            icon: Icons.settings,
                            isPrimary: true,
                            onPressed: () async {
                              await AndroidNotificationAdapter.requestPermission();
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: KairoTheme.sm),
                    KairoButton(
                      text: "OPEN 6M+ SMS HISTORY SYNCER",
                      icon: Icons.sync,
                      isPrimary: false,
                      isFullWidth: true,
                      onPressed: () {
                        Navigator.pop(ctx);
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _showSmsSyncerModal(context);
                        });
                      },
                    ),
                    const SizedBox(height: KairoTheme.md),

                    const Text(
                      "RECENT EVENT AUDIT LOG",
                      style: TextStyle(
                        color: KairoTheme.textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Recent Event Logs
                    SizedBox(
                      height: 150,
                      child: diags.recentLogs.isEmpty
                          ? const Center(
                              child: Text(
                                "No notifications or SMS observed yet.",
                                style: TextStyle(color: KairoTheme.textFaint, fontSize: 11),
                              ),
                            )
                          : ListView.builder(
                              itemCount: diags.recentLogs.length,
                              reverse: true,
                              itemBuilder: (c, idx) {
                                final log = diags.recentLogs[idx];
                                final time = log['timestamp'] is int
                                    ? DateFormat('HH:mm:ss').format(DateTime.fromMillisecondsSinceEpoch(log['timestamp'] as int))
                                    : "";
                                final pkg = (log['packageName'] ?? '').toString();
                                final eventType = (log['eventType'] ?? '').toString();
                                final kw = (log['matchedKeyword'] ?? '').toString();
                                final isFin = log['isFinancial'] == true;

                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3),
                                  child: Text(
                                    "[$time] $pkg • $eventType ${isFin ? '[$kw]' : ''}",
                                    style: TextStyle(
                                      color: isFin ? KairoTheme.success : KairoTheme.textMuted,
                                      fontSize: 9,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                );
                              },
                            ),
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

  Widget _buildDiagRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: KairoTheme.textMuted, fontSize: 9, fontFamily: 'monospace', fontWeight: FontWeight.bold)),
        Text(value, style: TextStyle(color: valueColor, fontSize: 10, fontFamily: 'monospace', fontWeight: FontWeight.w900)),
      ],
    );
  }

  Future<void> _handleCsvImport() async {
    setState(() => _isImporting = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final content = await file.readAsString();
        final ledger = ref.read(financialLedgerServiceProvider);
        final ingestion = await ledger.ingestCsv(content);

        _refreshAllProviders();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: KairoTheme.surfaceElevated,
              content: Text(
                "CSV IMPORT: ${ingestion.resolvedEventsCreated} events recorded, ${ingestion.duplicatesSkipped} duplicates skipped, ${ingestion.ignoredOrFailed} ignored.",
                style: const TextStyle(color: KairoTheme.textPrimary, fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: KairoTheme.surfaceElevated,
            content: Text(
              "CSV Import failed: $e",
              style: const TextStyle(color: KairoTheme.warning, fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _refreshAllProviders() {
    final selectedMonth = ref.read(selectedMonthProvider);
    ref.invalidate(monthlySummaryProvider(selectedMonth));
    ref.invalidate(availableMonthsProvider);
    ref.invalidate(financialOverviewProvider);
    ref.invalidate(recentFinancialEventsProvider);
    ref.invalidate(accountsProvider);
    ref.invalidate(cashWalletProvider);
    ref.invalidate(upiLiteWalletProvider);
    ref.invalidate(needsReviewEventsProvider);
    ref.invalidate(vpaRulesProvider);
    ref.invalidate(financeAnalyticsProvider);
  }

  Future<void> _showSmsSyncerModal(BuildContext context) async {
    int selectedDays = 180; // At least 6 months by default
    final customDaysCtrl = TextEditingController(text: '180');
    bool isSyncing = false;
    SmsSyncReport? lastReport;
    String? errorMsg;

    const presets = [
      (label: '3M (90D)', days: 90),
      (label: '6M (180D)', days: 180),
      (label: '9M (270D)', days: 270),
      (label: '12M (365D)', days: 365),
    ];

    await KairoSheet.show<void>(
      context: context,
      title: 'Mobile SMS Ledger Syncer',
      subtitle:
          'Scrapes bank & UPI SMS locally on-device (default 6 months / 180+ days). OTPs & promos are filtered out and nothing leaves your phone.',
      disposeOnClose: [customDaysCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('LOOKBACK WINDOW', style: KairoTheme.sectionHeader),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((p) {
                      final active = selectedDays == p.days;
                      return ChoiceChip(
                        label: Text(
                          p.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'monospace',
                            color: active ? Colors.black : KairoTheme.textMuted,
                          ),
                        ),
                        selected: active,
                        selectedColor: KairoTheme.textPrimary,
                        backgroundColor: KairoTheme.surfaceElevated,
                        onSelected: isSyncing
                            ? null
                            : (_) {
                                setModalState(() {
                                  selectedDays = p.days;
                                  customDaysCtrl.text = p.days.toString();
                                  errorMsg = null;
                                });
                              },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: KairoTheme.md),
                  KairoTextField(
                    controller: customDaysCtrl,
                    label: 'DAYS TO SCRAPE (RECOMMENDED >= 180)',
                    hint: '180',
                    errorText: errorMsg,
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final parsed = int.tryParse(v.trim());
                      setModalState(() {
                        if (parsed != null && parsed >= 1) {
                          selectedDays = parsed.clamp(1, 730);
                          errorMsg = null;
                        }
                      });
                    },
                  ),
                  if (lastReport != null) ...[
                    const SizedBox(height: KairoTheme.md),
                    Container(
                      padding: const EdgeInsets.all(KairoTheme.md),
                      decoration: BoxDecoration(
                        color: KairoTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                        border: Border.all(
                          color: lastReport!.permissionGranted
                              ? KairoTheme.success.withValues(alpha: 0.4)
                              : KairoTheme.warning.withValues(alpha: 0.5),
                        ),
                      ),
                      child: lastReport!.permissionGranted
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (lastReport!.errorMessage != null) ...[
                                  Text(
                                    "SYNC ERROR: ${lastReport!.errorMessage}",
                                    style: const TextStyle(color: KairoTheme.warning, fontSize: 11),
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                _buildDiagRow(
                                  "SMS SCANNED (${lastReport!.daysBack}D)",
                                  "${lastReport!.scannedMessages}",
                                  KairoTheme.textPrimary,
                                ),
                                const SizedBox(height: 4),
                                _buildDiagRow(
                                  "BANK/UPI MATCHED",
                                  "${lastReport!.matchedFinancialSms}",
                                  KairoTheme.observed,
                                ),
                                const SizedBox(height: 4),
                                _buildDiagRow(
                                  "NEW EVENTS ADDED",
                                  "${lastReport!.newEventsAdded}",
                                  KairoTheme.success,
                                ),
                                const SizedBox(height: 4),
                                _buildDiagRow(
                                  "MERGED / DEDUPED",
                                  "${lastReport!.duplicatesMerged}",
                                  KairoTheme.textSecondary,
                                ),
                                if (lastReport!.oldestTimestamp != null &&
                                    lastReport!.newestTimestamp != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    "RANGE: ${DateFormat('MMM d, yy').format(lastReport!.oldestTimestamp!)} → ${DateFormat('MMM d, yy').format(lastReport!.newestTimestamp!)}",
                                    style: const TextStyle(
                                      color: KairoTheme.textMuted,
                                      fontSize: 9,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "SMS permission was blocked (Android 13–15 Restricted Settings).",
                                  style: TextStyle(color: KairoTheme.warning, fontSize: 11),
                                ),
                                const SizedBox(height: 8),
                                KairoButton(
                                  text: "OPEN APP INFO (ALLOW RESTRICTED SETTINGS)",
                                  isPrimary: false,
                                  isFullWidth: true,
                                  onPressed: () =>
                                      AndroidNotificationAdapter.openAppInfoSettings(),
                                ),
                              ],
                            ),
                    ),
                  ],
                  const SizedBox(height: KairoTheme.xl),
                  KairoButton(
                    text: isSyncing
                        ? "SCRAPING ${selectedDays}D SMS..."
                        : "SCRAPE & SYNC ${selectedDays}D HISTORY",
                    icon: Icons.sync,
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: isSyncing
                        ? null
                        : () async {
                            final parsedDays = int.tryParse(customDaysCtrl.text.trim());
                            if (parsedDays == null || parsedDays < 1 || parsedDays > 730) {
                              setModalState(() => errorMsg = 'Enter days between 1 and 730');
                              return;
                            }
                            setModalState(() {
                              isSyncing = true;
                              selectedDays = parsedDays;
                              errorMsg = null;
                            });
                            final report = await ref
                                .read(financialLedgerServiceProvider)
                                .syncMobileSmsHistory(daysBack: parsedDays);
                            _refreshAllProviders();
                            await _checkObserverStatus();
                            if (modalCtx.mounted) {
                              setModalState(() {
                                isSyncing = false;
                                lastReport = report;
                              });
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

  Future<void> _showOwnAccountModal(BuildContext context, {Account? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final instCtrl = TextEditingController(text: existing?.institution ?? 'Bank');
    final last4Ctrl = TextEditingController(text: existing?.accountLast4 ?? '');
    final vpaCtrl = TextEditingController(text: existing?.vpa ?? '');
    final balCtrl = TextEditingController(
      text: existing != null ? existing.currentBalance.toStringAsFixed(0) : '0',
    );
    AccountType selectedType = existing?.type ?? AccountType.bankSavings;
    String? nameError;

    await KairoSheet.show<void>(
      context: context,
      title: existing == null ? 'Add Own Account' : 'Edit Own Account',
      subtitle: 'Used for self-transfer detection (last 4 digits & VPA) and balances.',
      disposeOnClose: [nameCtrl, instCtrl, last4Ctrl, vpaCtrl, balCtrl],
      builder: (sheetCtx) {
          return StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KairoTextField(
                    controller: nameCtrl,
                    label: 'ACCOUNT LABEL',
                    hint: 'e.g. HDFC Savings',
                    errorText: nameError,
                    onChanged: (_) {
                      if (nameError != null) setModalState(() => nameError = null);
                    },
                  ),
                  const SizedBox(height: KairoTheme.md),
                  Row(
                    children: [
                      Expanded(
                        child: KairoTextField(
                          controller: last4Ctrl,
                          label: 'LAST 4 DIGITS',
                          hint: '1234',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: KairoTheme.md),
                      Expanded(
                        child: KairoTextField(
                          controller: balCtrl,
                          label: 'CURRENT BALANCE',
                          prefixText: '₹ ',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: KairoTheme.md),
                  KairoTextField(
                    controller: vpaCtrl,
                    label: 'OWN VPA / UPI ID (OPTIONAL)',
                    hint: 'e.g. name@okicici',
                  ),
                  const SizedBox(height: KairoTheme.md),
                  KairoTextField(
                    controller: instCtrl,
                    label: 'INSTITUTION',
                    hint: 'e.g. HDFC, ICICI, Cash',
                  ),
                  const SizedBox(height: KairoTheme.md),
                  const Text('ACCOUNT TYPE', style: KairoTheme.sectionHeader),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      AccountType.bankSavings,
                      AccountType.creditCard,
                      AccountType.cash,
                      AccountType.upiLite,
                      AccountType.investmentBroker,
                    ].map((t) {
                      final label = switch (t) {
                        AccountType.bankSavings => 'BANK',
                        AccountType.creditCard => 'CARD',
                        AccountType.cash => 'CASH',
                        AccountType.upiLite => 'UPI LITE',
                        AccountType.investmentBroker => 'BROKER',
                        AccountType.mutualFundFolio => 'FOLIO',
                      };
                      return ChoiceChip(
                        label: Text(label),
                        selected: selectedType == t,
                        onSelected: (_) => setModalState(() => selectedType = t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: KairoTheme.xl),
                  KairoButton(
                    text: existing == null ? 'SAVE ACCOUNT' : 'UPDATE ACCOUNT',
                    isPrimary: true,
                    isFullWidth: true,
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) {
                        setModalState(() => nameError = 'Enter an account label');
                        return;
                      }
                      final parsedBal = double.tryParse(balCtrl.text.trim());
                      await ref.read(financialLedgerServiceProvider).saveOwnAccount(
                            id: existing?.id,
                            name: nameCtrl.text,
                            type: selectedType,
                            institution: instCtrl.text.trim().isEmpty ? 'Bank' : instCtrl.text,
                            accountLast4: last4Ctrl.text,
                            vpa: vpaCtrl.text,
                            currentBalance: parsedBal,
                          );
                      _refreshAllProviders();
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    },
                  ),
                ],
              );
            },
          );
        },
      );
  }

  Future<void> _showLogTransactionModal(BuildContext context, List<Account> accounts) async {
    final amountCtrl = TextEditingController();
    final categoryCtrl = TextEditingController(text: 'General');
    final merchantCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    FinancialEventType selectedType = FinancialEventType.outflow;
    int? selectedSourceId = accounts.isNotEmpty ? accounts.first.id : null;
    int? selectedDestId;
    String? amountError;

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: KairoTheme.surface,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
          side: BorderSide(color: KairoTheme.border, width: 1),
        ),
        builder: (ctx) {
          return KairoSheetControllerScope(
            controllers: [amountCtrl, categoryCtrl, merchantCtrl, notesCtrl],
            child: StatefulBuilder(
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "RECORD CAPITAL EVENT",
                          style: TextStyle(
                            color: KairoTheme.textPrimary,
                            fontSize: 13,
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
                    const SizedBox(height: KairoTheme.md),

                    // Event Type Selector Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: FinancialEventType.values.map((type) {
                          final isSelected = selectedType == type;
                          String label = type.name.toUpperCase();
                          Color activeColor = KairoTheme.recommended;
                          if (type == FinancialEventType.inflow) activeColor = KairoTheme.success;
                          if (type == FinancialEventType.investment) activeColor = KairoTheme.observed;
                          if (type == FinancialEventType.transfer) activeColor = KairoTheme.inferred;

                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  color: isSelected ? Colors.black : KairoTheme.textSecondary,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: activeColor,
                              backgroundColor: KairoTheme.surfaceElevated,
                              side: BorderSide(color: isSelected ? activeColor : KairoTheme.border),
                              onSelected: (_) {
                                setModalState(() => selectedType = type);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: KairoTheme.lg),

                    // Amount Field
                    TextField(
                      controller: amountCtrl,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        if (amountError != null) setModalState(() => amountError = null);
                      },
                      style: const TextStyle(
                        color: KairoTheme.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        prefixText: "₹ ",
                        prefixStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 22, fontFamily: 'monospace'),
                        hintText: "0.00",
                        errorText: amountError,
                        errorStyle: const TextStyle(color: KairoTheme.warning, fontSize: 10, fontFamily: 'monospace'),
                        hintStyle: const TextStyle(color: KairoTheme.textFaint),
                        filled: true,
                        fillColor: KairoTheme.surfaceElevated,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                          borderSide: const BorderSide(color: KairoTheme.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                          borderSide: const BorderSide(color: KairoTheme.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                          borderSide: const BorderSide(color: KairoTheme.borderActive),
                        ),
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Source Account Picker
                    const Text(
                      "SOURCE ACCOUNT",
                      style: TextStyle(color: KairoTheme.textMuted, fontSize: 9, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int?>(
                      initialValue: selectedSourceId,
                      dropdownColor: KairoTheme.surfaceElevated,
                      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13, fontFamily: 'monospace'),
                      decoration: InputDecoration(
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
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text("Unlinked / External", style: TextStyle(color: KairoTheme.textMuted)),
                        ),
                        ...accounts.map((a) => DropdownMenuItem<int?>(
                          value: a.id,
                          child: Text("${a.name} (${_currencyFormat.format(a.currentBalance)})"),
                        )),
                      ],
                      onChanged: (val) => setModalState(() => selectedSourceId = val),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Destination Account (for transfer / investment)
                    if (selectedType == FinancialEventType.transfer || selectedType == FinancialEventType.investment) ...[
                      const Text(
                        "DESTINATION ACCOUNT",
                        style: TextStyle(color: KairoTheme.textMuted, fontSize: 9, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int?>(
                        initialValue: selectedDestId,
                        dropdownColor: KairoTheme.surfaceElevated,
                        style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13, fontFamily: 'monospace'),
                        decoration: InputDecoration(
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
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text("External Destination", style: TextStyle(color: KairoTheme.textMuted)),
                          ),
                          ...accounts.map((a) => DropdownMenuItem<int?>(
                            value: a.id,
                            child: Text(a.name),
                          )),
                        ],
                        onChanged: (val) => setModalState(() => selectedDestId = val),
                      ),
                      const SizedBox(height: KairoTheme.md),
                    ],

                    // Quick Category Pills
                    const Text(
                      "CATEGORY QUICK PRESETS",
                      style: TextStyle(color: KairoTheme.textMuted, fontSize: 8, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: const [
                          'Food', 'Transport', 'Subscriptions', 'Shopping', 'Bills', 'Health', 'Entertainment', 'Investments', 'Salary', 'General'
                        ].map((cat) {
                          final isSelected = categoryCtrl.text.toLowerCase() == cat.toLowerCase();
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              label: Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  color: isSelected ? Colors.white : KairoTheme.textMuted,
                                ),
                              ),
                              backgroundColor: isSelected ? KairoTheme.borderActive : KairoTheme.surfaceElevated,
                              side: BorderSide(color: isSelected ? Colors.white54 : KairoTheme.border),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                              onPressed: () {
                                setModalState(() => categoryCtrl.text = cat);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: KairoTheme.sm),

                    // Category & Merchant Row
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: categoryCtrl,
                            style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: "CATEGORY",
                              labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                              hintText: "General",
                              hintStyle: const TextStyle(color: KairoTheme.textFaint, fontSize: 12),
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
                        ),
                        const SizedBox(width: KairoTheme.sm),
                        Expanded(
                          child: TextField(
                            controller: merchantCtrl,
                            style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: "ENTITY / MERCHANT",
                              labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                              hintText: "e.g. Swiggy, AWS",
                              hintStyle: const TextStyle(color: KairoTheme.textFaint, fontSize: 12),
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
                        ),
                      ],
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Notes
                    TextField(
                      controller: notesCtrl,
                      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: "NOTES (OPTIONAL)",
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
                    const SizedBox(height: KairoTheme.xl),

                    KairoButton(
                      text: "COMMIT TO LEDGER",
                      isPrimary: true,
                      isFullWidth: true,
                      onPressed: () async {
                        final amount = double.tryParse(amountCtrl.text.trim());
                        if (amount == null || amount <= 0) {
                          setModalState(() => amountError = "Enter an amount greater than 0");
                          return;
                        }

                        final cat = categoryCtrl.text.trim().isEmpty ? 'General' : categoryCtrl.text.trim();
                        await ref.read(financialLedgerServiceProvider).logTransaction(
                          amount: amount,
                          type: selectedType,
                          category: cat,
                          merchantOrEntity: merchantCtrl.text.trim(),
                          sourceAccountId: selectedSourceId,
                          destinationAccountId: selectedDestId,
                          notes: notesCtrl.text.trim(),
                        );

                        _refreshAllProviders();
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          KairoToast.show(
                            context,
                            "Recorded ₹${amount.toStringAsFixed(0)} ($cat)",
                            type: KairoStatusType.success,
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        );
      },
    );
  }

  void _showTransactionDetailsModal(BuildContext context, FinancialEvent event, List<Account> accounts) {
    final amountCtrl = TextEditingController(text: event.amount.toStringAsFixed(2));
    final categoryCtrl = TextEditingController(text: event.category);
    final merchantCtrl = TextEditingController(text: event.merchantOrEntity);
    final notesCtrl = TextEditingController(text: event.notes);
    FinancialEventType selectedType = event.type;
    int? selectedSourceId = event.sourceAccountId;

    showModalBottomSheet(
      context: context,
      backgroundColor: KairoTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
        side: BorderSide(color: KairoTheme.border, width: 1),
      ),
      builder: (ctx) {
        return KairoSheetControllerScope(
          controllers: [amountCtrl, categoryCtrl, merchantCtrl, notesCtrl],
          child: StatefulBuilder(
            builder: (modalCtx, setModalState) {
              final dateStr = DateFormat('MMM d, yyyy • h:mm a').format(event.timestamp);
              return Padding(
                padding: EdgeInsets.only(
                  left: KairoTheme.xl,
                  right: KairoTheme.xl,
                  top: KairoTheme.xl,
                  bottom: MediaQuery.viewInsetsOf(modalCtx).bottom + KairoTheme.xl,
                ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "ADJUST CAPITAL EVENT",
                          style: TextStyle(
                            color: KairoTheme.textPrimary,
                            fontSize: 13,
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
                    const SizedBox(height: 4),
                    Text(
                      dateStr,
                      style: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Telemetry Metadata Strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: KairoTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                        border: Border.all(color: KairoTheme.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: KairoTheme.background,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text(
                              event.source.toUpperCase(),
                              style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 8, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              event.referenceNumber != null && event.referenceNumber!.isNotEmpty
                                  ? "REF: ${event.referenceNumber}"
                                  : "CONFIDENCE: ${event.confidence.toUpperCase()}",
                              style: const TextStyle(color: KairoTheme.textMuted, fontSize: 9, fontFamily: 'monospace'),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Event Type Selector Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: FinancialEventType.values.map((type) {
                          final isSelected = selectedType == type;
                          String label = type.name.toUpperCase();
                          Color activeColor = KairoTheme.recommended;
                          if (type == FinancialEventType.inflow) activeColor = KairoTheme.success;
                          if (type == FinancialEventType.investment) activeColor = KairoTheme.observed;
                          if (type == FinancialEventType.transfer) activeColor = KairoTheme.inferred;

                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  color: isSelected ? Colors.black : KairoTheme.textSecondary,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: activeColor,
                              backgroundColor: KairoTheme.surfaceElevated,
                              side: BorderSide(color: isSelected ? activeColor : KairoTheme.border),
                              onSelected: (_) {
                                setModalState(() => selectedType = type);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Amount Field
                    TextField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(
                        color: KairoTheme.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        prefixText: "₹ ",
                        prefixStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 20, fontFamily: 'monospace'),
                        labelText: "AMOUNT",
                        labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                        filled: true,
                        fillColor: KairoTheme.surfaceElevated,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.borderActive)),
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Quick Category Pills
                    const Text(
                      "CATEGORY QUICK PRESETS",
                      style: TextStyle(color: KairoTheme.textMuted, fontSize: 8, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: const [
                          'Food', 'Transport', 'Subscriptions', 'Shopping', 'Bills', 'Health', 'Entertainment', 'Investments', 'Salary', 'General'
                        ].map((cat) {
                          final isSelected = categoryCtrl.text.toLowerCase() == cat.toLowerCase();
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              label: Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  color: isSelected ? Colors.white : KairoTheme.textMuted,
                                ),
                              ),
                              backgroundColor: isSelected ? KairoTheme.borderActive : KairoTheme.surfaceElevated,
                              side: BorderSide(color: isSelected ? Colors.white54 : KairoTheme.border),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                              onPressed: () {
                                setModalState(() => categoryCtrl.text = cat);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: KairoTheme.sm),

                    // Category & Merchant Row
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: categoryCtrl,
                            style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: "CATEGORY",
                              labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                              filled: true,
                              fillColor: KairoTheme.surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                            ),
                          ),
                        ),
                        const SizedBox(width: KairoTheme.sm),
                        Expanded(
                          child: TextField(
                            controller: merchantCtrl,
                            style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                            decoration: InputDecoration(
                              labelText: "ENTITY / MERCHANT",
                              labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                              filled: true,
                              fillColor: KairoTheme.surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // Account Selector
                    if (accounts.isNotEmpty) ...[
                      const Text(
                        "LINKED ACCOUNT",
                        style: TextStyle(color: KairoTheme.textMuted, fontSize: 8, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int?>(
                        initialValue: accounts.any((a) => a.id == selectedSourceId)
                            ? selectedSourceId
                            : null,
                        dropdownColor: KairoTheme.surfaceElevated,
                        style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13, fontFamily: 'monospace'),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: KairoTheme.surfaceElevated,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text("Unlinked / External", style: TextStyle(color: KairoTheme.textMuted)),
                          ),
                          ...accounts.map((a) => DropdownMenuItem<int?>(
                            value: a.id,
                            child: Text("${a.name} (${_currencyFormat.format(a.currentBalance)})"),
                          )),
                        ],
                        onChanged: (val) => setModalState(() => selectedSourceId = val),
                      ),
                      const SizedBox(height: KairoTheme.md),
                    ],

                    // Notes Field
                    TextField(
                      controller: notesCtrl,
                      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: "NOTES / MEMO",
                        labelStyle: const TextStyle(color: KairoTheme.textMuted, fontSize: 10, fontFamily: 'monospace'),
                        filled: true,
                        fillColor: KairoTheme.surfaceElevated,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm), borderSide: const BorderSide(color: KairoTheme.border)),
                      ),
                    ),
                    const SizedBox(height: KairoTheme.xl),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: KairoTheme.warning,
                              side: const BorderSide(color: KairoTheme.warning, width: 1),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm)),
                            ),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dialogCtx) => AlertDialog(
                                  backgroundColor: KairoTheme.surfaceElevated,
                                  title: const Text("Delete Transaction?", style: TextStyle(color: KairoTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.bold)),
                                  content: const Text("This transaction will be removed from your canonical ledger and any account balances will be reconciled.", style: TextStyle(color: KairoTheme.textSecondary, fontSize: 12)),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(dialogCtx, false),
                                      child: const Text("CANCEL", style: TextStyle(color: KairoTheme.textMuted)),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(dialogCtx, true),
                                      child: const Text("DELETE", style: TextStyle(color: KairoTheme.warning, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                              );

                              if (confirm == true) {
                                await ref.read(financialLedgerServiceProvider).deleteTransaction(event.id);
                                _refreshAllProviders();
                                if (ctx.mounted) Navigator.pop(ctx);
                              }
                            },
                            child: const Text(
                              "DELETE",
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.1, fontFamily: 'monospace'),
                            ),
                          ),
                        ),
                        const SizedBox(width: KairoTheme.md),
                        Expanded(
                          flex: 2,
                          child: KairoButton(
                            text: "SAVE ADJUSTMENT",
                            isPrimary: true,
                            isFullWidth: true,
                            onPressed: () async {
                              final amt = double.tryParse(amountCtrl.text.trim());
                              if (amt == null || amt <= 0) return;

                              await ref.read(financialLedgerServiceProvider).updateTransaction(
                                eventId: event.id,
                                amount: amt,
                                type: selectedType,
                                category: categoryCtrl.text.trim().isEmpty ? 'General' : categoryCtrl.text.trim(),
                                merchantOrEntity: merchantCtrl.text.trim(),
                                sourceAccountId: selectedSourceId,
                                notes: notesCtrl.text.trim(),
                              );

                              _refreshAllProviders();
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedMonth = ref.watch(selectedMonthProvider);
    final summaryAsync = ref.watch(monthlySummaryProvider(selectedMonth));
    final availableMonthsAsync = ref.watch(availableMonthsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final accounts = accountsAsync.value ?? [];
    final cashWalletAsync = ref.watch(cashWalletProvider);
    final upiLiteWalletAsync = ref.watch(upiLiteWalletProvider);
    final needsReviewAsync = ref.watch(needsReviewEventsProvider);
    final analyticsWindowMonths = ref.watch(analyticsWindowMonthsProvider);
    final analyticsAsync = ref.watch(financeAnalyticsProvider);

    final monthDisplayStr = DateFormat('MMMM yyyy').format(selectedMonth).toUpperCase();

    return Scaffold(
      backgroundColor: KairoTheme.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: KairoTheme.textPrimary,
          backgroundColor: KairoTheme.surfaceElevated,
          onRefresh: () async {
            await ref.read(financialLedgerServiceProvider).syncAndroidNotifications();
            await _checkObserverStatus();
            _refreshAllProviders();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              // System Header Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.lg, KairoTheme.xl, KairoTheme.sm),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "CANONICAL LEDGER",
                              style: TextStyle(
                                color: KairoTheme.textMuted,
                                fontSize: 10,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 2),
                            Text(
                              "FINANCIAL HISTORY",
                              style: TextStyle(
                                color: KairoTheme.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: KairoTheme.sm),
                      KairoButton(
                        text: "LOG",
                        icon: Icons.add,
                        isPrimary: true,
                        onPressed: () => _showLogTransactionModal(context, accounts),
                      ),
                    ],
                  ),
                ),
              ),

              // Ingestion Control Strip (Observer status & CSV import)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl, vertical: KairoTheme.xs),
                  child: Row(
                    children: [
                      // Observer Status Badge
                      Expanded(
                        child: InkWell(
                          onTap: () => _showObserverDiagnosticsModal(context),
                          borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: KairoTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                              border: Border.all(
                                color: _isObserverGranted ? KairoTheme.success.withValues(alpha: 0.3) : KairoTheme.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _isCheckingObserver
                                        ? KairoTheme.textMuted
                                        : (_isObserverGranted ? KairoTheme.success : KairoTheme.warning),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _isCheckingObserver
                                        ? "CHECKING OBSERVER..."
                                        : (_isObserverGranted
                                            ? "OBSERVER ACTIVE"
                                            : "OBSERVER OFF (ENABLE)"),
                                    style: TextStyle(
                                      color: _isObserverGranted ? KairoTheme.success : KairoTheme.textMuted,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'monospace',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: KairoTheme.sm),

                      // 6M+ Mobile SMS History Syncer Button
                      KairoButton(
                        text: "SYNC SMS",
                        icon: Icons.sync,
                        isPrimary: false,
                        onPressed: () => _showSmsSyncerModal(context),
                      ),
                      const SizedBox(width: KairoTheme.sm),

                      // CSV Import Button
                      KairoButton(
                        text: _isImporting ? "..." : "CSV",
                        icon: Icons.upload_file,
                        isPrimary: false,
                        onPressed: _isImporting ? null : _handleCsvImport,
                      ),
                    ],
                  ),
                ),
              ),

              // Subtle Notification Listener Health Banner when revoked or unbound on Android
              if (Platform.isAndroid &&
                  !_isCheckingObserver &&
                  (!_isObserverGranted || !_isObserverConnected))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(KairoTheme.xl, 4, KairoTheme.xl, 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: KairoTheme.warning.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                        border: Border.all(color: KairoTheme.warning.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.notifications_off_outlined, color: KairoTheme.warning, size: 15),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              !_isObserverGranted
                                  ? "Payment notification access is OFF. Enable it in Settings (Restricted Settings on Android 13+)."
                                  : "Notification listener unbound by OS. Tap REBIND to resume live UPI capture.",
                              style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 10),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () async {
                              if (!_isObserverGranted) {
                                await _showObserverDiagnosticsModal(context);
                              } else {
                                await AndroidNotificationAdapter.rebindService();
                                await _checkObserverStatus();
                              }
                            },
                            child: Text(
                              !_isObserverGranted ? "ENABLE" : "REBIND",
                              style: const TextStyle(
                                color: KairoTheme.warning,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Month Selector Strip
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl, vertical: KairoTheme.sm),
                  child: availableMonthsAsync.when(
                    data: (months) => _buildMonthSelector(selectedMonth, months),
                    loading: () => const SizedBox(height: 38),
                    error: (_, _) => const SizedBox(height: 38),
                  ),
                ),
              ),

              // Monthly Hero Summary Card
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl, vertical: KairoTheme.xs),
                  child: summaryAsync.when(
                    data: (summary) => _buildMonthlySummaryCard(summary, monthDisplayStr),
                    loading: () => const KairoCard(
                      child: SizedBox(
                        height: 140,
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: KairoTheme.textMuted)),
                      ),
                    ),
                    error: (e, _) => KairoCard(
                      child: Text("Ledger error: $e", style: const TextStyle(color: KairoTheme.warning)),
                    ),
                  ),
                ),
              ),

              // Spending Categories Breakdown (if data exists)
              SliverToBoxAdapter(
                child: summaryAsync.when(
                  data: (summary) {
                    if (!summary.hasData || summary.categoryBreakdown.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return _buildCategoryBreakdownSection(summary);
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
              ),

              // 6M / 12M Analyses & Graphs
              SliverToBoxAdapter(
                child: analyticsAsync.when(
                  data: (snapshot) => FinanceAnalyticsSection(
                    snapshot: snapshot,
                    windowMonths: analyticsWindowMonths,
                    onChangeWindowMonths: (m) {
                      ref.read(analyticsWindowMonthsProvider.notifier).state = m;
                    },
                    onSelectMonth: (m) {
                      ref.read(selectedMonthProvider.notifier).state = m;
                    },
                    currencyFormat: _currencyFormat,
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
              ),

              // Liquid Cash Flow & UPI Lite Virtual Wallets
              SliverToBoxAdapter(
                child: cashWalletAsync.when(
                  data: (wallet) => _buildLiquidCashWalletSection(
                    wallet,
                    upiLiteWallet: upiLiteWalletAsync.value,
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
              ),

              // On-Device Accounts Horizontal Strip
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KairoSectionHeader(
                      title: "ON-DEVICE LIQUIDITY",
                      trailing: GestureDetector(
                        onTap: () => _showOwnAccountModal(context),
                        child: const Text(
                          "+ ACCOUNT",
                          style: TextStyle(
                            color: KairoTheme.recommended,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                    if (accounts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: KairoTheme.xl),
                        child: Text(
                          "No accounts configured yet.",
                          style: TextStyle(color: KairoTheme.textMuted, fontSize: 11),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: accounts.map((acc) {
                              final metaParts = <String>[];
                              if (acc.accountLast4 != null && acc.accountLast4!.isNotEmpty) {
                                metaParts.add("••${acc.accountLast4}");
                              }
                              if (acc.vpa != null && acc.vpa!.isNotEmpty) {
                                metaParts.add(acc.vpa!);
                              }
                              return Container(
                                width: 155,
                                margin: const EdgeInsets.only(right: KairoTheme.sm),
                                child: KairoCard(
                                  onTap: () => _showOwnAccountModal(context, existing: acc),
                                  padding: const EdgeInsets.all(KairoTheme.md),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        acc.name.toUpperCase(),
                                        style: const TextStyle(
                                          color: KairoTheme.textMuted,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          fontFamily: 'monospace',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: KairoTheme.xs),
                                      Text(
                                        _currencyFormat.format(acc.currentBalance),
                                        style: const TextStyle(
                                          color: KairoTheme.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                      if (metaParts.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          metaParts.join(" • "),
                                          style: const TextStyle(
                                            color: KairoTheme.textFaint,
                                            fontSize: 8,
                                            fontFamily: 'monospace',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Unknown Transactions Awaiting Quick Emoji Review
              SliverToBoxAdapter(
                child: needsReviewAsync.when(
                  data: (pending) => pending.isEmpty
                      ? const SizedBox.shrink()
                      : _buildNeedsReviewSection(pending),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
              ),

              // Transactions Stream Header
              SliverToBoxAdapter(
                child: KairoSectionHeader(title: "$monthDisplayStr TRANSACTIONS"),
              ),

              // Transactions List for Selected Month
              summaryAsync.when(
                data: (summary) {
                  if (!summary.hasData || summary.events.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: KairoEmptyState(
                        title: "NO TRANSACTIONS OBSERVED",
                        description: "Import bank statement CSV or connect notification listener to record transactions.",
                      ),
                    );
                  }
                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final event = summary.events[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl, vertical: 3),
                          child: _buildTransactionTile(event, accounts),
                        );
                      },
                      childCount: summary.events.length,
                    ),
                  );
                },
                loading: () => const SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(KairoTheme.xl),
                      child: CircularProgressIndicator(strokeWidth: 2, color: KairoTheme.textMuted),
                    ),
                  ),
                ),
                error: (err, _) => SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(KairoTheme.xl),
                    child: Text("Error: $err", style: const TextStyle(color: KairoTheme.warning)),
                  ),
                ),
              ),

              // Bottom padding for dock
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMonthSelector(DateTime current, List<DateTime> months) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: months.map((m) {
          final isSelected = m.year == current.year && m.month == current.month;
          final label = DateFormat('MMM yyyy').format(m).toUpperCase();

          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  color: isSelected ? Colors.black : KairoTheme.textMuted,
                ),
              ),
              selected: isSelected,
              selectedColor: KairoTheme.textPrimary,
              backgroundColor: KairoTheme.surfaceElevated,
              side: BorderSide(color: isSelected ? KairoTheme.textPrimary : KairoTheme.border),
              onSelected: (_) {
                ref.read(selectedMonthProvider.notifier).state = m;
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMonthlySummaryCard(MonthlyFinancialSummary summary, String monthStr) {
    if (!summary.hasData) {
      return KairoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  monthStr,
                  style: const TextStyle(
                    color: KairoTheme.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: KairoTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: KairoTheme.border),
                  ),
                  child: const Text(
                    "NO DATA OBSERVED",
                    style: TextStyle(
                      color: KairoTheme.textMuted,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              "NO TRANSACTIONS RECORDED",
              style: TextStyle(
                color: KairoTheme.textMuted,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "No transactions observed for this month. K.A.I.R.O. does not fabricate zero totals when records are absent.",
              style: TextStyle(color: KairoTheme.textFaint, fontSize: 11),
            ),
          ],
        ),
      );
    }

    return KairoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                monthStr,
                style: const TextStyle(
                  color: KairoTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
              Text(
                "${summary.transactionCount} EVENTS",
                style: const TextStyle(
                  color: KairoTheme.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Primary Metric: Actual Outflow (Consumption Spending Only)
          const Text(
            "ACTUAL CONSUMPTION SPENDING",
            style: TextStyle(
              color: KairoTheme.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _currencyFormat.format(summary.totalOutflow),
              style: const TextStyle(
                color: KairoTheme.warning,
                fontSize: 28,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const KairoDivider(verticalMargin: KairoTheme.md),

          // Secondary Financial Pillars (Inflow, Capital Allocation, Transfers)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("TOTAL INFLOW", style: TextStyle(color: KairoTheme.textMuted, fontSize: 8, fontWeight: FontWeight.bold, fontFamily: 'monospace'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(_currencyFormat.format(summary.totalInflow), style: const TextStyle(color: KairoTheme.success, fontSize: 14, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("CAPITAL (INVESTED)", style: TextStyle(color: KairoTheme.textMuted, fontSize: 8, fontWeight: FontWeight.bold, fontFamily: 'monospace'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(_currencyFormat.format(summary.totalCapitalAllocation), style: const TextStyle(color: KairoTheme.observed, fontSize: 14, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("TRANSFERS", style: TextStyle(color: KairoTheme.textMuted, fontSize: 8, fontWeight: FontWeight.bold, fontFamily: 'monospace'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(_currencyFormat.format(summary.totalTransfers), style: const TextStyle(color: KairoTheme.inferred, fontSize: 14, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdownSection(MonthlyFinancialSummary summary) {
    final sortedCategories = summary.categoryBreakdown.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final totalOutflow = summary.totalOutflow > 0 ? summary.totalOutflow : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const KairoSectionHeader(title: "SPENDING BY CATEGORY"),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
          child: KairoCard(
            padding: const EdgeInsets.all(KairoTheme.md),
            child: Column(
              children: sortedCategories.take(5).map((entry) {
                final percent = ((entry.value / totalOutflow) * 100).clamp(0, 100).toInt();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            entry.key.toUpperCase(),
                            style: const TextStyle(
                              color: KairoTheme.textPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                          Text(
                            "${_currencyFormat.format(entry.value)} ($percent%)",
                            style: const TextStyle(
                              color: KairoTheme.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: entry.value / totalOutflow,
                          minHeight: 4,
                          backgroundColor: KairoTheme.surfaceElevated,
                          color: KairoTheme.recommended,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLiquidCashWalletSection(Account wallet, {Account? upiLiteWallet}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const KairoSectionHeader(title: "LIQUID CASH & UPI LITE"),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
          child: Column(
            children: [
              KairoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "PHYSICAL CASH WALLET",
                              style: TextStyle(
                                color: KairoTheme.textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'monospace',
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _currencyFormat.format(wallet.currentBalance),
                              style: const TextStyle(
                                color: KairoTheme.textPrimary,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        Text(
                          "RECONCILED ${DateFormat('MMM d').format(wallet.lastReconciled).toUpperCase()}",
                          style: const TextStyle(
                            color: KairoTheme.textFaint,
                            fontSize: 8,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: KairoTheme.md),
                    Row(
                      children: [
                        Expanded(
                          child: KairoButton(
                            text: "QUICK CASH",
                            isPrimary: true,
                            onPressed: () => QuickCommandSheet.showQuickCashSheet(context, ref),
                          ),
                        ),
                        const SizedBox(width: KairoTheme.sm),
                        Expanded(
                          child: KairoButton(
                            text: "RECONCILE",
                            isPrimary: false,
                            onPressed: () =>
                                QuickCommandSheet.showReconcileCashSheet(context, ref, wallet),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (upiLiteWallet != null) ...[
                const SizedBox(height: KairoTheme.sm),
                KairoCard(
                  padding: const EdgeInsets.symmetric(horizontal: KairoTheme.lg, vertical: KairoTheme.md),
                  child: Row(
                    children: [
                      const Text('⚡', style: TextStyle(fontSize: 16)),
                      const SizedBox(width: KairoTheme.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "UPI LITE VIRTUAL WALLET",
                              style: TextStyle(
                                color: KairoTheme.textMuted,
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _currencyFormat.format(upiLiteWallet.currentBalance),
                              style: const TextStyle(
                                color: KairoTheme.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                      KairoButton(
                        text: "RECONCILE",
                        isPrimary: false,
                        onPressed: () => QuickCommandSheet.showReconcileCashSheet(
                          context,
                          ref,
                          upiLiteWallet,
                          isUpiLite: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNeedsReviewSection(List<FinancialEvent> pending) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KairoSectionHeader(title: "NEEDS TAG (${pending.length})"),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
          child: Column(
            children: pending.take(5).map((event) {
              final title = event.merchantOrEntity.isNotEmpty
                  ? event.merchantOrEntity
                  : (event.vpaOrMerchant.isNotEmpty ? event.vpaOrMerchant : 'Unknown UPI');
              return Padding(
                padding: const EdgeInsets.only(bottom: KairoTheme.sm),
                child: KairoCard(
                  borderColor: KairoTheme.warning.withValues(alpha: 0.35),
                  padding: const EdgeInsets.all(KairoTheme.md),
                  child: Column(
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
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _currencyFormat.format(event.amount),
                            style: const TextStyle(
                              color: KairoTheme.warning,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: ReviewActionHandler.quickTags.map((tag) {
                          return ActionChip(
                            label: Text(
                              '${tag.emoji} ${tag.tagId}',
                              style: const TextStyle(fontSize: 10),
                            ),
                            backgroundColor: KairoTheme.surfaceElevated,
                            side: const BorderSide(color: KairoTheme.border),
                            onPressed: () async {
                              await ReviewActionHandler.applyQuickTag(
                                db: isar,
                                eventId: event.id,
                                tag: tag,
                                fallbackPattern: event.vpaOrMerchant.isNotEmpty
                                    ? event.vpaOrMerchant
                                    : event.merchantOrEntity,
                              );
                              _refreshAllProviders();
                              if (mounted) {
                                KairoToast.show(
                                  context,
                                  'Tagged ${tag.emoji} ${tag.tagId} & saved rule',
                                  type: KairoStatusType.success,
                                );
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionTile(FinancialEvent event, List<Account> accounts) {
    Color typeColor = KairoTheme.warning;
    String sign = "-";
    IconData icon = Icons.arrow_outward;
    String typeLabel = "OUTFLOW";

    if (event.type == FinancialEventType.inflow) {
      typeColor = KairoTheme.success;
      sign = "+";
      icon = Icons.arrow_downward;
      typeLabel = "INFLOW";
    } else if (event.type == FinancialEventType.investment) {
      typeColor = KairoTheme.observed;
      sign = "";
      icon = Icons.trending_up;
      typeLabel = "CAPITAL";
    } else if (event.type == FinancialEventType.transfer || event.isSelfTransfer) {
      typeColor = KairoTheme.inferred;
      sign = "";
      icon = Icons.swap_horiz;
      typeLabel = event.isSelfTransfer ? "SELF-TRANSFER" : "TRANSFER";
    }

    final dateStr = DateFormat('MMM d, h:mm a').format(event.timestamp);
    final hasEmoji = event.emoji.isNotEmpty;

    return KairoCard(
      onTap: () => _showTransactionDetailsModal(context, event, accounts),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: typeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
            ),
            child: hasEmoji
                ? Text(event.emoji, style: const TextStyle(fontSize: 13))
                : Icon(icon, color: typeColor, size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        event.merchantOrEntity.isNotEmpty ? event.merchantOrEntity : event.category,
                        style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w800),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (event.needsReview)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: KairoTheme.warning.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: const Text(
                          "REVIEW",
                          style: TextStyle(color: KairoTheme.warning, fontSize: 7, fontFamily: 'monospace'),
                        ),
                      ),
                    if (event.source != 'manual')
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: KairoTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          event.source.toUpperCase(),
                          style: const TextStyle(color: KairoTheme.textMuted, fontSize: 7, fontFamily: 'monospace'),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  "$typeLabel • ${event.category.toUpperCase()} • $dateStr",
                  style: const TextStyle(color: KairoTheme.textMuted, fontSize: 9, fontFamily: 'monospace'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "$sign${_currencyFormat.format(event.amount)}",
                style: TextStyle(
                  color: typeColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                "TAP TO EDIT",
                style: TextStyle(color: KairoTheme.textFaint, fontSize: 7, fontFamily: 'monospace'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
