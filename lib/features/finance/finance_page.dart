import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../Nav/smooth_page_route.dart';
import '../../core/models/account.dart';
import '../../core/models/financial_event.dart';
import '../../core/models/message_format.dart';
import '../../core/services/finance/android_notification_adapter.dart';
import '../../core/services/finance/account_balance_service.dart';
import '../../core/services/finance/contact_service.dart';
import '../../core/services/finance/review_action_handler.dart';
import '../../core/services/financial_ledger_service.dart';
import 'tags_page.dart';
import 'teach_page.dart';
import 'transactions_page.dart';
import 'trends_page.dart';
import 'widgets/category_style.dart';
import 'widgets/money_charts.dart';
import 'widgets/money_sheets.dart';
import 'widgets/money_style.dart';
import 'widgets/transaction_card.dart';

class FinancePage extends ConsumerStatefulWidget {
  const FinancePage({super.key});

  @override
  ConsumerState<FinancePage> createState() => _FinancePageState();
}

enum _MenuAction { tags, sms, statement, capture, account }

class _FinancePageState extends ConsumerState<FinancePage> with WidgetsBindingObserver {
  /// Why payments aren't being recorded by themselves, or null when they are.
  String? _captureProblem;
  bool _needsSms = false;
  bool _importing = false;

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
      case _MenuAction.tags:
        _openTags();
      case _MenuAction.sms:
        SmsSyncSheet.show(context).then((_) => _checkCapture());
      case _MenuAction.statement:
        _importStatement();
      case _MenuAction.capture:
        _openCapture();
      case _MenuAction.account:
        AccountSheet.show(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(selectedMonthProvider);
    final summary = ref.watch(monthlySummaryProvider(month));
    final before = ref.watch(monthlySummaryProvider(DateTime(month.year, month.month - 1))).value;
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final untagged = ref.watch(needsReviewEventsProvider).value ?? const <FinancialEvent>[];
    final unread = ref.watch(unreadMessagesProvider).value ?? const <UnreadMessage>[];
    final data = summary.value;

    final contacts = ref.watch(contactsAllowedProvider).value;
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();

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
                onTap: _editTransaction,
                child: const SizedBox.square(dimension: 64, child: Icon(Icons.add_rounded, size: 32, color: Money.page)),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: Money.text,
          backgroundColor: Money.raised,
          onRefresh: _sync,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              _box(_header(month)),
              _box(_balance(accounts, data)),
              if (_captureProblem != null)
                _box(_captureNotice(_captureProblem!))
              else if (contacts == false && (data?.events.any((e) => e.phone != null) ?? false))
                _box(_contactsNotice()),
              if (unread.isNotEmpty) _box(_unreadNotice(unread)),
              if (accounts.isNotEmpty) ...[
                _box(MoneyHeading('Accounts', action: 'Add', onAction: () => AccountSheet.show(context), top: 20)),
                SliverToBoxAdapter(child: _AccountCards(accounts, data?.events ?? const [])),
              ],
              if (untagged.isNotEmpty) ...[
                _box(MoneyHeading(untagged.length == 1 ? 'Needs a tag' : 'Need a tag (${untagged.length})')),
                _box(_Untagged(untagged.take(3).toList(), styles: styles, contactsRead: contacts ?? false, onTag: _tag)),
              ],
              if (data != null)
                _box(data.hasData ? _month(data, before, styles) : _empty(data))
              else if (summary.hasError)
                _box(Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text('Couldn’t load this month: ${summary.error}', style: Money.caption.copyWith(color: Money.problem)),
                ))
              else
                _box(const SizedBox(height: 320, child: Center(child: CircularProgressIndicator(color: Money.muted)))),
              if (data != null && data.categoryBreakdown.isNotEmpty) ...[
                _box(MoneyHeading('Tags', action: 'Edit', onAction: _openTags)),
                _box(CategoryList(
                  data.categoryBreakdown,
                  styles: styles,
                  onOpen: (name) => _openList(TransactionFilter.month(month, tags: {name})),
                )),
              ],
              if (data != null && data.events.isNotEmpty) ...[
                _box(MoneyHeading('Latest', action: 'Search', onAction: _openList)),
                SliverToBoxAdapter(child: _latest(data.events, accounts, styles, contacts ?? false)),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 176)), // Clears the dock and the add button
            ],
          ),
        ),
      ),
    );
  }

  static Widget _box(Widget child) => SliverToBoxAdapter(
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child),
      );

  Widget _header(DateTime month) {
    final months = ref.watch(availableMonthsProvider).value ?? [month]; // Newest first
    final now = DateTime.now();
    final older = months.where((m) => m.isBefore(month)).firstOrNull;
    final newer = months.where((m) => m.isAfter(month)).lastOrNull;
    void go(DateTime m) => ref.read(selectedMonthProvider.notifier).state = m;

    final name = DateFormat(month.year == now.year ? 'MMMM' : 'MMM yyyy').format(month);
    final picker = Container(
                height: 52,
                decoration: const ShapeDecoration(
                  shape: StadiumBorder(side: BorderSide(color: Money.hairline, width: 2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (months.length > 1)
                      _arrow(Icons.chevron_left_rounded, 'Earlier month', older == null ? null : () => go(older))
                    else
                      const SizedBox(width: 20),
                    Flexible(
                      child: Semantics(
                        header: true,
                        child: Text(name, style: Money.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    if (months.length > 1)
                      _arrow(Icons.chevron_right_rounded, 'Later month', newer == null ? null : () => go(newer))
                    else
                      const SizedBox(width: 20),
                  ],
                ),
              );
    final buttons = <Widget>[
          RoundButton(Icons.insights_rounded, 'Trends', onPressed: _openTrends),
          const SizedBox(width: 8),
          PopupMenuButton<_MenuAction>(
            tooltip: 'Import and settings',
            enabled: !_importing,
            onSelected: _onMenu,
            color: Money.raised,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            itemBuilder: (_) => [
              for (final (action, label) in const [
                (_MenuAction.tags, 'Edit tags'),
                (_MenuAction.sms, 'Import older SMS'),
                (_MenuAction.statement, 'Import statement'),
                (_MenuAction.capture, 'Automatic recording'),
                (_MenuAction.account, 'Add account'),
              ])
                PopupMenuItem(value: action, child: Text(label, style: Money.button)),
            ],
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(color: Money.raised, shape: BoxShape.circle),
              child: Icon(Icons.more_horiz_rounded, size: 20, color: _importing ? Money.muted : Money.text),
            ),
          ),
    ];
    // The month needs the whole width once text gets large on a small phone.
    final tight = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 300;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: tight
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [picker, const SizedBox(height: 8), Row(children: buttons)],
            )
          : Row(
              children: [
                Expanded(child: Align(alignment: Alignment.centerLeft, child: picker)),
                const SizedBox(width: 8),
                ...buttons,
              ],
            ),
    );
  }

  void _openTags() => Navigator.push(context, SmoothPageRoute(page: const TagsPage()));

  void _openTrends() => Navigator.push(context, SmoothPageRoute(page: const TrendsPage()));

  Widget _arrow(IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 24),
        color: Money.text,
        disabledColor: Money.hairline,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      );

  Future<void> _tag(FinancialEvent event, String category) async {
    final count = await ref.read(categoryServiceProvider).tag(event.id, category);
    _refresh();
    if (mounted && count > 1) showMoneyMessage(context, 'Tagged $count payments to the same payee as $category');
  }

  Future<void> _editTransaction([FinancialEvent? event]) async {
    final accounts = await ref.read(accountsProvider.future);
    if (mounted) await TransactionSheet.show(context, event: event, accounts: accounts);
  }

  Widget _captureNotice(String problem) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(gradient: Money.orange),
            child: InkWell(
              onTap: _needsSms ? _allowSms : _openCapture,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.sms_outlined, size: 24, color: Money.page),
                    const SizedBox(width: 12),
                    Expanded(child: Text(problem, style: Money.button.copyWith(color: Money.page))),
                    const SizedBox(width: 8),
                    Text(_needsSms ? 'Allow' : 'Fix', style: Money.body.copyWith(color: Money.page)),
                    const Icon(Icons.chevron_right_rounded, color: Money.page),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _unreadNotice(List<UnreadMessage> unread) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: MoneyCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: () => _teach(unread.first),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.mark_unread_chat_alt_outlined, size: 24, color: Money.spent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Is this a payment?', style: Money.button),
                        Text(
                          unread.length == 1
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

  Widget _contactsNotice() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: MoneyCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: () => allowContacts(ref),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.contacts_outlined, size: 24, color: Money.received),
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

  Widget _balance(List<Account> accounts, MonthlyFinancialSummary? data) {
    final known = accounts.where(_isSpendable).where((a) => !_isUnset(a));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Available', style: Money.caption),
              if (known.isEmpty)
                Text('No balance yet', style: Money.title.copyWith(fontSize: 32))
              else
                BigAmount(known.fold(0, (s, a) => s + a.currentBalance), size: 48),
            ],
          ),
        ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _flowCard('Income', Icons.south_west_rounded, data?.totalInflow, Money.green, FinancialEventType.inflow)),
              const SizedBox(width: 12),
              Expanded(child: _flowCard('Expenses', Icons.north_east_rounded, data?.totalOutflow, Money.white, FinancialEventType.outflow)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _flowCard(String label, IconData icon, double? amount, Gradient gradient, FinancialEventType type) => Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: gradient),
          child: InkWell(
            onTap: () => _openList(TransactionFilter.month(ref.read(selectedMonthProvider), types: {type})),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 20, color: Money.page),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label, style: Money.button.copyWith(color: Money.page)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(amount == null ? '' : Money.rupees(amount), style: Money.number(24, weight: 800, color: Money.page)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _month(MonthlyFinancialSummary data, MonthlyFinancialSummary? before, CategoryStyles styles) {
    final now = DateTime.now();
    final current = MonthSpending(DateTime(data.year, data.month), data.events, now);
    if (current.running.last <= 0) return const SizedBox.shrink();
    final previous = before != null && before.events.any(isSpending)
        ? MonthSpending(DateTime(before.year, before.month), before.events, now)
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: MonthDial(spending: current, events: data.events, styles: styles, note: _comparison(current, previous)),
    );
  }

  String _comparison(MonthSpending current, MonthSpending? previous) {
    if (previous == null) return current.lastDay < current.daily.length ? 'so far' : 'in all';
    final isCurrent = current.lastDay < current.daily.length;
    final gap = current.runningOn(current.lastDay) - (isCurrent ? previous.runningOn(current.lastDay) : previous.running.last);
    final name = DateFormat('MMMM').format(previous.month);
    if (gap.abs() < 1) return 'the same as $name';
    return '${Money.rupees(gap.abs())} ${gap < 0 ? 'less' : 'more'} than $name${isCurrent ? ' by now' : ''}';
  }

  Widget _empty(MonthlyFinancialSummary data) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nothing recorded in ${DateFormat('MMMM').format(DateTime(data.year, data.month))}', style: Money.heading),
            const SizedBox(height: 4),
            Text('Import your bank SMS to fill in the past few months, or add a transaction yourself.', style: Money.caption),
            const SizedBox(height: 16),
            MoneyButton('Import bank SMS', icon: Icons.sms_outlined, onPressed: () => _onMenu(_MenuAction.sms)),
          ],
        ),
      );

  /// Only the newest few. Everything else is behind search and filters.
  Widget _latest(List<FinancialEvent> events, List<Account> accounts, CategoryStyles styles, bool contactsRead) {
    final byId = {for (final a in accounts) a.id: a};
    return Column(
      children: [
        for (final e in events.take(5))
          TransactionCard(
            e,
            style: styles.of(e.category),
            account: byId[e.sourceAccountId],
            contactsRead: contactsRead,
            showDate: true,
            onTap: () => _editTransaction(e),
          ),
        if (events.length > 5)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: MoneyButton('Search all ${events.length} this month', icon: Icons.search_rounded, primary: false, onPressed: () => _openList()),
          ),
      ],
    );
  }

  void _openList([TransactionFilter? filter]) {
    final month = ref.read(selectedMonthProvider);
    Navigator.push(context, SmoothPageRoute(page: TransactionsPage(filter ?? TransactionFilter.month(month))));
  }

  Future<void> _teach(UnreadMessage message) async {
    await Navigator.push(context, SmoothPageRoute(page: TeachPage(title: message.title, body: message.body)));
    _refresh();
  }
}

