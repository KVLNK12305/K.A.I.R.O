import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import '../../core/services/finance/paise.dart';
import '../../core/models/account.dart';
import '../../core/models/financial_event.dart';
import '../../core/services/finance/money_export.dart';
import '../../core/services/finance/money_settings.dart';
import '../../core/services/financial_ledger_service.dart';
import 'widgets/category_style.dart';
import 'widgets/money_charts.dart' show CategoryList, isSpending;
import 'widgets/money_motion.dart';
import 'widgets/money_sheets.dart';
import 'widgets/money_style.dart';
import 'widgets/transaction_card.dart';
import 'widgets/transaction_filter.dart';

export 'widgets/transaction_filter.dart';

const _types = [
  (FinancialEventType.outflow, 'Spent'),
  (FinancialEventType.inflow, 'Received'),
  (FinancialEventType.transfer, 'Moved'),
  (FinancialEventType.investment, 'Invested'),
];

/// Every transaction, found by search and filters.
class TransactionsPage extends ConsumerStatefulWidget {
  final TransactionFilter initial;
  const TransactionsPage(this.initial, {super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  late TransactionFilter _filter = widget.initial;
  late final _search = TextEditingController(text: widget.initial.text);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set(TransactionFilter f) => setState(() => _filter = f);

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allTransactionsProvider);
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    final contactsRead = ref.watch(contactsAllowedProvider).value ?? false;
    final byId = {for (final a in accounts) a.id: a};
    final found = _filter.apply(all.value ?? const []);

    final rows = <Widget>[];
    DateTime? day;
    for (final (i, e) in found.indexed) {
      final date = DateUtils.dateOnly(e.timestamp);
      if (!_filter.largestFirst && date != day) {
        day = date;
        final spent = found.skip(i).takeWhile((x) => DateUtils.isSameDay(x.timestamp, date)).where(isSpending);
        rows.add(DayHeading(date, sumMoney(spent.map((x) => x.amount))));
      }
      rows.add(TransactionCard(
        e,
        style: styles.of(e.category),
        account: byId[e.sourceAccountId] ?? byId[e.destinationAccountId],
        contactsRead: contactsRead,
        showDate: _filter.largestFirst,
        onTap: () => TransactionSheet.show(context, event: e, accounts: accounts),
      ));
    }

    return Scaffold(
      backgroundColor: Money.page,
      body: SafeArea(
        child: Center(
         child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Back',
                    icon: Icon(Icons.arrow_back_rounded, color: Money.text),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  ),
                  Expanded(
                    child: MoneyField(
                      controller: _search,
                      label: 'Search name, tag, amount or number',
                      onChanged: (v) => _set(_filter.copyWith(text: v)),
                    ),
                  ),
                ],
              ),
            ),
            _pills(accounts, styles, contactsRead),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              child: Row(
                children: [
                  Expanded(child: _summary(found)),
                  IconButton(
                    tooltip: 'By tag',
                    onPressed: found.any(isSpending) ? () => _byTag(found, styles) : null,
                    icon: const Icon(Icons.pie_chart_outline_rounded, size: 20),
                    color: Money.text,
                    disabledColor: Money.hairline,
                  ),
                  IconButton(
                    tooltip: 'Export as CSV',
                    onPressed: found.isEmpty ? null : () => _export(found, accounts),
                    icon: const Icon(Icons.ios_share_rounded, size: 20),
                    color: Money.text,
                    disabledColor: Money.hairline,
                  ),
                ],
              ),
            ),
            Expanded(
              child: all.isLoading && !all.hasValue
                  ? const Padding(padding: EdgeInsets.all(16), child: SingleChildScrollView(child: SkeletonRows(8)))
                  : all.hasError
                      ? Center(child: Text('Couldn’t load transactions: ${all.error}', style: Money.caption))
                      : found.isEmpty
                          ? _nothing()
                          : ListView.builder(
                              padding: const EdgeInsets.only(top: 8, bottom: 32),
                              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: rows.length,
                              itemBuilder: (_, i) => rows[i],
                            ),
            ),
          ],
        ),
         ),
         ),
      ),
    );
  }

  Widget _summary(List<FinancialEvent> found) {
    final spent = sumMoney(found.where(isSpending).map((e) => e.amount));
    final received = sumMoney(found
        .where((e) => TransactionFilter.kindOf(e) == FinancialEventType.inflow)
        .map((e) => e.amount));
    return Wrap(
      spacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('${found.length} ${found.length == 1 ? 'transaction' : 'transactions'}', style: Money.button),
        if (spent > 0) Text('${Money.rupees(spent)} spent', style: Money.number(14, weight: 600, color: Money.secondary)),
        if (received > 0) Text('${Money.rupees(received)} received', style: Money.number(14, weight: 600, color: Money.received)),
      ],
    );
  }

  void _byTag(List<FinancialEvent> found, CategoryStyles styles) {
    final byTag = <String, double>{};
    for (final e in found.where(isSpending)) {
      byTag.update(e.category, (v) => addMoney(v, e.amount), ifAbsent: () => e.amount);
    }
    showMoneySheet<String>(
      context,
      title: 'Spending by tag',
      child: Builder(builder: (ctx) => CategoryList(byTag, styles: styles, onOpen: (name) => Navigator.pop(ctx, name))),
    ).then((name) {
      if (name != null && mounted) _set(_filter.copyWith(tags: {name}, untagged: false));
    });
  }

  Future<void> _export(List<FinancialEvent> found, List<Account> accounts) async {
    try {
      final path = await FilePicker.saveFile(
        fileName: 'money_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.csv',
        mimeType: 'text/csv',
        bytes: utf8.encode(transactionsCsv(found, accounts)),
      );
      if (mounted && path != null) showMoneyMessage(context, 'Saved ${found.length} transactions');
    } catch (e) {
      if (mounted) showMoneyMessage(context, 'Couldn’t save the file: $e');
    }
  }

  Widget _nothing() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Nothing matches', style: Money.heading),
              const SizedBox(height: 16),
              if (_filter.range != null)
                MoneyButton('Search all dates', onPressed: () => _set(_filter.copyWith(range: () => null)))
              else if (_filter.isActive || _filter.text.isNotEmpty)
                MoneyButton('Clear filters', onPressed: _clear),
            ],
          ),
        ),
      );

  void _clear() {
    _search.clear();
    _set(TransactionFilter(largestFirst: _filter.largestFirst));
  }

  Widget _pills(List<Account> accounts, CategoryStyles styles, bool contactsRead) {
    final f = _filter;
    String several(Iterable<String> names, String none) =>
        names.isEmpty ? none : (names.length == 1 ? names.first : '${names.first} +${names.length - 1}');
    final pills = [
      if (f.isActive) MoneyPill('Clear', Icons.close_rounded, onTap: _clear),
      _pill(_rangeLabel(f.range), Icons.calendar_today_outlined, f.range != null, _pickDates),
      _pill(several([for (final (t, l) in _types) if (f.types.contains(t)) l], 'Type'), Icons.swap_vert_rounded,
          f.types.isNotEmpty, _pickTypes),
      _pill(f.untagged ? 'No tag' : several(f.tags, 'Tag'), Icons.sell_outlined, f.tags.isNotEmpty || f.untagged,
          () => _pickTags(styles)),
      if (accounts.length > 1)
        _pill(several([for (final a in accounts) if (f.accounts.contains(a.id)) a.name], 'Account'),
            Icons.account_balance_outlined, f.accounts.isNotEmpty, () => _pickAccounts(accounts)),
      _pill(_amountLabel(f), Icons.currency_rupee_rounded, f.min != null || f.max != null, _pickAmount),
      if (contactsRead)
        _pill(
          switch (f.contact) {
            null => 'Contacts',
            ContactFilter.known => 'In contacts',
            ContactFilter.unknown => 'Not in contacts',
          },
          Icons.person_outline_rounded,
          f.contact != null,
          _pickContact,
        ),
      _pill(f.largestFirst ? 'Largest first' : 'Newest first', Icons.sort_rounded, f.largestFirst,
          () => _set(f.copyWith(largestFirst: !f.largestFirst))),
    ];
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: pills.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Center(child: pills[i]),
      ),
    );
  }

  Widget _pill(String label, IconData icon, bool on, VoidCallback onTap) =>
      Semantics(selected: on, child: MoneyPill(label, icon, color: on ? Money.accent : null, onTap: onTap));

  static String _rangeLabel(DateTimeRange? r) {
    if (r == null) return 'All dates';
    if (r == TransactionFilter.monthRange(MoneyMonth.of(r.start))) {
      return MoneyMonth.label(MoneyMonth.of(r.start));
    }
    final day = DateFormat('d MMM');
    return r.start == r.end ? day.format(r.start) : '${day.format(r.start)} – ${day.format(r.end)}';
  }

  static String _amountLabel(TransactionFilter f) => switch ((f.min, f.max)) {
        (null, null) => 'Amount',
        (final a?, null) => 'Over ${Money.rupees(a)}',
        (null, final b?) => 'Under ${Money.rupees(b)}',
        (final a?, final b?) => '${Money.rupees(a)} – ${Money.rupees(b)}',
      };

  Future<void> _pickDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final month = MoneyMonth.of(today);
    final choices = <(String, DateTimeRange?)>[
      ('This month', TransactionFilter.monthRange(month)),
      ('Last month', TransactionFilter.monthRange(DateTime(month.year, month.month - 1))),
      ('Last 7 days', DateTimeRange(start: DateTime(today.year, today.month, today.day - 6), end: today)),
      ('Last 3 months', DateTimeRange(start: DateTime(today.year, today.month - 3, today.day), end: today)),
      ('This year', DateTimeRange(start: DateTime(today.year), end: today)),
      ('All dates', null),
    ];
    final picked = await showMoneySheet<int>(
      context,
      title: 'Dates',
      child: Builder(
        builder: (ctx) => MoneyChoices<int>(
          options: [for (final (i, c) in choices.indexed) (i, c.$1), (-1, 'Choose dates')],
          selected: choices.indexWhere((c) => c.$2 == _filter.range),
          onSelected: (i) => Navigator.pop(ctx, i),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked >= 0) return _set(_filter.copyWith(range: () => choices[picked].$2));
    final range = await showDateRangePicker(
        context: context, firstDate: DateTime(2015), lastDate: today, initialDateRange: _filter.range?.end.isAfter(today) ?? true ? null : _filter.range);
    if (range != null && mounted) _set(_filter.copyWith(range: () => range));
  }

  /// A sheet where several can be on at once. Changes show straight away behind it.
  Future<void> _pickMany(String title, List<Widget> Function(void Function(TransactionFilter) set) pills) => showMoneySheet<void>(
        context,
        title: title,
        child: StatefulBuilder(
          builder: (ctx, redraw) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(spacing: 8, runSpacing: 8, children: pills((f) {
                _set(f);
                redraw(() {});
              })),
              const SizedBox(height: 24),
              MoneyButton('Done', gradient: Money.green, onPressed: () => Navigator.pop(ctx)),
            ],
          ),
        ),
      );

  static Set<T> _toggle<T>(Set<T> set, T value) => set.contains(value) ? ({...set}..remove(value)) : {...set, value};

  void _pickTypes() => _pickMany('Type', (set) => [
        for (final (type, label) in _types)
          _pill(label, switch (type) {
            FinancialEventType.outflow => Icons.north_east_rounded,
            FinancialEventType.inflow => Icons.south_west_rounded,
            FinancialEventType.transfer => Icons.swap_horiz_rounded,
            FinancialEventType.investment => Icons.trending_up_rounded,
          }, _filter.types.contains(type), () => set(_filter.copyWith(types: _toggle(_filter.types, type)))),
      ]);

  void _pickTags(CategoryStyles styles) => _pickMany('Tags', (set) => [
        for (final name in {...styles.names, ..._filter.tags})
          MoneyPill(name, styles.of(name).iconData,
              color: _filter.tags.contains(name) ? styles.of(name).color : null,
              onTap: () => set(_filter.copyWith(tags: _toggle(_filter.tags, name), untagged: false))),
        _pill('No tag', Icons.sell_outlined, _filter.untagged,
            () => set(_filter.copyWith(untagged: !_filter.untagged, tags: const {}))),
      ]);

  void _pickAccounts(List<Account> accounts) => _pickMany('Accounts', (set) => [
        for (final a in accounts)
          MoneyPill(a.accountLast4 == null ? a.name : '${a.name} •• ${a.accountLast4}', accountIcon(a),
              color: _filter.accounts.contains(a.id) ? accountColor(a) : null,
              onTap: () => set(_filter.copyWith(accounts: _toggle(_filter.accounts, a.id)))),
      ]);

  void _pickContact() => _pickMany('Contacts', (set) => [
        for (final (value, label, icon) in const [
          (ContactFilter.known, 'In contacts', Icons.person_rounded),
          (ContactFilter.unknown, 'Not in contacts', Icons.person_off_outlined),
        ])
          _pill(label, icon, _filter.contact == value,
              () => set(_filter.copyWith(contact: () => _filter.contact == value ? null : value))),
      ]);

  Future<void> _pickAmount() async {
    final range = await showMoneySheet<(double?, double?)>(
      context,
      title: 'Amount',
      child: _AmountRange(_filter.min, _filter.max),
    );
    if (range != null && mounted) _set(_filter.copyWith(min: () => range.$1, max: () => range.$2));
  }
}

class _AmountRange extends StatefulWidget {
  final double? min;
  final double? max;
  const _AmountRange(this.min, this.max);

  @override
  State<_AmountRange> createState() => _AmountRangeState();
}

class _AmountRangeState extends State<_AmountRange> {
  late final _min = TextEditingController(text: widget.min?.toStringAsFixed(0) ?? '');
  late final _max = TextEditingController(text: widget.max?.toStringAsFixed(0) ?? '');
  String? _error;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _done() {
    final min = parseAmount(_min.text), max = parseAmount(_max.text);
    if (min != null && max != null && min > max) {
      setState(() => _error = 'This is less than the lowest amount');
      return;
    }
    Navigator.pop(context, (min, max));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyField(controller: _min, label: 'From', amount: true, autofocus: true),
          const SizedBox(height: 12),
          MoneyField(controller: _max, label: 'To', amount: true, error: _error),
          const SizedBox(height: 24),
          MoneyButton('Done', gradient: Money.green, onPressed: _done),
        ],
      );
}
