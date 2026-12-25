import 'package:material_ui/material_ui.dart' show DateTimeRange, DateUtils;
import '../../../core/models/financial_event.dart';
import '../../../core/services/finance/contact_service.dart';
import '../../../core/services/finance/money_settings.dart';

enum ContactFilter { known, unknown }

/// Which transactions to show. Empty sets mean "any".
class TransactionFilter {
  final String text;

  /// Whole days, both ends included. Null means all time.
  final DateTimeRange? range;
  final Set<FinancialEventType> types;
  final Set<String> tags;
  final Set<int> accounts;
  final ContactFilter? contact;
  final bool untagged;
  final double? min;
  final double? max;
  final bool largestFirst;

  const TransactionFilter({
    this.text = '',
    this.range,
    this.types = const {},
    this.tags = const {},
    this.accounts = const {},
    this.contact,
    this.untagged = false,
    this.min,
    this.max,
    this.largestFirst = false,
  });

  factory TransactionFilter.month(DateTime month, {Set<FinancialEventType> types = const {}, Set<String> tags = const {}}) =>
      TransactionFilter(range: monthRange(month), types: types, tags: tags);

  static DateTimeRange monthRange(DateTime m) => DateTimeRange(start: MoneyMonth.start(m), end: MoneyMonth.lastDay(m));

  TransactionFilter copyWith({
    String? text,
    DateTimeRange? Function()? range,
    Set<FinancialEventType>? types,
    Set<String>? tags,
    Set<int>? accounts,
    ContactFilter? Function()? contact,
    bool? untagged,
    double? Function()? min,
    double? Function()? max,
    bool? largestFirst,
  }) =>
      TransactionFilter(
        text: text ?? this.text,
        range: range == null ? this.range : range(),
        types: types ?? this.types,
        tags: tags ?? this.tags,
        accounts: accounts ?? this.accounts,
        contact: contact == null ? this.contact : contact(),
        untagged: untagged ?? this.untagged,
        min: min == null ? this.min : min(),
        max: max == null ? this.max : max(),
        largestFirst: largestFirst ?? this.largestFirst,
      );

  static FinancialEventType kindOf(FinancialEvent e) => e.isSelfTransfer ? FinancialEventType.transfer : e.type;

  bool matches(FinancialEvent e) {
    if (range != null) {
      final day = DateUtils.dateOnly(e.timestamp);
      if (day.isBefore(range!.start) || day.isAfter(range!.end)) return false;
    }
    if (types.isNotEmpty && !types.contains(kindOf(e))) return false;
    if (tags.isNotEmpty && !tags.contains(e.category)) return false;
    if (accounts.isNotEmpty && !accounts.contains(e.sourceAccountId) && !accounts.contains(e.destinationAccountId)) {
      return false;
    }
    if (untagged && !e.needsReview) return false;
    if (contact != null && (e.phone == null || (contact == ContactFilter.known) != (e.contactName != null))) return false;
    if (min != null && e.amount < min!) return false;
    if (max != null && e.amount > max!) return false;
    return _matchesText(e);
  }

  bool _matchesText(FinancialEvent e) {
    final query = text.trim().toLowerCase();
    if (query.isEmpty) return true;
    final amount = e.amount == e.amount.roundToDouble() ? e.amount.toStringAsFixed(0) : e.amount.toStringAsFixed(2);
    final number = query.replaceAll(RegExp(r'[₹,\s]'), '');
    if (RegExp(r'^\d+(?:\.\d+)?$').hasMatch(number)) {
      // Short numbers are amounts. Longer ones can also be a phone or reference number.
      return amount.startsWith(number) ||
          (number.length >= 4 && ((e.phone?.contains(number) ?? false) || (e.referenceNumber?.contains(number) ?? false)));
    }
    final haystack = '${e.payeeName} ${e.merchantOrEntity} ${e.vpaOrMerchant} ${e.category} '
            '${e.source == 'SMS' || e.source == 'NOTIFICATION' ? '' : e.notes}'
        .toLowerCase();
    return query.split(RegExp(r'\s+')).every(haystack.contains);
  }

  List<FinancialEvent> apply(List<FinancialEvent> events) {
    final found = events.where(matches).toList();
    found.sort((a, b) => largestFirst ? b.amount.compareTo(a.amount) : b.timestamp.compareTo(a.timestamp));
    return found;
  }

  /// Filters other than the search text, for "Clear".
  bool get isActive =>
      range != null || types.isNotEmpty || tags.isNotEmpty || accounts.isNotEmpty || contact != null || untagged || min != null || max != null;
}