/// Without a starting figure, spending alone would show as a debt that isn't real.
bool _isUnset(Account a) =>
    a.statedBalanceAt == null && a.currentBalance <= 0 && (a.type != AccountType.creditCard || a.currentBalance == 0);

bool _isSpendable(Account a) =>
    a.type == AccountType.bankSavings || a.type == AccountType.cash || a.type == AccountType.upiLite;

/// Each account as a block of its own colour, with this month's money in and out underneath.
class _AccountCards extends StatelessWidget {
  final List<Account> accounts;
  final List<FinancialEvent> events;
  const _AccountCards(this.accounts, this.events);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, a) in accounts.indexed) ...[if (i > 0) const SizedBox(width: 12), _card(context, a)],
          ],
        ),
      );

  Widget _card(BuildContext context, Account a) {
    final color = accountColor(a);
    final ink = inkOn(color);
    final owed = a.type == AccountType.creditCard && a.currentBalance < 0;
    final wallet = a.type == AccountType.cash || a.type == AccountType.upiLite;
    var income = 0.0, spent = 0.0;
    for (final e in events) {
      final effect = AccountBalanceService.effectOn(a.id, e);
      effect > 0 ? income += effect : spent -= effect;
    }
    final details = [
      if (a.accountLast4 != null) '•• ${a.accountLast4}',
      if (a.statedBalanceAt != null) DateFormat('d MMM').format(a.statedBalanceAt!),
    ];
    return SizedBox(
      width: 272,
      child: Material(
        color: Money.page,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Money.raised, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => wallet ? CountSheet.show(context, a) : AccountSheet.show(context, account: a),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Ink(
                color: color,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(accountIcon(a), size: 24, color: ink),
                        const SizedBox(width: 12),
                        Expanded(child: Text(a.name, style: Money.body.copyWith(color: ink), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        if (details.isNotEmpty) Text(details.first, style: Money.number(14, color: ink)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_isUnset(a))
                      Text('Set balance', style: Money.title.copyWith(color: ink))
                    else
                      BigAmount(owed ? -a.currentBalance : a.currentBalance, size: 30, color: ink),
                    const SizedBox(height: 4),
                    Text(
                      owed ? 'Owed' : (a.statedBalanceAt == null ? 'Not confirmed' : 'Confirmed ${details.last}'),
                      style: Money.meta.copyWith(color: ink),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [_flow('In this month', income), _flow('Out this month', spent)]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _flow(String label, double amount) => Expanded(
        child: Column(
          children: [
            Text(label, style: Money.meta, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(Money.rupees(amount), style: Money.number(16))),
          ],
        ),
      );
}

/// Payments the app couldn't categorise. One tap tags it and remembers the payee.
class _Untagged extends StatelessWidget {
  final List<FinancialEvent> events;
  final CategoryStyles styles;
  final bool contactsRead;
  final void Function(FinancialEvent event, String category) onTag;
  const _Untagged(this.events, {required this.styles, required this.contactsRead, required this.onTag});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final e in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MoneyCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(e.payeeName, style: Money.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 12),
                        Text(Money.rupees(e.amount), style: Money.number(18)),
                      ],
                    ),
                    ContactLine(e, contactsRead: contactsRead),
                    Text(DateFormat('d MMM, h:mm a').format(e.timestamp), style: Money.meta),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final name in styles.names.take(5))
                          MoneyPill(name, styles.of(name).iconData, color: styles.of(name).color, onTap: () => onTag(e, name)),
                        MoneyPill('More', Icons.more_horiz_rounded, onTap: () async {
                          final name = await TagPicker.show(context, title: 'Tag ${e.payeeName}');
                          if (name != null) onTag(e, name);
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}

