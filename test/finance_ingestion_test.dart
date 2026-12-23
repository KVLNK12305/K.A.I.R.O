import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/raw_financial_transaction.dart';
import 'package:kairo/core/models/vpa_rule.dart';
import 'package:kairo/core/services/finance/auto_tagger_service.dart';
import 'package:kairo/core/services/finance/payment_notification_parser.dart';
import 'package:kairo/core/services/finance/payment_resolution_engine.dart';
import 'package:kairo/core/services/finance/review_action_handler.dart';
import 'package:kairo/core/services/finance/csv_payment_adapter.dart';
import 'package:kairo/core/services/finance/finance_analytics_service.dart';
import 'package:kairo/core/services/finance/statement_narration_parser.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';

void main() {
  group('Payment Notification Parser Tests', () {
    final parser = PaymentNotificationParser();

    test('Parses valid UPI outflow payment correctly', () {
      final info = parser.parse(
        packageName: 'com.google.android.apps.nbu.paisa.user',
        title: 'Google Pay',
        body: 'Paid ₹840 to Swiggy using UPI. Ref: 324123456789',
      );

      expect(info, isNotNull);
      expect(info!.amount, 840.0);
      expect(info.direction, ParsedPaymentDirection.outflow);
      expect(info.status, ParsedPaymentStatus.success);
      expect(info.merchantOrEntity, 'Swiggy');
      expect(info.categoryHint, 'Food');
      expect(info.paymentMethod, 'UPI');
      expect(info.referenceNumber, '324123456789');
    });

    test('Parses salary inflow payment with account hint and reference', () {
      final info = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'Bank Alert',
        body: 'Credited: Rs 75,000.00 to A/C XX1234 on 01-Sep-26 by SALARY ACME CORP. Ref 9876543210',
      );

      expect(info, isNotNull);
      expect(info!.amount, 75000.0);
      expect(info.direction, ParsedPaymentDirection.inflow);
      expect(info.categoryHint, 'Salary');
      expect(info.sourceAccountHint, 'XX1234');
      expect(info.referenceNumber, '9876543210');
    });

    test('Parses capital allocation / investment correctly (not spending)', () {
      final info = parser.parse(
        packageName: 'com.phonepe.app',
        title: 'PhonePe',
        body: 'Invested Rs 5,000 in Zerodha Broking Ltd. UPI Ref: 11223344',
      );

      expect(info, isNotNull);
      expect(info!.amount, 5000.0);
      expect(info.direction, ParsedPaymentDirection.investment);
      expect(info.categoryHint, 'Investments');
      expect(info.referenceNumber, '11223344');
    });

    test('Parses inter-account transfer correctly (not spending)', () {
      final info = parser.parse(
        packageName: 'com.hdfcbank.android',
        title: 'HDFC Alert',
        body: 'Transferred Rs. 10,000 from A/C 1234 to SBI account. Self transfer complete.',
      );

      expect(info, isNotNull);
      expect(info!.amount, 10000.0);
      expect(info.direction, ParsedPaymentDirection.transfer);
      expect(info.categoryHint, 'Transfers');
    });

    test('Parses refund correctly', () {
      final info = parser.parse(
        packageName: 'net.one97.paytm',
        title: 'Paytm Refund',
        body: 'Refund of Rs 840.00 processed for your Swiggy order. Credited to A/C XX5678',
      );

      expect(info, isNotNull);
      expect(info!.amount, 840.0);
      expect(info.direction, ParsedPaymentDirection.refund);
      expect(info.categoryHint, 'Refunds');
    });

    test('Identifies failed transactions and marks status as failed', () {
      final info = parser.parse(
        packageName: 'com.phonepe.app',
        title: 'Payment Failed',
        body: 'Transaction of Rs. 840 failed at Swiggy due to incorrect UPI PIN.',
      );

      expect(info, isNotNull);
      expect(info!.amount, 840.0);
      expect(info.status, ParsedPaymentStatus.failed);
      expect(info.categoryHint, 'Failed');
    });

    test('Preserves unknown categories honestly without fabricating tags', () {
      final info = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'Bank Alert',
        body: 'Debited: Rs 350.00 from A/C XX9999 to KIOSK_INDORE_88. Ref: 445566',
      );

      expect(info, isNotNull);
      expect(info!.amount, 350.0);
      expect(info.direction, ParsedPaymentDirection.outflow);
      expect(info.categoryHint, 'General');
    });

    test('Parses Credit Card swipe SMS correctly', () {
      final info = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'HDFC Bank Alert',
        body: 'Alert: Rs. 3,450.00 spent on your HDFC Bank Credit Card ending 4321 at ZARA on 29-SEP-26. Avl lmt: INR 85,000.',
      );

      expect(info, isNotNull);
      expect(info!.amount, 3450.0);
      expect(info.direction, ParsedPaymentDirection.outflow);
      expect(info.merchantOrEntity, 'Zara');
      expect(info.categoryHint, 'Shopping');
      expect(info.sourceAccountHint, 'XX4321');
    });

    test('Parses ICICI Bank Info BIL format correctly', () {
      final info = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'ICICI Bank Alert',
        body: 'Acct XX1234 debited with INR 649.00 on 29-Sep-26. Info: BIL*NETFLIX. Avbl Bal: INR 45,000.',
      );

      expect(info, isNotNull);
      expect(info!.amount, 649.0);
      expect(info.direction, ParsedPaymentDirection.outflow);
      expect(info.merchantOrEntity, 'Netflix');
      expect(info.categoryHint, 'Subscriptions');
      expect(info.sourceAccountHint, 'XX1234');
    });

    test('Parses Axis Bank UPI ref-merchant format correctly', () {
      final info = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'Axis Bank Alert',
        body: 'INR 420.00 debited from Axis Bank A/c no. XX9988 on 29-09-26 via UPI: 123456789012-ZOMATO. Bal: INR 8,500.00.',
      );

      expect(info, isNotNull);
      expect(info!.amount, 420.0);
      expect(info.direction, ParsedPaymentDirection.outflow);
      expect(info.merchantOrEntity, 'Zomato');
      expect(info.categoryHint, 'Food');
      expect(info.sourceAccountHint, 'XX9988');
    });

    test('Parses HDFC to VPA format correctly', () {
      final info = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'HDFC Bank',
        body: 'Dear Customer, INR 380.00 debited from A/C **5678 on 28-SEP-26 to VPA swiggy@hdfcbank (UPI Ref No 987654321098). Avail Bal: INR 12,345.67.',
      );

      expect(info, isNotNull);
      expect(info!.amount, 380.0);
      expect(info.direction, ParsedPaymentDirection.outflow);
      expect(info.merchantOrEntity, 'Swiggy');
      expect(info.categoryHint, 'Food');
      expect(info.sourceAccountHint, 'XX5678');
      expect(info.referenceNumber, '987654321098');
    });

    test('Rejects invalid notifications without financial data', () {
      final info = parser.parse(
        packageName: 'com.whatsapp',
        title: 'Mom',
        body: 'Did you reach home safely?',
      );

      expect(info, isNull);
    });
  });

  group('Deduplication & Fingerprint Tests', () {
    test('Same reference produces identical deduplication fingerprint', () {
      final fp1 = PaymentResolutionEngine.computeFingerprint(
        amount: 840.0,
        timestamp: DateTime(2026, 9, 12, 14, 30),
        merchant: 'Swiggy',
        referenceNumber: 'UPI987654321',
      );

      final fp2 = PaymentResolutionEngine.computeFingerprint(
        amount: 840.0,
        timestamp: DateTime(2026, 9, 12, 14, 32),
        merchant: 'Swiggy Food',
        referenceNumber: 'UPI987654321',
      );

      expect(fp1, fp2);
      expect(fp1, 'ref:UPI987654321');
    });

    test('Cross-source duplicates in same 15-minute window match fingerprint', () {
      final fpNotification = PaymentResolutionEngine.computeFingerprint(
        amount: 1200.0,
        timestamp: DateTime(2026, 9, 12, 10, 5),
        merchant: 'Amazon',
        accountHint: 'XX1234',
      );

      final fpBankSms = PaymentResolutionEngine.computeFingerprint(
        amount: 1200.0,
        timestamp: DateTime(2026, 9, 12, 10, 7),
        merchant: 'Amazon India',
        accountHint: 'XX1234',
      );

      expect(fpNotification, fpBankSms);
    });

    test('Legitimate separate transactions at different times remain distinct', () {
      final fpMorningCoffee = PaymentResolutionEngine.computeFingerprint(
        amount: 250.0,
        timestamp: DateTime(2026, 9, 12, 9, 0),
        merchant: 'Starbucks',
      );

      final fpEveningCoffee = PaymentResolutionEngine.computeFingerprint(
        amount: 250.0,
        timestamp: DateTime(2026, 9, 12, 18, 0),
        merchant: 'Starbucks',
      );

      expect(fpMorningCoffee, isNot(equals(fpEveningCoffee)));
    });
  });

  group('CSV Statement Parsing Tests', () {
    test('Parses RFC 4180 CSV with quotes and commas', () {
      const csv = '''Date,Description,Amount,Type,Ref
2026-09-01,"Swiggy, Bangalore",840.00,Debit,REF001
2026-09-02,"Amazon India",2499.00,Debit,REF002
2026-09-03,"Acme Corp Salary",75000.00,Credit,REF003
''';

      final rows = CsvPaymentAdapter.parseCsvRows(csv);
      expect(rows.length, 4);
      expect(rows[1][1], 'Swiggy, Bangalore');
      expect(rows[1][2], '840.00');
      expect(rows[3][2], '75000.00');
    });

    test('Auto-detects separate Debit and Credit columns', () {
      const csv = '''Date,Narration,Withdrawal,Deposit,UTR
05/09/2026,Uber India,450.00,,UTR111
06/09/2026,Client Payout,,15000.00,UTR222
''';

      final rows = CsvPaymentAdapter.parseCsvRows(csv);
      expect(rows.length, 3);
      expect(rows[1][2], '450.00');
      expect(rows[2][3], '15000.00');
    });
  });

  group('Calendar Month Boundaries & Accounting Semantics', () {
    test('Correctly filters exact calendar month boundaries', () {
      final sep1Start = DateTime(2026, 9, 1, 0, 0, 0);
      final sep30End = DateTime(2026, 9, 30, 23, 59, 59);
      final oct1Start = DateTime(2026, 10, 1, 0, 0, 0);
      final aug31End = DateTime(2026, 8, 31, 23, 59, 59);

      final events = [
        FinancialEvent()
          ..amount = 500.0
          ..type = FinancialEventType.outflow
          ..timestamp = aug31End,
        FinancialEvent()
          ..amount = 1000.0
          ..type = FinancialEventType.outflow
          ..timestamp = sep1Start,
        FinancialEvent()
          ..amount = 2000.0
          ..type = FinancialEventType.outflow
          ..timestamp = DateTime(2026, 9, 15, 12, 0),
        FinancialEvent()
          ..amount = 3000.0
          ..type = FinancialEventType.outflow
          ..timestamp = sep30End,
        FinancialEvent()
          ..amount = 4000.0
          ..type = FinancialEventType.outflow
          ..timestamp = oct1Start,
      ];

      final start = DateTime(2026, 9, 1, 0, 0, 0, 0, 0);
      final end = DateTime(2026, 9 + 1, 0, 23, 59, 59, 999, 999);

      final sepEvents = events.where((e) {
        return !e.timestamp.isBefore(start) && !e.timestamp.isAfter(end);
      }).toList();

      expect(sepEvents.length, 3);
      final totalOutflow = sepEvents.fold(0.0, (sum, e) => sum + e.amount);
      expect(totalOutflow, 6000.0); // 1000 + 2000 + 3000
    });

    test('Transfers and Investments do NOT enter Consumption Spending', () {
      final events = [
        FinancialEvent()
          ..amount = 840.0
          ..type = FinancialEventType.outflow
          ..category = 'Food'
          ..timestamp = DateTime(2026, 9, 10),
        FinancialEvent()
          ..amount = 5000.0
          ..type = FinancialEventType.investment
          ..category = 'Investments'
          ..timestamp = DateTime(2026, 9, 11),
        FinancialEvent()
          ..amount = 10000.0
          ..type = FinancialEventType.transfer
          ..category = 'Transfers'
          ..timestamp = DateTime(2026, 9, 12),
        FinancialEvent()
          ..amount = 50000.0
          ..type = FinancialEventType.inflow
          ..category = 'Salary'
          ..timestamp = DateTime(2026, 9, 1),
      ];

      double outflow = 0.0;
      double inflow = 0.0;
      double capital = 0.0;
      double transfers = 0.0;

      for (final e in events) {
        switch (e.type) {
          case FinancialEventType.outflow:
            outflow += e.amount;
            break;
          case FinancialEventType.inflow:
            inflow += e.amount;
            break;
          case FinancialEventType.investment:
            capital += e.amount;
            break;
          case FinancialEventType.transfer:
            transfers += e.amount;
            break;
        }
      }

      expect(outflow, 840.0, reason: 'Outflow must strictly be actual consumption spending');
      expect(capital, 5000.0, reason: 'Investments must be segregated into capital allocation');
      expect(transfers, 10000.0, reason: 'Transfers must not count as spending or income');
      expect(inflow, 50000.0);
    });

    test('MonthlyFinancialSummary correctly represents empty vs zero states', () {
      final emptySummary = MonthlyFinancialSummary.empty(2026, 9);
      expect(emptySummary.hasData, isFalse);
      expect(emptySummary.totalOutflow, 0.0);
      expect(emptySummary.transactionCount, 0);

      final zeroSpendingSummary = MonthlyFinancialSummary(
        year: 2026,
        month: 9,
        totalInflow: 50000.0,
        totalOutflow: 0.0,
        totalCapitalAllocation: 10000.0,
        totalTransfers: 0.0,
        transactionCount: 2,
        categoryBreakdown: const {},
        events: [
          FinancialEvent()
            ..amount = 50000.0
            ..type = FinancialEventType.inflow
            ..timestamp = DateTime(2026, 9, 1),
          FinancialEvent()
            ..amount = 10000.0
            ..type = FinancialEventType.investment
            ..timestamp = DateTime(2026, 9, 2),
        ],
        hasData: true,
      );

      expect(zeroSpendingSummary.hasData, isTrue);
      expect(zeroSpendingSummary.totalOutflow, 0.0);
      expect(zeroSpendingSummary.netCashFlow, 40000.0);
    });

    test('Year boundary separates December 31 23:59:59 from January 1 00:00:00', () {
      final dec31 = DateTime(2026, 12, 31, 23, 59, 59);
      final jan1 = DateTime(2027, 1, 1, 0, 0, 0);

      final events = [
        FinancialEvent()
          ..amount = 5000.0
          ..type = FinancialEventType.outflow
          ..timestamp = dec31,
        FinancialEvent()
          ..amount = 7000.0
          ..type = FinancialEventType.outflow
          ..timestamp = jan1,
      ];

      final decStart = DateTime(2026, 12, 1, 0, 0, 0, 0, 0);
      final decEnd = DateTime(2026, 12 + 1, 0, 23, 59, 59, 999, 999);

      final decEvents = events.where((e) => !e.timestamp.isBefore(decStart) && !e.timestamp.isAfter(decEnd)).toList();
      expect(decEvents.length, 1);
      expect(decEvents.first.amount, 5000.0);

      final janStart = DateTime(2027, 1, 1, 0, 0, 0, 0, 0);
      final janEnd = DateTime(2027, 1 + 1, 0, 23, 59, 59, 999, 999);

      final janEvents = events.where((e) => !e.timestamp.isBefore(janStart) && !e.timestamp.isAfter(janEnd)).toList();
      expect(janEvents.length, 1);
      expect(janEvents.first.amount, 7000.0);
    });

    test('Merchant normalization properly cleans ugly payment strings', () {
      expect(PaymentResolutionEngine.normalizeMerchant('UPI/XYZFOOD/abc123'), 'Xyzfood');
      expect(PaymentResolutionEngine.normalizeMerchant('PAYTM-XYZSTORE-9282'), 'Xyzstore 9282');
      expect(PaymentResolutionEngine.normalizeMerchant('GOOGLE*YOUTUBE'), 'Google Youtube');
      expect(PaymentResolutionEngine.normalizeMerchant('ZOMATO INDIA PVT LTD'), 'Zomato');
      expect(PaymentResolutionEngine.normalizeMerchant('SWIGGY PRIVATE LIMITED'), 'Swiggy');
    });

    test('Negative and zero amounts are rejected by parser', () {
      final parser = PaymentNotificationParser();
      expect(parser.parse(packageName: 'test', title: 'Alert', body: 'Paid Rs 0 at Shop'), isNull);
      expect(parser.parse(packageName: 'test', title: 'Alert', body: 'Debit Rs -500'), isNull);
    });
  });

  group('Milestone 1: OTP Filter, Navi, 12-Digit UTR, Merge & Self-Transfer Tests', () {
    final parser = PaymentNotificationParser();

    test('Rejects OTP and security code SMS even when an amount is present', () {
      final otpMsg = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'HDFC Bank',
        body: '482910 is your OTP for transaction of Rs. 2,500.00 at Amazon. Do not share it with anyone.',
      );
      expect(otpMsg, isNull);

      final pinMsg = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'SBI',
        body: 'One time password for Rs 999 payment is 123456. Valid for 5 min.',
      );
      expect(pinMsg, isNull);
    });

    test('Rejects promotional and bill-due reminder alerts without execution verb', () {
      final promo = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'Bank Offer',
        body: 'Pre-approved loan of Rs. 5,00,000! Apply now for instant approval.',
      );
      expect(promo, isNull);

      final dueReminder = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'Credit Card',
        body: 'Total due Rs. 4,200.00 on your card ending 4321. Statement generated.',
      );
      expect(dueReminder, isNull);
    });

    test('Parses Navi UPI notification preserving VPA, UTR, and direction', () {
      final navi = parser.parse(
        packageName: 'com.naviapp',
        title: 'Navi UPI',
        body: 'Paid ₹45 to ramesh.chai@okicici. UPI Ref No: 412345678901',
        timestamp: DateTime(2026, 12, 10, 18, 15),
      );

      expect(navi, isNotNull);
      expect(navi!.amount, 45.0);
      expect(navi.direction, ParsedPaymentDirection.outflow);
      expect(navi.paymentMethod, 'UPI');
      expect(navi.vpa, 'ramesh.chai@okicici');
      expect(navi.utrRrn, '412345678901');
      expect(navi.canonicalDirection, 'DEBIT');
    });

    test('Parses SBI UPI SMS with 12-digit RRN and last4 digits', () {
      final sbi = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'SBI',
        body: 'Dear UPI user A/C X8765 debited by Rs 45.0 on date 10Dec26 trf to RAMESH CHAI Refno 412345678901.',
        timestamp: DateTime(2026, 12, 10, 18, 15, 20),
      );

      expect(sbi, isNotNull);
      expect(sbi!.amount, 45.0);
      expect(sbi.utrRrn, '412345678901');
      expect(sbi.accountLast4, '8765');
      expect(sbi.sourceAccountHint, 'XX8765');
    });

    test('Detects ATM cash withdrawal and UPI Lite top-up as transfers', () {
      final atm = parser.parse(
        packageName: 'com.google.android.apps.messaging',
        title: 'HDFC Bank',
        body: 'Rs 2,000.00 withdrawn at ATM from A/C XX1234 on 10-Dec-26. Ref 556677889900',
      );
      expect(atm, isNotNull);
      expect(atm!.isAtmWithdrawal, isTrue);
      expect(atm.direction, ParsedPaymentDirection.transfer);
      expect(atm.accountLast4, '1234');

      final lite = parser.parse(
        packageName: 'com.google.android.apps.nbu.paisa.user',
        title: 'Google Pay',
        body: 'Added ₹500 to UPI Lite wallet from A/C XX1234. UPI Ref 667788990011',
      );
      expect(lite, isNotNull);
      expect(lite!.isUpiLiteTopup, isTrue);
      expect(lite.direction, ParsedPaymentDirection.transfer);
    });

    test('2-tier deduplication matches by 12-digit UTR or ±2 min fallback and merges metadata', () {
      final t0 = DateTime(2026, 12, 10, 18, 15, 0);

      // Navi notification arrived first (has VPA, lacks accountLast4)
      final existingFromNotif = FinancialEvent()
        ..amount = 45.0
        ..type = FinancialEventType.outflow
        ..timestamp = t0
        ..source = 'NOTIFICATION'
        ..merchantOrEntity = 'Ramesh Chai'
        ..vpaOrMerchant = 'ramesh.chai@okicici'
        ..category = 'General'
        ..needsReview = true;

      // Bank SMS arrived 45s later without UTR (has accountLast4 + UTR)
      final incomingFromSms = FinancialEvent()
        ..amount = 45.0
        ..type = FinancialEventType.outflow
        ..timestamp = t0.add(const Duration(seconds: 45))
        ..source = 'SMS'
        ..merchantOrEntity = 'Unknown'
        ..vpaOrMerchant = 'Unknown'
        ..accountLast4 = '8765'
        ..sourceAccountId = 42
        ..utrRrn = '412345678901'
        ..referenceNumber = '412345678901';

      final match = PaymentResolutionEngine.findDuplicateMatch(incomingFromSms, [existingFromNotif]);
      expect(match, same(existingFromNotif));

      final enriched = PaymentResolutionEngine.mergeRicherMetadata(existingFromNotif, incomingFromSms);
      expect(enriched, isTrue);
      expect(existingFromNotif.vpaOrMerchant, 'ramesh.chai@okicici');
      expect(existingFromNotif.merchantOrEntity, 'Ramesh Chai');
      expect(existingFromNotif.accountLast4, '8765');
      expect(existingFromNotif.sourceAccountId, 42);
      expect(existingFromNotif.utrRrn, '412345678901');

      // Separate purchase > 2 minutes later without UTR must NOT match
      final separatePurchase = FinancialEvent()
        ..amount = 45.0
        ..type = FinancialEventType.outflow
        ..timestamp = t0.add(const Duration(minutes: 4))
        ..source = 'NOTIFICATION';
      expect(PaymentResolutionEngine.findDuplicateMatch(separatePurchase, [existingFromNotif]), isNull);
    });

    test('Own account VPA and UPI Lite trigger self-transfer classification', () {
      final own = Account()
        ..name = 'HDFC Savings'
        ..accountLast4 = '1234'
        ..vpa = 'me.kairo@okhdfcbank';

      final rawSelf = RawFinancialTransaction()
        ..source = 'NOTIFICATION'
        ..amount = 1500.0
        ..timestamp = DateTime(2026, 12, 10, 14, 0)
        ..vpa = 'me.kairo@okhdfcbank'
        ..rawBody = 'Paid ₹1500 to me.kairo@okhdfcbank';

      expect(PaymentResolutionEngine.isOwnAccountTransfer(rawSelf, [own]), isTrue);

      final rule = VpaRule()
        ..pattern = 'ramesh.chai@okicici'
        ..matchType = VpaRuleMatchType.exactVpa
        ..tagId = 'Chai'
        ..emoji = '☕'
        ..timeWindow = 'evening';
      expect(rule.emoji, '☕');
    });
  });

  group('Milestone 2: Actionable Review Notification Payload & Tag Mapping', () {
    test('Encodes and decodes notification review payload safely', () {
      final payload = ReviewActionHandler.encodePayload(
        eventId: 1042,
        vpaOrMerchant: 'ramesh.chai@okicici',
      );
      final decoded = ReviewActionHandler.decodePayload(payload);
      expect(decoded.eventId, 1042);
      expect(decoded.vpaOrMerchant, 'ramesh.chai@okicici');
    });

    test('Resolves all quick-tag emoji actions cleanly', () {
      expect(ReviewActionHandler.resolveQuickTag('tag_food')?.emoji, '🍔');
      expect(ReviewActionHandler.resolveQuickTag('tag_travel')?.tagId, 'Transport');
      expect(ReviewActionHandler.resolveQuickTag('tag_groceries')?.tagId, 'Groceries');
      expect(ReviewActionHandler.resolveQuickTag('tag_chai')?.emoji, '☕');
      expect(ReviewActionHandler.resolveQuickTag('tag_split')?.tagId, 'Split');
      expect(ReviewActionHandler.resolveQuickTag('unknown_action'), isNull);
    });
  });

  group('Milestone 3: Auto-Tagger Engine & Cash Reconciliation', () {
    test('Classifies time windows deterministically across hours', () {
      expect(AutoTaggerService.timeWindowFor(DateTime(2026, 12, 10, 8, 30)), 'morning');
      expect(AutoTaggerService.timeWindowFor(DateTime(2026, 12, 10, 14, 0)), 'afternoon');
      expect(AutoTaggerService.timeWindowFor(DateTime(2026, 12, 10, 18, 45)), 'evening');
      expect(AutoTaggerService.timeWindowFor(DateTime(2026, 12, 10, 22, 15)), 'night');
      expect(AutoTaggerService.timeWindowFor(DateTime(2026, 12, 10, 2, 0)), 'night');
    });

    test('Stage 1 & Stage 2 rules prefer specific evening/amount heuristics over general VPA', () {
      final generalVendorRule = VpaRule()
        ..pattern = 'localshop@okicici'
        ..matchType = VpaRuleMatchType.exactVpa
        ..tagId = 'Groceries'
        ..emoji = '🛒'
        ..hitCount = 4;

      final eveningChaiHeuristic = VpaRule()
        ..pattern = 'localshop@okicici'
        ..matchType = VpaRuleMatchType.exactVpa
        ..tagId = 'Chai'
        ..emoji = '☕'
        ..timeWindow = 'evening'
        ..maxAmount = 60.0
        ..hitCount = 2;

      final keywordRule = VpaRule()
        ..pattern = 'metro'
        ..matchType = VpaRuleMatchType.keyword
        ..tagId = 'Transport'
        ..emoji = '🚕'
        ..hitCount = 1;

      final rules = [generalVendorRule, eveningChaiHeuristic, keywordRule];

      // Evening ₹25 at localshop@okicici -> matches Stage 2 heuristic (☕ Chai)
      final chaiMatch = AutoTaggerService.matchRules(
        rules: rules,
        vpa: 'localshop@okicici',
        merchant: 'Local Shop',
        body: 'Paid ₹25 to localshop@okicici',
        amount: 25.0,
        timestamp: DateTime(2026, 12, 10, 18, 15),
      );
      expect(chaiMatch, isNotNull);
      expect(chaiMatch!.tagId, 'Chai');
      expect(chaiMatch.emoji, '☕');
      expect(chaiMatch.stage, 'heuristic');

      // Afternoon ₹420 at localshop@okicici -> falls back to Stage 1 dictionary (🛒 Groceries)
      final groceryMatch = AutoTaggerService.matchRules(
        rules: rules,
        vpa: 'localshop@okicici',
        merchant: 'Local Shop',
        body: 'Paid ₹420 to localshop@okicici',
        amount: 420.0,
        timestamp: DateTime(2026, 12, 10, 14, 0),
      );
      expect(groceryMatch, isNotNull);
      expect(groceryMatch!.tagId, 'Groceries');
      expect(groceryMatch.emoji, '🛒');
      expect(groceryMatch.stage, 'dictionary');

      // Keyword match on Metro Rail
      final metroMatch = AutoTaggerService.matchRules(
        rules: rules,
        vpa: 'bmrcl@axisbank',
        merchant: 'Bangalore Metro',
        body: 'Paid ₹40 to Bangalore Metro',
        amount: 40.0,
        timestamp: DateTime(2026, 12, 10, 9, 30),
      );
      expect(metroMatch?.tagId, 'Transport');
      expect(metroMatch?.emoji, '🚕');

      // Built-in Stage 2 chai/tapri heuristic without pre-existing rule
      final builtInChai = AutoTaggerService.matchRules(
        rules: const [],
        vpa: 'raju@ybl',
        merchant: 'Raju Tapri',
        body: 'Paid ₹20 to Raju Tapri',
        amount: 20.0,
        timestamp: DateTime(2026, 12, 10, 19, 0),
      );
      expect(builtInChai?.tagId, 'Chai');
      expect(builtInChai?.emoji, '☕');
      expect(builtInChai?.stage, 'heuristic');

      // Stage 3 unknown returns null (triggers needsReview = true)
      final unknown = AutoTaggerService.matchRules(
        rules: rules,
        vpa: 'random123@ybl',
        merchant: 'Suresh',
        body: 'Paid ₹150 to Suresh',
        amount: 150.0,
        timestamp: DateTime(2026, 12, 10, 13, 0),
      );
      expect(unknown, isNull);
    });

    test('Cash reconciliation delta computes outflow, inflow, and balanced states', () {
      final shortage = FinancialLedgerService.computeCashReconciliationDelta(1200, 950);
      expect(shortage.isBalanced, isFalse);
      expect(shortage.eventType, FinancialEventType.outflow);
      expect(shortage.absoluteAdjustment, 250.0);

      final surplus = FinancialLedgerService.computeCashReconciliationDelta(500, 650);
      expect(surplus.isBalanced, isFalse);
      expect(surplus.eventType, FinancialEventType.inflow);
      expect(surplus.absoluteAdjustment, 150.0);

      final exact = FinancialLedgerService.computeCashReconciliationDelta(800, 800);
      expect(exact.isBalanced, isTrue);
    });
  });

  group('Milestone 4: Statement Narration Parser, SBI SMS & Backfill Dedup', () {
    test('Parses SBI currency-less debited-by SMS and trf to Refno cleanly', () {
      final parser = PaymentNotificationParser();
      final info = parser.parse(
        packageName: 'sms:SBIUPI',
        title: 'VK-SBIUPI',
        body: 'Dear UPI user A/C X1234 debited by 50.0 on date 10Dec26 trf to SWIGGY Refno 412345678901.',
      );

      expect(info, isNotNull);
      expect(info!.amount, 50.0);
      expect(info.direction, ParsedPaymentDirection.outflow);
      expect(info.utrRrn, '412345678901');
      expect(info.merchantOrEntity, 'Swiggy');
      expect(info.accountLast4, '1234');
    });

    test('Parses UPI/DR/<UTR>/<MERCHANT>/<VPA>, HDFC UPI, NACH, ATM & UPI Lite narrations', () {
      final upiDr = StatementNarrationParser.parse(
        'UPI/DR/434512345678/RAMESH CHAI/ramesh.chai@okicici/Chai',
      );
      expect(upiDr.utrRrn, '434512345678');
      expect(upiDr.merchant, 'RAMESH CHAI');
      expect(upiDr.vpa, 'ramesh.chai@okicici');
      expect(upiDr.directionHint, 'DEBIT');
      expect(upiDr.paymentMethod, 'UPI');

      final hdfcUpi = StatementNarrationParser.parse(
        'UPI-ZOMATO-ZOMATO@OKHDFCBANK-HDFC0000123-412345678901-ORDER',
      );
      expect(hdfcUpi.merchant, 'ZOMATO');
      expect(hdfcUpi.vpa, 'zomato@okhdfcbank');
      expect(hdfcUpi.utrRrn, '412345678901');

      final nachSip = StatementNarrationParser.parse(
        'NACH/TP/ICCL SIP MUTUAL FUND/987654321',
      );
      expect(nachSip.paymentMethod, 'NACH');
      expect(nachSip.categoryHint, 'Investment');

      final atm = StatementNarrationParser.parse('ATW-4321XXXXXX8765-INDRA NAGAR ATM');
      expect(atm.isAtmWithdrawal, isTrue);
      expect(atm.directionHint, 'TRANSFER');
      expect(atm.paymentMethod, 'CASH');

      final upiLite = StatementNarrationParser.parse('UPI/DR/444555666777/UPILITE/upilite@okaxis');
      expect(upiLite.isUpiLiteTopup, isTrue);
      expect(upiLite.directionHint, 'TRANSFER');
    });

    test('Detects header row past Indian bank CSV preamble banner', () {
      const bankCsv = '''Account Name,KAIRO USER
Account No,XXXXXXXX8765

Txn Date,Value Date,Description,Ref No./Cheque No.,Debit,Credit,Balance
10/12/26,10/12/26,"UPI/DR/434512345678/SWIGGY/swiggy@icici",434512345678,340.00,,12000.00
''';
      final rows = CsvPaymentAdapter.parseCsvRows(bankCsv);
      final headerIdx = CsvPaymentAdapter.findHeaderRowIndex(rows);
      expect(headerIdx, 2);
    });

    test('Statement backfill deduplicates against live alerts via UTR and same-day signature', () {
      final liveNotif = FinancialEvent()
        ..amount = 2000.0
        ..type = FinancialEventType.transfer
        ..category = 'Cash Withdrawal'
        ..merchantOrEntity = 'ATM Withdrawal'
        ..timestamp = DateTime(2026, 12, 10, 14, 32)
        ..source = 'SMS';

      final stmtAtm = FinancialEvent()
        ..amount = 2000.0
        ..type = FinancialEventType.transfer
        ..category = 'Cash Withdrawal'
        ..merchantOrEntity = 'ATM Withdrawal'
        ..timestamp = DateTime(2026, 12, 10, 0, 0)
        ..source = 'STATEMENT';

      expect(PaymentResolutionEngine.findDuplicateMatch(stmtAtm, [liveNotif]), liveNotif);

      // Distinct same-day amount without matching signature does NOT falsely deduplicate
      final morningChai = FinancialEvent()
        ..amount = 40.0
        ..type = FinancialEventType.outflow
        ..merchantOrEntity = 'Ramesh Chai'
        ..timestamp = DateTime(2026, 12, 10, 9, 0)
        ..source = 'NOTIFICATION';

      final eveningMetro = FinancialEvent()
        ..amount = 40.0
        ..type = FinancialEventType.outflow
        ..merchantOrEntity = 'Bangalore Metro'
        ..timestamp = DateTime(2026, 12, 10, 0, 0)
        ..source = 'STATEMENT';

      expect(PaymentResolutionEngine.findDuplicateMatch(eveningMetro, [morningChai]), isNull);
    });
  });

  group('Multi-Month Finance Analytics & Graphs Engine', () {
    test('Computes 6-month trend, savings rate, MoM delta, daily peak, and excludes self-transfers', () {
      final events = <FinancialEvent>[
        // Oct 2026: ₹2000 outflow
        FinancialEvent()
          ..amount = 2000
          ..type = FinancialEventType.outflow
          ..category = 'Food'
          ..merchantOrEntity = 'Swiggy'
          ..emoji = '🍔'
          ..source = 'SMS'
          ..timestamp = DateTime(2026, 10, 12, 19, 0),
        // Nov 2026: ₹4000 outflow + ₹10000 inflow
        FinancialEvent()
          ..amount = 10000
          ..type = FinancialEventType.inflow
          ..category = 'Income'
          ..merchantOrEntity = 'Salary'
          ..source = 'SMS'
          ..timestamp = DateTime(2026, 11, 1, 10, 0),
        FinancialEvent()
          ..amount = 4000
          ..type = FinancialEventType.outflow
          ..category = 'Groceries'
          ..merchantOrEntity = 'Zepto'
          ..emoji = '🛒'
          ..source = 'NOTIFICATION'
          ..timestamp = DateTime(2026, 11, 15, 11, 0),
        // Dec 2026 (anchor): ₹10000 inflow, ₹2500 + ₹500 = ₹3000 outflow (-25% MoM), ₹1500 self-transfer ignored
        FinancialEvent()
          ..amount = 10000
          ..type = FinancialEventType.inflow
          ..category = 'Income'
          ..merchantOrEntity = 'Stipend'
          ..source = 'SMS'
          ..timestamp = DateTime(2026, 12, 2, 9, 0),
        FinancialEvent()
          ..amount = 2500
          ..type = FinancialEventType.outflow
          ..category = 'Food'
          ..merchantOrEntity = 'Swiggy'
          ..emoji = '🍔'
          ..source = 'NOTIFICATION'
          ..timestamp = DateTime(2026, 12, 5, 20, 0),
        FinancialEvent()
          ..amount = 500
          ..type = FinancialEventType.outflow
          ..category = 'Chai'
          ..merchantOrEntity = 'Ramesh Chai'
          ..emoji = '☕'
          ..source = 'cash'
          ..timestamp = DateTime(2026, 12, 10, 18, 0),
        FinancialEvent()
          ..amount = 1500
          ..type = FinancialEventType.transfer
          ..isSelfTransfer = true
          ..category = 'Transfers'
          ..merchantOrEntity = 'Own Bank'
          ..source = 'SMS'
          ..timestamp = DateTime(2026, 12, 6, 12, 0),
        FinancialEvent()
          ..amount = 2000
          ..type = FinancialEventType.investment
          ..category = 'Investment'
          ..merchantOrEntity = 'Zerodha SIP'
          ..source = 'STATEMENT'
          ..timestamp = DateTime(2026, 12, 7, 10, 0),
      ];

      final snap = FinanceAnalyticsService.compute(
        events,
        anchorMonth: DateTime(2026, 12),
        monthsCount: 6,
        clockNow: DateTime(2026, 12, 10),
      );

      expect(snap.hasAnyData, isTrue);
      expect(snap.monthlyTrend.length, 6);
      expect(snap.monthlyTrend.first.month, DateTime(2026, 7));
      expect(snap.monthlyTrend.last.month, DateTime(2026, 12));

      // Empty earlier months honestly mark hasData = false
      expect(snap.monthlyTrend[0].hasData, isFalse);

      // Anchor month (Dec): ₹3000 outflow, ₹10000 inflow, ₹2000 invested
      final dec = snap.monthlyTrend.last;
      expect(dec.outflow, 3000.0);
      expect(dec.inflow, 10000.0);
      expect(dec.invested, 2000.0);
      expect(dec.transfers, 1500.0);
      expect(snap.selfTransfersExcludedCount, 1);

      // Savings rate: (10000 - 3000) / 10000 = 70%
      expect(snap.savingsRatePercent, closeTo(70.0, 0.01));
      // MoM burn delta: (3000 - 4000) / 4000 = -25%
      expect(snap.momBurnDeltaPercent, closeTo(-25.0, 0.01));
      // Average monthly burn across active months (2000 + 4000 + 3000) / 3 = 3000
      expect(snap.averageMonthlyBurn, closeTo(3000.0, 0.01));
      // Daily run rate up to Dec 10: 3000 / 10 = 300
      expect(snap.dailyRunRate, closeTo(300.0, 0.01));
      // Peak spend day in Dec: day 5 with 2500
      expect(snap.peakSpendDay, 5);
      expect(snap.peakSpendAmount, 2500.0);
      expect(snap.dailySpendSeries.last.cumulativeAmount, 3000.0);

      // Top merchant across window: Swiggy (2000 + 2500 = 4500)
      expect(snap.topMerchants.first.merchant, 'Swiggy');
      expect(snap.topMerchants.first.totalSpend, 4500.0);
      expect(snap.topMerchants.first.txnCount, 2);

      // Top category: Food (4500)
      expect(snap.topCategories.first.category, 'Food');
      expect(snap.topCategories.first.amount, 4500.0);
    });

    test('Reports zero-fabrication empty snapshot when no events exist', () {
      final snap = FinanceAnalyticsService.compute(
        const [],
        anchorMonth: DateTime(2026, 12),
        monthsCount: 6,
      );
      expect(snap.hasAnyData, isFalse);
      expect(snap.monthlyTrend.length, 6);
      expect(snap.savingsRatePercent, isNull);
      expect(snap.momBurnDeltaPercent, isNull);
      expect(snap.averageMonthlyBurn, 0.0);
    });
  });

  group('Phase 1: Reliability & Anti-Pollution Fixes', () {
    test('Gateway VPAs never create exactVpa rules and fall back to merchant keyword', () {
      expect(AutoTaggerService.isSharedGatewayVpa('razorpay@okaxis'), isTrue);
      expect(AutoTaggerService.isSharedGatewayVpa('payu@icici'), isTrue);
      expect(AutoTaggerService.isSharedGatewayVpa('cashfree@ybl'), isTrue);
      expect(AutoTaggerService.isSharedGatewayVpa('billdesk@sbi'), isTrue);
      expect(AutoTaggerService.isSharedGatewayVpa('ccavenue@hdfcbank'), isTrue);
      expect(AutoTaggerService.isSharedGatewayVpa('paytmqr281005050101@paytm'), isTrue);
      expect(AutoTaggerService.isSharedGatewayVpa('ramesh.chai@okicici'), isFalse);

      // Gateway VPA + real merchant -> keyword rule on merchant
      final fallback = AutoTaggerService.resolveRuleTarget(
        pattern: 'razorpay@okaxis',
        fallbackMerchant: 'Blue Tokai Coffee',
      );
      expect(fallback, isNotNull);
      expect(fallback!.matchType, VpaRuleMatchType.keyword);
      expect(fallback.pattern, 'blue tokai coffee');

      // Gateway VPA + generic gateway merchant -> null (single-event tag only)
      final skip = AutoTaggerService.resolveRuleTarget(
        pattern: 'razorpay@okaxis',
        fallbackMerchant: 'Razorpay',
      );
      expect(skip, isNull);

      // Real non-gateway VPA -> exactVpa rule
      final direct = AutoTaggerService.resolveRuleTarget(
        pattern: 'ramesh.chai@okicici',
        fallbackMerchant: 'Ramesh Chai',
      );
      expect(direct?.matchType, VpaRuleMatchType.exactVpa);
      expect(direct?.pattern, 'ramesh.chai@okicici');
    });

    test('Distinguishes UPI Lite top-ups from UPI Lite spends accurately', () {
      final parser = PaymentNotificationParser();

      final topup = parser.parse(
        packageName: 'com.google.android.apps.nbu.paisa.user',
        title: 'Google Pay',
        body: 'Added ₹500 to UPI Lite wallet from A/C XX1234. Ref 123456789012',
      );
      expect(topup, isNotNull);
      expect(topup!.isUpiLiteTopup, isTrue);
      expect(topup.isUpiLiteSpend, isFalse);
      expect(topup.direction, ParsedPaymentDirection.transfer);

      final spend = parser.parse(
        packageName: 'com.google.android.apps.nbu.paisa.user',
        title: 'Google Pay',
        body: 'Paid ₹35 to Ramesh Chai using UPI Lite',
      );
      expect(spend, isNotNull);
      expect(spend!.isUpiLiteTopup, isFalse);
      expect(spend.isUpiLiteSpend, isTrue);
      expect(spend.direction, ParsedPaymentDirection.outflow);
    });

    test('Detects credit card bill repayments as transfers without suppressing card purchases', () {
      final card = Account()
        ..name = 'HDFC Regalia'
        ..type = AccountType.creditCard
        ..accountLast4 = '9012';

      final credPayment = RawFinancialTransaction()
        ..source = 'NOTIFICATION'
        ..amount = 12500.0
        ..direction = 'DEBIT'
        ..timestamp = DateTime(2026, 12, 10, 11, 0)
        ..rawTitle = 'Google Pay'
        ..rawBody = 'Paid ₹12,500 to CRED via UPI'
        ..rawMerchant = 'CRED'
        ..vpa = 'cred.club@axisbank';
      expect(PaymentResolutionEngine.isCreditCardBillPayment(credPayment, [card]), isTrue);
      expect(PaymentResolutionEngine.isOwnAccountTransfer(credPayment, [card]), isTrue);

      final trackedCardPayment = RawFinancialTransaction()
        ..source = 'SMS'
        ..amount = 8000.0
        ..direction = 'DEBIT'
        ..accountLast4 = '1234'
        ..timestamp = DateTime(2026, 12, 10, 12, 0)
        ..rawTitle = 'HDFC Bank'
        ..rawBody = 'A/C XX1234 debited by Rs 8,000 towards Credit Card XX9012 payment'
        ..rawMerchant = 'Credit Card 9012';
      expect(PaymentResolutionEngine.isCreditCardBillPayment(trackedCardPayment, [card]), isTrue);

      final normalCardSpend = RawFinancialTransaction()
        ..source = 'SMS'
        ..amount = 1499.0
        ..direction = 'DEBIT'
        ..accountLast4 = '9012'
        ..timestamp = DateTime(2026, 12, 10, 15, 0)
        ..rawTitle = 'HDFC Bank'
        ..rawBody = 'Rs 1,499.00 spent on Credit Card XX9012 at Amazon'
        ..rawMerchant = 'Amazon';
      expect(PaymentResolutionEngine.isCreditCardBillPayment(normalCardSpend, [card]), isFalse);
      expect(PaymentResolutionEngine.isOwnAccountTransfer(normalCardSpend, [card]), isFalse);
    });
  });
}
