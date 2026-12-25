import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../Nav/smooth_page_route.dart';
import '../../core/models/financial_event.dart';
import '../../core/models/message_format.dart';
import '../../core/services/finance/android_notification_adapter.dart';
import '../../core/services/finance/contact_service.dart';
import '../../core/services/finance/money_settings.dart';
import '../../core/services/finance/payment_notification_parser.dart';
import '../../core/services/finance/review_action_handler.dart';
import '../../core/services/financial_ledger_service.dart';
import 'tags_page.dart';
import 'teach_page.dart';
import 'widgets/accounts_tab.dart';
import 'widgets/home_tab.dart';
import 'widgets/money_actions.dart';
import 'widgets/money_lock.dart';
import 'widgets/money_settings_sheet.dart';
import 'widgets/money_sheets.dart';
import 'widgets/money_style.dart';
import 'widgets/plan_tab.dart';
import 'widgets/stats_tab.dart';
import 'widgets/transaction_filter.dart';
class FinancePage extends ConsumerStatefulWidget {
  /// Opens straight into adding a transaction, for the home-screen widget.
  final bool addNow;
  final MoneyTab tab;
  const FinancePage({super.key, this.addNow = false, this.tab = MoneyTab.home});

  @override
  ConsumerState<FinancePage> createState() => _FinancePageState();
}

enum _MenuAction { search, tags, sms, statement, capture, settings }

enum MoneyTab {
  home('Home'),
  accounts('Accounts'),
  plan('Plan'),
  stats('Stats');

  final String label;
  const MoneyTab(this.label);
}

