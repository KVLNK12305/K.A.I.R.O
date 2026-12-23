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
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DateFormat('d MMMM').format(day), style: Money.heading),
                Text(weekday, style: Money.meta),
              ],
            ),
          ),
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
    final (color, gradient, icon) = switch (event.type) {
      _ when moved => (Money.secondary, Money.purple, Icons.swap_horiz_rounded),
      FinancialEventType.inflow => (Money.received, Money.green, Icons.south_west_rounded),
      FinancialEventType.investment => (Money.saved, Money.purple, Icons.trending_up_rounded),
      _ => (Money.text, Money.white, Icons.north_east_rounded),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: MoneyCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: event.needsReview
                          ? const MoneyPill('No tag', Icons.sell_outlined)
                          : MoneyPill(event.category, style.iconData, color: style.color),
                    ),
                    if (account != null) ...[
                      const SizedBox(width: 8),
                      Flexible(child: MoneyPill(account!.name, accountIcon(account!))),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(event.payeeName, style: Money.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    Text(DateFormat(showDate ? 'd MMM, h:mm a' : 'h:mm a').format(event.timestamp), style: Money.meta),
                  ],
                ),
                ContactLine(event, contactsRead: contactsRead),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(gradient: gradient, shape: BoxShape.circle),
                      child: Icon(icon, size: 18, color: inkOn(gradient.colors.first)),
                    ),
                    const SizedBox(width: 12),
                    Flexible(child: BigAmount(event.amount, size: 22, color: color)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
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
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        children: [
          Icon(known ? Icons.person_rounded : Icons.person_off_outlined, size: 16, color: color),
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
