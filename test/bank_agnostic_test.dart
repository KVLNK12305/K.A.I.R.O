import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/services/finance/payment_notification_parser.dart';

/// No bank names here on purpose: every way of writing each part, combined with every other.
void main() {
  const money = ['Rs.@', 'Rs @', 'Rs:@', 'Rs. @', 'INR @', 'INR@', '₹@', '₹ @', '@ INR', 'Rs.@/-'];
  const accounts = [
    'A/C XXXXXX1234', 'A/c *1234', 'a/c no. XX1234', 'A/C No:XX1234', 'Ac XXXX00001234', 'Acct XX1234', 'Account ending 1234',
    'account ending with 1234', 'your account **1234', 'a/c ...1234', 'A/c. x1234', 'A/C-1234', 'AC X1234',
    'a/c number 1234', 'SB A/c XX1234', 'account no.: XXXXXXXX1234',
  ];
  const balances = [
    'AvlBal:#', 'Avl Bal #', 'Avl Bal: #', 'Avail.bal #', 'Available Balance is #', 'Bal: #', 'Total Bal:#CR', 'Clr Bal #',
    'Aval Bal #', 'New balance: #', 'Closing Bal #', 'A/c balance #', 'Balance available: #', 'Avbl Bal- #', 'Updated Bal = #',
    'Available bal in a/c is #', 'Avl. Bal. #', 'Bal after txn #', '',
  ];
  // {m} amount, {a} account
  const spent = [
    '{m} Dr. from {a} and Cr. to shop@ybl.', '{m} debited from {a} to VPA shop@ybl.', '{a} debited by {m} for UPI to shop@ybl.',
    '{a} is debited with {m} on 22-12-26.', 'Your {a} has been debited for {m}.', '{m} withdrawn from {a} at ATM.',
    'Sent {m} from {a} to shop@ybl.', 'Paid {m} from {a} via UPI to shop@ybl.', '{a} Debited {m} on 22/12/26 by UPI.',
    'Txn of {m} done using {a}. Purchase at SHOP.', '{m} spent from {a} at SHOP.', '{m} deducted from {a} towards charges.',
    'DEBIT: {m} from {a}.', '{a}: Dr {m} on 22-12-26.', '{m} has been transferred from {a} to shop@ybl.',
    'UPI txn: {m} paid from {a} to shop@ybl.', '{m} was debited in {a}.', '{a} DR {m} 22/12/26.',
  ];
  const received = [
    '{m} Cr. to {a} from shop@ybl.', '{m} credited to {a} by NEFT.', '{a} credited with {m} on 22-12-26.',
    'Received {m} in {a} from shop@ybl.', '{a} has been credited for {m}.', '{m} deposited in {a}.', 'CREDIT: {m} to {a}.',
    '{a}: Cr {m} on 22-12-26.', '{m} has been added to {a}.', '{a} CR {m} 22/12/26.',
  ];

  final parser = PaymentNotificationParser();

  void check(List<String> patterns, String expected) {
    final failures = <String, int>{};
    final samples = <String, String>{};
    var count = 0;
    for (final p in patterns) {
      for (final m in money) {
        for (final a in accounts) {
          for (final b in balances) {
            final body = '${p.replaceAll('{m}', m.replaceAll('@', '1,250.50')).replaceAll('{a}', a)}'
                ' Ref 612345678901. ${b.replaceAll('#', m.replaceAll('@', '9,744.45'))}';
            final r = parser.parse(packageName: 'sms:XX-ANYBNK-S', title: 'XX-ANYBNK-S', body: body);
            final wrong = [
              if (r == null) 'not read' else ...[
                if (r.amount != 1250.50) 'amount',
                if (r.statedBalance != (b.isEmpty ? null : 9744.45)) 'balance',
                if (r.sourceAccountHint != 'XX1234') 'account',
                if (r.canonicalDirection != expected && !(r.isAtmWithdrawal || p.contains('transferred'))) 'direction',
              ],
            ];
            count++;
            for (final w in wrong) {
              for (final key in ['$w | text: $p', '$w | money: $m', '$w | account: $a', '$w | balance: $b']) {
                failures.update(key, (v) => v + 1, ifAbsent: () => 1);
                samples.putIfAbsent(key, () => body);
              }
            }
          }
        }
      }
    }
    final worst = failures.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    expect(worst.take(14).map((e) => '${e.value}/$count ${e.key}\n      ${samples[e.key]}').join('\n'), '');
  }

  test('spending, however the bank words it', () => check(spent, 'DEBIT'));
  test('money received, however the bank words it', () => check(received, 'CREDIT'));
}