class _FinancePageState extends ConsumerState<FinancePage> with WidgetsBindingObserver {
  /// Why payments aren't being recorded by themselves, or null when they are.
  String? _captureProblem;
  bool _needsSms = false;
  bool _importing = false;
  late MoneyTab _tab = widget.tab;
  late bool _addWhenOpen = widget.addNow;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AndroidNotificationAdapter.onPaymentNotificationCaptured = _refresh;
    ReviewActionHandler.onTransactionTagged = _refresh;
    _sync();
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
    if (state == AppLifecycleState.resumed) _sync();
  }

  void _refresh() {
    if (mounted) refreshMoney(ref);
  }

  Future<void> _sync() async {
    try {
      await ref.read(financialLedgerServiceProvider).syncNewSms();
      _refresh();
    } catch (_) {} // Shown below as a capture problem if it persists
    await _checkCapture();
  }

  Future<void> _checkCapture() async {
    if (!Platform.isAndroid) return;
    final s = await AndroidNotificationAdapter.getDiagnostics();
    if (!mounted) return;
    setState(() {
      _needsSms = !s.isSmsGranted;
      if (_needsSms) {
        _captureProblem = 'Allow bank SMS to see your real balance and payments';
      } else if (s.isPermissionGranted && !s.isConnected) {
        _captureProblem = 'Payment notifications have stopped coming through';
      } else {
        _captureProblem = null;
      }
    });
  }

  Future<void> _allowSms() async {
    if (await AndroidNotificationAdapter.requestSmsPermission()) {
      await _sync();
    } else {
      await _openCapture(); // Android may need the restricted setting first
    }
  }

  Future<void> _openCapture() async {
    await CaptureSheet.show(context);
    await _checkCapture();
  }

  Future<void> _importStatement() async {
    setState(() => _importing = true);
    try {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
      if (file == null) return;
      final result = await ref
          .read(financialLedgerServiceProvider)
          .ingestCsv(utf8.decode(await file.readAsBytes(), allowMalformed: true));
      _refresh();
      if (mounted) {
        showMoneyMessage(context,
            '${result.resolvedEventsCreated} added, ${result.duplicatesSkipped} already recorded, ${result.ignoredOrFailed} skipped');
      }
    } catch (e) {
      if (mounted) showMoneyMessage(context, 'Couldn’t import that file: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _onMenu(_MenuAction action) {
    switch (action) {
      case _MenuAction.search:
        openTransactions(context, const TransactionFilter());
      case _MenuAction.tags:
        Navigator.push(context, SmoothPageRoute(page: const TagsPage()));
      case _MenuAction.sms:
        SmsSyncSheet.show(context).then((_) => _checkCapture());
      case _MenuAction.statement:
        _importStatement();
      case _MenuAction.capture:
        _openCapture();
      case _MenuAction.settings:
        MoneySettingsSheet.show(context);
    }
  }

  void _refreshAfter(Future<void> work) => work.whenComplete(_refresh);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(moneySettingsProvider);
    // Colours and amounts are read while building, so a change redraws everything under this key.
    return KeyedSubtree(
      key: ValueKey((settings.light, settings.hidden)),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: settings.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
        child: MoneyLock(child: Builder(builder: _content)),
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (_addWhenOpen) {
      _addWhenOpen = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) editTransaction(context, ref);
      });
    }
    return Scaffold(
      backgroundColor: Money.page,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 88), // Above the dock
        child: Semantics(
          button: true,
          label: 'Add transaction',
          excludeSemantics: true,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: const ShapeDecoration(shape: CircleBorder(), gradient: Money.green),
              child: InkWell(
                key: const ValueKey('add transaction'),
                onTap: () => editTransaction(context, ref),
                child: const SizedBox.square(dimension: 56, child: Icon(Icons.add_rounded, size: 28, color: Money.ink)),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: _header()),
            Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: _tabs()),
            Expanded(
              child: RefreshIndicator(
                color: Money.text,
                backgroundColor: Money.raised,
                onRefresh: _sync,
                child: ListView(
                  key: PageStorageKey(_tab),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 160), // Clears the dock and the add button
                  children: [
                    switch (_tab) {
                      MoneyTab.home => HomeTab(
                          notices: _notices(),
                          onImport: () => _onMenu(_MenuAction.sms),
                          onAccounts: () => setState(() => _tab = MoneyTab.accounts),
                          onPlan: () => setState(() => _tab = MoneyTab.plan),
                        ),
                      MoneyTab.accounts => const AccountsTab(),
                      MoneyTab.plan => const PlanTab(),
                      MoneyTab.stats => const StatsTab(),
                    },
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs() => Material(
        color: Money.card,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            for (final t in MoneyTab.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: t == _tab,
                  child: Ink(
                    decoration: ShapeDecoration(shape: const StadiumBorder(), color: t == _tab ? Money.accent : null),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => setState(() => _tab = t),
                      child: SizedBox(
                        height: 48,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(t.label,
                                  style: Money.button.copyWith(fontSize: 14, color: t == _tab ? Colors.white : Money.secondary)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  List<Widget> _notices() {
    final month = ref.watch(selectedMonthProvider);
    final events = ref.watch(monthlySummaryProvider(month)).value?.events ?? const <FinancialEvent>[];
    final contacts = ref.watch(contactsAllowedProvider).value;
    final unread = ref.watch(unreadMessagesProvider).value ?? const <UnreadMessage>[];
    return [
      if (_captureProblem != null)
        _captureNotice(_captureProblem!)
      else if (contacts == false && events.any((e) => e.phone != null))
        _contactsNotice(),
      if (unread.isNotEmpty) _unreadNotice(unread),
    ];
  }

  Widget _header() {
    final month = ref.watch(selectedMonthProvider);
    final months = ref.watch(availableMonthsProvider).value ?? [month]; // Newest first
    final older = months.where((m) => m.isBefore(month)).firstOrNull;
    final newer = months.where((m) => m.isAfter(month)).lastOrNull;
    void go(DateTime m) => ref.read(selectedMonthProvider.notifier).state = m;
    final hidden = MoneySettings.current.hidden;

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
        if (months.length > 1) _arrow(Icons.chevron_left_rounded, 'Earlier month', older == null ? null : () => go(older)),
        Flexible(
          child: Semantics(
            header: true,
            child: Text(MoneyMonth.label(month), style: Money.title.copyWith(fontSize: 20), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        if (months.length > 1) _arrow(Icons.chevron_right_rounded, 'Later month', newer == null ? null : () => go(newer)),
            ],
          ),
        ),
        RoundButton(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, hidden ? 'Show amounts' : 'Hide amounts',
            onPressed: () => ref.read(moneySettingsProvider.notifier).change(MoneySettings.current.copyWith(hidden: !hidden)).then((_) => _refresh())),
        const SizedBox(width: 8),
        PopupMenuButton<_MenuAction>(
          tooltip: 'More',
          enabled: !_importing,
          onSelected: _onMenu,
          color: Money.raised,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          itemBuilder: (_) => [
            for (final (action, label) in const [
              (_MenuAction.search, 'Search'),
              (_MenuAction.tags, 'Edit tags'),
              (_MenuAction.sms, 'Import older SMS'),
              (_MenuAction.statement, 'Import statement'),
              (_MenuAction.capture, 'Automatic recording'),
              (_MenuAction.settings, 'Settings'),
            ])
              PopupMenuItem(value: action, child: Text(label, style: Money.button)),
          ],
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: Money.raised, shape: BoxShape.circle),
            child: Icon(Icons.more_horiz_rounded, size: 20, color: _importing ? Money.muted : Money.text),
          ),
        ),
      ],
    );
  }

  Widget _arrow(IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 24),
        color: Money.text,
        disabledColor: Money.hairline,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      );

  Widget _captureNotice(String problem) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(gradient: Money.orange),
            child: InkWell(
              onTap: _needsSms ? _allowSms : _openCapture,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.sms_outlined, size: 24, color: Money.ink),
                    const SizedBox(width: 12),
                    Expanded(child: Text(problem, style: Money.button.copyWith(color: Money.ink))),
                    const SizedBox(width: 8),
                    Text(_needsSms ? 'Allow' : 'Fix', style: Money.body.copyWith(color: Money.ink)),
                    const Icon(Icons.chevron_right_rounded, color: Money.ink),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _unreadNotice(List<UnreadMessage> unread) {
    final foreign = PaymentNotificationParser.isForeign(unread.first.body);
    return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: MoneyCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: () => _teach(unread.first),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.mark_unread_chat_alt_outlined, size: 24, color: Money.spent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(foreign ? 'Paid in another currency' : 'Is this a payment?', style: Money.button),
                        Text(
                          foreign
                              ? 'Add the rate so ${unread.first.sender} can be recorded'
                              : unread.length == 1
                              ? 'A message from ${unread.first.sender} isn’t clear'
                              : '${unread.length} messages aren’t clear, starting with ${unread.first.sender}',
                          style: Money.caption,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('Show', style: Money.body.copyWith(color: Money.received)),
                ],
              ),
            ),
          ),
        ),
      );
  }

  Widget _contactsNotice() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: MoneyCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: () => allowContacts(ref),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.contacts_outlined, size: 24, color: Money.received),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Show contact names instead of phone numbers', style: Money.button)),
                  const SizedBox(width: 8),
                  Text('Allow', style: Money.body.copyWith(color: Money.received)),
                ],
              ),
            ),
          ),
        ),
      );

  Future<void> _teach(UnreadMessage message) async {
    if (PaymentNotificationParser.isForeign(message.body)) {
      final accounts = await ref.read(accountsProvider.future);
      if (mounted) _refreshAfter(TransactionSheet.show(context, accounts: accounts, foreign: message));
      return;
    }
    await Navigator.push(context, SmoothPageRoute(page: TeachPage(title: message.title, body: message.body)));
    _refresh();
  }
}
