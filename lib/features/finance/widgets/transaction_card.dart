import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import '../../../core/models/account.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/services/finance/contact_service.dart';
import 'category_style.dart';
import 'money_style.dart';

class DayHeading extends StatelessWidget {
  final DateTime day;
  final double spent;
  const DayHeading(this.day, this.spent, {super.key});

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final weekday = day == today
        ? 'Today'
        : day == DateTime(today.year, today.month, today.day - 1)
            ? 'Yesterday'
            : DateFormat('EEEE').format(day);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          Expanded(child: Text('${DateFormat('d MMMM').format(day)}, $weekday', style: Money.caption)),
          if (spent > 0) Text('-${Money.rupees(spent)}', style: Money.number(15, color: Money.muted)),
        ],
      ),
    );
  }
}

class TransactionCard extends StatelessWidget {
  final FinancialEvent event;
  final CategoryStyle style;
  final Account? account;
  final bool contactsRead;

  /// For lists that aren't grouped by day.
  final bool showDate;
  final VoidCallback onTap;
  const TransactionCard(
    this.event, {
    required this.style,
    required this.account,
    required this.contactsRead,
    this.showDate = false,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final moved = event.type == FinancialEventType.transfer || event.isSelfTransfer;
    final (color, icon) = switch (event.type) {
      _ when moved => (Money.secondary, Icons.swap_horiz_rounded),
      FinancialEventType.inflow => (Money.received, Icons.south_west_rounded),
      FinancialEventType.investment => (Money.saved, Icons.trending_up_rounded),
      _ => (Money.text, Icons.north_east_rounded),
    };
    final amount = Money.rupees(event.amount);
    return MoneyRow(
      leading: event.needsReview ? RoundIcon(Icons.question_mark_rounded, Money.raised) : RoundIcon(moved ? icon : style.iconData, style.color),
      title: event.payeeName,
      subtitle: [
        event.needsReview ? 'No tag' : event.category,
        if (account != null) account!.name,
        if (event.foreignAmount != null) '${event.foreignCurrency} ${event.foreignAmount!.toStringAsFixed(2)}',
      ].join(' · '),
      below: ContactLine(event, contactsRead: contactsRead),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(event.type == FinancialEventType.inflow && !moved ? '+$amount' : amount, style: Money.figure.copyWith(color: color)),
          Text(DateFormat(showDate ? 'd MMM' : 'h:mm a').format(event.timestamp), style: Money.meta),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// Under a payee paid by phone number: whether they're in the user's contacts.
class ContactLine extends StatelessWidget {
  final FinancialEvent event;
  final bool contactsRead;
  const ContactLine(this.event, {super.key, required this.contactsRead});

  @override
  Widget build(BuildContext context) {
    final phone = event.phone;
    if (phone == null || !contactsRead) return const SizedBox.shrink();
    final known = event.contactName != null;
    final number = PayeeName.formatPhone(phone);
    final color = known ? Money.received : Money.spent;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(known ? Icons.person_rounded : Icons.person_off_outlined, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              known
                  ? 'In contacts, $number'
                  : (event.payeeName == number ? 'Not in contacts' : 'Not in contacts, $number'),
              style: Money.meta.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
