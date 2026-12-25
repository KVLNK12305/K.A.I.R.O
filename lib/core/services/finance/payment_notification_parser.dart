import 'merchant_rules.dart';
import 'message_format_service.dart';

enum ParsedPaymentStatus {
  success,
  failed,
  pending,
  reversed,
  unknown,
}

enum ParsedPaymentDirection {
  outflow,
  inflow,
  transfer,
  investment,
  refund,
  unknown,
}

class ParsedPaymentInfo {
  final double amount;
  final String currency;
  final ParsedPaymentDirection direction;
  final ParsedPaymentStatus status;
  final String merchantOrEntity;
  final String rawMerchant;
  final String? vpa;
  final String paymentMethod;
  final String? sourceAccountHint;
  final String? accountLast4;
  final String? destinationAccountHint;
  final String? referenceNumber;
  final String? utrRrn;
  final String categoryHint;
  final bool isAtmWithdrawal;
  final bool isUpiLiteTopup;
  final bool isUpiLiteSpend;
  final String rawHash;
  final DateTime? timestamp;

  /// Account balance quoted in the message. A message that only reports a balance has [amount] 0.
  final double? statedBalance;

  const ParsedPaymentInfo({
    required this.amount,
    this.currency = 'INR',
    required this.direction,
    required this.status,
    required this.merchantOrEntity,
    required this.rawMerchant,
    this.vpa,
    required this.paymentMethod,
    this.sourceAccountHint,
    this.accountLast4,
    this.destinationAccountHint,
    this.referenceNumber,
    this.utrRrn,
    required this.categoryHint,
    this.isAtmWithdrawal = false,
    this.isUpiLiteTopup = false,
    this.isUpiLiteSpend = false,
    this.rawHash = '',
    this.timestamp,
    this.statedBalance,
  });

  /// Canonical direction tag (`DEBIT` | `CREDIT` | `TRANSFER`).
  String get canonicalDirection {
    switch (direction) {
      case ParsedPaymentDirection.inflow:
      case ParsedPaymentDirection.refund:
        return 'CREDIT';
      case ParsedPaymentDirection.transfer:
        return 'TRANSFER';
      case ParsedPaymentDirection.outflow:
      case ParsedPaymentDirection.investment:
      case ParsedPaymentDirection.unknown:
        return 'DEBIT';
    }
  }
}

class PaymentNotificationParser {
  static final RegExp _amountRegex = RegExp(
    r'(?:(?:\b(?:Rs\.?|INR)|₹)(?:\s+(?=\.\d{1,2}\b)|\s*[:.]?\s*(?=\d))(\d[\d,]*(?:\.\d{1,2})?|\.\d{1,2}))|(?:\b(\d[\d,]*(?:\.\d{1,2})?)\s*(?:Rs\.?|INR|₹)\b)|(?:\b(?:debited|credited)\s+by\s+(\d[\d,]*(?:\.\d{1,2})?)\b)',
    caseSensitive: false,
  );

  static const _refLabel = r'(?<![A-Za-z])(?:(?:UPI\s*)?(?:Ref|Txn)(?:erence)?(?:\s*(?:No\b\.?|ID|Number))?|UPI|Refno|UTR|RRN|IMPS(?:\s*Ref(?:\s*No\b\.?)?)?)';

  // A reference has digits in it: "UPI payment" and "Refreshments" don't name one. Nor does a date or a UPI ID.
  static final RegExp _refRegex = RegExp(
    _refLabel + r'[\s:/-]*(?!\d{1,2}[A-Za-z]{3}\d{2,4}\b)((?=[A-Za-z]*\d)[A-Za-z0-9]{6,25})(?![A-Za-z0-9]|[._-]?[A-Za-z0-9]*@)',
    caseSensitive: false,
  );

  static final RegExp _utr12Regex = RegExp(_refLabel + r'[\s:/-]*(\d{12})\b(?!@)', caseSensitive: false);

  // "A/c XX1234", "A/C No:XX1234", "Ac XXXX00001234", "account ending with 1234", "a/c ...1234"
  static final RegExp _accountHintRegex = RegExp(
    r'(?<![A-Za-z])(?:A/?C|Acct|Account|Card)\b\.?(?:\s*(?:no\b\.?|number|ending|in\b|with))*[\s:.*xX-]*(\d{3,})(?![\d,]|\.\d)',
    caseSensitive: false,
  );

  static final RegExp _vpaRegex = RegExp(
    r'\b([A-Za-z0-9._-]{2,}@[A-Za-z0-9]{2,})\b(?!\.(?:com|co|in|org|net|COM|CO|IN|ORG|NET)\b)',
  );

  // Where a name stops. The dots in "K.S. STORES" and "Mr. RAVI" are part of it.
  static const _nameEnd = r"(?=\s+(?:using|via|on|from|for|ref|refno|upi|a/c|ac|acct|account|card|avl|bal|by|through|thru|is|has|was|with|if)\b"
      r'|\s*[;:(|\n]|(?<!\b[A-Za-z])(?<!\b(?:mr|ms|mrs|dr|sri|smt))\.(?:\s|$)|\s*$)';
  static const _name = r"((?:M/S\.?\s+)?[\p{L}\p{M}\p{N}\s&.,'_-]+?)";

  static final RegExp _paidToRegex = RegExp('\\b(?:to|at)\\s+$_name$_nameEnd', caseSensitive: false, unicode: true);
  static final RegExp _receivedFromRegex = RegExp('\\b(?:from|by)\\s+$_name$_nameEnd', caseSensitive: false, unicode: true);

  /// Words that follow "to", "at", "from" or "by" without being a payee.
  static final RegExp _notANameRegex = RegExp(
    r'^(?:your|you|us|a/?c|acct|account|transfer|upi|neft|imps|rtgs|nach|ach|mob|mobile|atm|cash|card|credit|debit|linked|vpa|block|report|know|avoid|stop|dispute|view|be|call)\b'
    r'|^[\d\s,.:-]+$',
    caseSensitive: false,
  );

  // The code itself, not the "never share your OTP" line banks add to ordinary alerts.
  static final RegExp _otpRegex = RegExp(
    r'\b\d{4,8}\s+is\b.{0,40}\b(?:otp|password|code|pin)\b'
    r'|\b(?:otp|password|verification\s+code|security\s+code|pin|cvv)\b.{0,30}?(?:\bis\b|:)\s*\d{3,8}\b'
    r'|\b(?:otp|password|code)\s+(?:for|to)\b|\buse\s+(?:otp|code)\b',
    caseSensitive: false,
    dotAll: true,
  );
  static final RegExp _otpWarningRegex = RegExp(
    r'\botp\b|one[\s-]time\s+password|verification\s+code|security\s+code|do\s+not\s+share|\bcvv\b',
    caseSensitive: false,
  );
  static final RegExp _movedRegex = RegExp(
    r'\b(?:debited|credited|withdrawn|spent|sent|received|deposited|transferred|[dc]r)\b|\b(?:debit|credit)\s*:',
    caseSensitive: false,
  );

  static final RegExp _txnVerbRegex = RegExp(
    r'\b(debited|credited|paid|sent|spent|withdrawn|received|transferred|refund|invested|purchase)\b',
    caseSensitive: false,
  );

  static final RegExp _promoOrReminderRegex = RegExp(
    r'(?:pre-?approved|loan\s+approved|apply\s+now|win\s+up\s+to|cashback\s+up\s+to|exclusive\s+offer|limited\s+period|minimum\s+due|total\s+due|payment\s+due|statement\s+generated)',
    caseSensitive: false,
  );

  // "Avl Bal Rs 5,000.00", "Bal: INR 5000", "Available balance in A/c XX1234 as on 23-Dec is Rs.5,000"
  static const _balanceWord = r'(?:\b|(?<=avl|aval|avail|avbl|clr))bal(?:ance)?\b\.?';
  static const _balanceGap = r'(?:(?!\b(?:lmt|limit|debited|credited|paid|sent|spent|received)\b).){0,60}?';
  static const _number = r'-?\d[\d,]*(?:\.\d{1,2})?';
  static final RegExp _balanceRegex = RegExp(
    '$_balanceWord$_balanceGap(?<![\\d,.])($_number)\\s*(?:INR|Rs|₹)(?!\\.?\\s*\\d)'
    '|$_balanceWord$_balanceGap(?:\\bRs\\.?|\\bINR|₹)\\s*[:.]?\\s*($_number)'
    '|$_balanceWord\\s*(?:is|[:=-])?\\s*(\\d[\\d,]*\\.\\d{1,2})',
    caseSensitive: false,
    dotAll: true,
  );

  // "Avl Lmt Rs 50,000": what a card can still spend, never what was spent.
  static final RegExp _limitRegex = RegExp(
    r'\b(?:lmt|limit)\b\.?(?:(?!\b(?:debited|credited|paid|sent|spent|received)\b)[^\d]){0,30}?(?:(?:\bRs\.?|\bINR|₹)\s*[:.]?\s*\d[\d,]*(?:\.\d{1,2})?|\d[\d,]*(?:\.\d{1,2})?\s*(?:INR|Rs|₹))',
    caseSensitive: false,
  );

  static final RegExp _foreignRegex = RegExp(
    r'(?:\b(?:USD|EUR|GBP|AED|SGD|AUD|CAD|JPY|CHF|THB|MYR|HKD|SAR|QAR|NZD)|[$€£¥])\s*\d|\d\s*(?:USD|EUR|GBP|AED|SGD|AUD|CAD|JPY|CHF|THB|MYR|HKD|SAR|QAR|NZD)\b',
    caseSensitive: false,
  );

  /// Paid in another currency, with no rupee amount given.
  static bool isForeign(String text) => _foreignRegex.hasMatch(text) && !_amountRegex.hasMatch(_withoutBalances(text));

  /// The currency and amount of a payment that [isForeign].
  static (String, double)? foreignPart(String text) {
    const symbols = {r'$': 'USD', '€': 'EUR', '£': 'GBP', '¥': 'JPY'};
    final m = RegExp(r'(?:\b(USD|EUR|GBP|AED|SGD|AUD|CAD|JPY|CHF|THB|MYR|HKD|SAR|QAR|NZD)|([$€£¥]))\s*(\d[\d,]*(?:\.\d+)?)|(\d[\d,]*(?:\.\d+)?)\s*(USD|EUR|GBP|AED|SGD|AUD|CAD|JPY|CHF|THB|MYR|HKD|SAR|QAR|NZD)\b',
            caseSensitive: false)
        .firstMatch(text);
    if (m == null) return null;
    final amount = double.tryParse((m.group(3) ?? m.group(4))!.replaceAll(',', ''));
    final code = (m.group(1) ?? m.group(5))?.toUpperCase() ?? symbols[m.group(2)];
    return amount == null || code == null ? null : (code, amount);
  }

  /// Who a foreign payment went to, as far as the message says.
  static String foreignPayee(String body) {
    final parser = PaymentNotificationParser();
    return parser._normalizeMerchant(parser._extractRawMerchant('', body)).replaceFirst(RegExp(r'[.\s]+$'), '');
  }

  static String _withoutBalances(String text) {
    final rest = text.replaceAll(_limitRegex, ' ');
    final balance = _findBalance(rest);
    return balance == null ? rest : rest.replaceRange(balance.start, balance.end, ' ');
  }

  // Balances that aren't what the account holds.
  static final RegExp _otherBalancePrefix = RegExp(
    r'\b(?:min|minimum|outstanding|due|reward|points?|average|avg|monthly|insufficient|low|lite|wallet|loan)\W*(?:\w+\W+)?$',
    caseSensitive: false,
  );

  // Money that hasn't moved: autopay notices, scheduled debits, collect requests.
  static final RegExp _notExecutedRegex = RegExp(
    r'\b(?:will|shall|to)\s+be\s+(?:auto[\s-]*)?(?:debited|credited|deducted|charged|paid)\b'
    r'|\b(?:has|have|is)\s+request(?:ed|ing)\b|\brequested\s+(?:money|payment|₹|rs|inr)',
    caseSensitive: false,
  );

  static final RegExp _debitVerbRegex = RegExp(
    r'\b(?:debited|debit(?!\s*card)|dr|paid|sent|spent|withdrawn|purchased?|deducted|charged|trf\s+to|transferred)\b',
    caseSensitive: false,
  );
  static final RegExp _creditVerbRegex = RegExp(
    r'\b(?:credited|credit(?!\s*card)|cr|received|deposited|added\s+to|salary)\b',
    caseSensitive: false,
  );
  // Money that came back. "Will be refunded" and "if debited, reversed in 3 days" are only promises.
  static final RegExp _promiseRegex = RegExp(
    r'\b(?:will|shall|to|would|may)\s+(?:be|get)\s+(?:auto[\s-]*)?(?:refunded|reversed|credited|returned)\b|\bif\b[^.]*\b(?:refunded|reversed|credited)\b'
    r'|\bnot\s+(?:been\s+|be\s+)?(?:refunded|reversed|credited)\b',
    caseSensitive: false,
  );
  static final RegExp _returnedRegex = RegExp(r'\b(?:refund(?:ed)?|reversed|reversal|credited\s+back)\b', caseSensitive: false);
  static final RegExp _failedRegex = RegExp(
    // Not "if failed, you will be refunded"
    r'(?<!\bif\s+(?:\w+\s+){0,3})\b(?:failed|declined|unsuccessful|cancelled|timed\s+out|bounced|dishonou?red|returned\s+unpaid)\b|\bche?que\b.*\breturned\b',
    caseSensitive: false,
    dotAll: true,
  );
  static final RegExp _investRegex = RegExp(
    r'\b(?:invested|investment|mutual fund|sip|zerodha|groww|folio|etf|stocks|smallcase)\b',
    caseSensitive: false,
  );

  // "You have won Rs 5000! Credited to your UPI. Click…"
  static final RegExp _baitRegex = RegExp(
    r'\b(?:won|winner|prize|lottery|congratulations|claim|click)\b|https?://|\bbit\.ly',
    caseSensitive: false,
  );

  static bool _moneyCameBack(String text) => _returnedRegex.hasMatch(text.replaceAll(_promiseRegex, ' '));

  static final RegExp _refundRegex = RegExp(r'\b(?:refund(?:ed)?|cashback|reversal)\b', caseSensitive: false);

  // Real bank SMS name an account, card, UPI ID or transfer rail; "you've received a voucher" doesn't.
  static final RegExp _bankRailRegex = RegExp(r'\b(?:upi|imps|neft|rtgs|nach|atm)\b', caseSensitive: false);

  static RegExpMatch? _findBalance(String text) {
    for (final m in _balanceRegex.allMatches(text)) {
      if (!_otherBalancePrefix.hasMatch(text.substring(0, m.start))) return m;
    }
    return null;
  }

  /// The account this message is about. "Sent to A/c XX9 from A/c XX1" is about XX1.
  static ({String digits, bool isCard})? ownAccount(String text) {
    final all = _accountHintRegex.allMatches(text).toList();
    if (all.isEmpty) return null;
    final fromHere = RegExp(r'\bfrom\s+(?:\w+\s+){0,3}$', caseSensitive: false);
    final m = all.firstWhere((m) => fromHere.hasMatch(text.substring(0, m.start)), orElse: () => all.first);
    final digits = m.group(1)!;
    return (
      digits: digits.length > 4 ? digits.substring(digits.length - 4) : digits,
      isCard: m.group(0)!.toLowerCase().startsWith('card'),
    );
  }

  static bool _namesAccount(String text) =>
      _accountHintRegex.hasMatch(text) || _utr12Regex.hasMatch(text) || _vpaRegex.hasMatch(text);

  static bool _hasBankEvidence(String text) =>
      _namesAccount(text) || _bankRailRegex.hasMatch(text);

  /// Computes a deterministic FNV-1a 64-bit raw hash for idempotency.
  static String computeRawHash({
    required String packageName,
    required String title,
    required String body,
    DateTime? timestamp,
  }) {
    final tsPart = timestamp != null
        ? '${timestamp.year}-${timestamp.month}-${timestamp.day}T${timestamp.hour}:${timestamp.minute}'
        : '';
    final raw = '${packageName.trim().toLowerCase()}|${title.trim()}|${body.trim()}|$tsPart';
    int hash = 0xcbf29ce484222325;
    for (final unit in raw.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0x7FFFFFFFFFFFFFFF;
    }
    return 'raw_${hash.toRadixString(16).padLeft(16, '0')}';
  }

  static bool shouldIgnoreMessage(String text) {
    if (text.trim().isEmpty) return true;
    // Never ingest OTPs or security codes, even if an amount appears in the text.
    if (_otpRegex.hasMatch(text)) return true;
    if (_otpWarningRegex.hasMatch(text) && !_movedRegex.hasMatch(text)) return true;
    // Ignore promo / bill-due reminders unless an actual executed transaction verb is present.
    if (_promoOrReminderRegex.hasMatch(text) && !_txnVerbRegex.hasMatch(text)) {
      return true;
    }
    return false;
  }

  ParsedPaymentInfo? parse({
    required String packageName,
    required String title,
    required String body,
    DateTime? timestamp,
  }) {
    final combined = '$title $body'.trim();
    if (shouldIgnoreMessage(combined)) return null;

    final ts = timestamp ?? DateTime.now();
    final rawHash = computeRawHash(
      packageName: packageName,
      title: title,
      body: body,
      timestamp: timestamp,
    );

    // Take the balance out first so it can't be mistaken for the payment amount.
    final balanceMatch = _findBalance(combined);
    // Credit cards quote what you owe or can still spend, not money you have. A bank account paying a card bill is fine.
    final own = ownAccount(combined);
    final aboutCreditCard = combined.toLowerCase().contains('credit card') && (own == null || own.isCard);
    final statedBalance = balanceMatch == null || aboutCreditCard
        ? null
        : double.tryParse((balanceMatch.group(1) ?? balanceMatch.group(2) ?? balanceMatch.group(3))!.replaceAll(',', ''));

    final isSms = packageName.startsWith('sms:');
    if (isSms && !_hasBankEvidence(combined)) return null;
    if (isSms && _baitRegex.hasMatch(combined) && !_namesAccount(combined) && !_debitVerbRegex.hasMatch(combined)) return null;
    final payeeTitle = isSms ? '' : title; // A bank's sender code is never the payee
    if (_notExecutedRegex.hasMatch(combined) &&
        !_txnVerbRegex.hasMatch(combined.replaceAll(_notExecutedRegex, ' '))) {
      return null;
    }

    // 1. Check payment status
    final status = _detectStatus(combined);
    final amount = _extractAmount(_withoutBalances(combined));
    if ((amount == null || amount <= 0) && statedBalance != null && status == ParsedPaymentStatus.success) {
      final digits = ownAccount(combined)?.digits;
      if (digits == null) return null;
      return ParsedPaymentInfo(
        amount: 0,
        direction: ParsedPaymentDirection.unknown,
        status: status,
        merchantOrEntity: '',
        rawMerchant: '',
        paymentMethod: 'UNKNOWN',
        sourceAccountHint: 'XX$digits',
        accountLast4: digits.length == 4 ? digits : null,
        categoryHint: '',
        rawHash: rawHash,
        timestamp: ts,
        statedBalance: statedBalance,
      );
    }
    if (status == ParsedPaymentStatus.failed) {
      if (amount == null || amount <= 0) return null;
      return ParsedPaymentInfo(
        amount: amount,
        direction: ParsedPaymentDirection.outflow,
        status: ParsedPaymentStatus.failed,
        merchantOrEntity: _extractRawMerchant(payeeTitle, body),
        rawMerchant: _extractRawMerchant(payeeTitle, body),
        paymentMethod: _detectPaymentMethod(packageName, combined),
        categoryHint: 'Failed',
        rawHash: rawHash,
        timestamp: ts,
      );
    }

    // 2. Extract Amount
    if (amount == null || amount <= 0) {
      return null; // Not a valid financial message
    }

    // 3. Detect ATM / UPI Lite / Direction
    final isAtmWithdrawal = _isAtmWithdrawal(combined);
    final isUpiLiteTopup = _isUpiLiteTopup(combined);
    final isUpiLiteSpend = !isUpiLiteTopup && _isUpiLiteSpend(combined);
    final direction = (isAtmWithdrawal || isUpiLiteTopup)
        ? ParsedPaymentDirection.transfer
        : (isUpiLiteSpend
            ? ParsedPaymentDirection.outflow
            : _detectDirection(combined));
    if (direction == ParsedPaymentDirection.unknown) return null; // An amount, but no payment

    // 4. Extract Reference Number & strict 12-digit UTR/RRN
    final refMatch = _refRegex.firstMatch(combined);
    final referenceNumber = refMatch?.group(1)?.trim();
    final utrRrn = _extractUtr12(combined, referenceNumber);

    // 5. Extract Account Hint & last 4 digits
    final acctDigits = ownAccount(combined)?.digits;
    final accountHint = acctDigits != null ? 'XX$acctDigits' : null;
    final accountLast4 = (acctDigits != null && acctDigits.length == 4) ? acctDigits : null;

    // 6. Extract VPA & Merchant
    final vpa = _extractVpa(combined);
    final rawMerchant = _extractRawMerchant(payeeTitle, body, vpa: vpa, incoming: _isIncoming(direction));
    final normalizedMerchant = _normalizeMerchant(
      rawMerchant.isNotEmpty ? rawMerchant : (vpa != null ? vpa.split('@').first : ''),
    );

    // 7. Detect Payment Method
    final paymentMethod = isAtmWithdrawal
        ? 'CASH'
        : _detectPaymentMethod(packageName, combined);

    // 8. Classify Category Hint
    final categoryHint = isAtmWithdrawal
        ? 'Cash Withdrawal'
        : _detectCategory(normalizedMerchant, combined, direction);

    return ParsedPaymentInfo(
      amount: amount,
      direction: direction,
      status: status,
      merchantOrEntity: normalizedMerchant.isNotEmpty
          ? normalizedMerchant
          : (isAtmWithdrawal ? 'ATM Withdrawal' : (vpa ?? 'Unknown')),
      rawMerchant: rawMerchant,
      vpa: vpa,
      paymentMethod: paymentMethod,
      sourceAccountHint: accountHint,
      accountLast4: accountLast4,
      referenceNumber: referenceNumber ?? utrRrn,
      utrRrn: utrRrn,
      categoryHint: categoryHint,
      isAtmWithdrawal: isAtmWithdrawal,
      isUpiLiteTopup: isUpiLiteTopup,
      isUpiLiteSpend: isUpiLiteSpend,
      rawHash: rawHash,
      timestamp: ts,
      statedBalance: (isUpiLiteSpend || isUpiLiteTopup) ? null : statedBalance,
    );
  }

  /// The usual details for a message whose main parts the user already pointed out.
  ParsedPaymentInfo fromReading(
    MessageReading reading, {
    required String packageName,
    required String title,
    required String body,
    required DateTime timestamp,
  }) {
    final text = '$title $body';
    final direction = switch (reading.direction) {
      'CREDIT' => ParsedPaymentDirection.inflow,
      'DEBIT' => ParsedPaymentDirection.outflow,
      _ => ParsedPaymentDirection.unknown,
    };
    final digits = reading.account ?? ownAccount(text)?.digits;
    final last = digits != null && digits.length > 4 ? digits.substring(digits.length - 4) : digits;
    final ref = _refRegex.firstMatch(text)?.group(1)?.trim();
    final utr = _extractUtr12(text, ref);
    final vpa = _extractVpa(text);
    final payee = _normalizeMerchant(
        reading.payee ?? _extractRawMerchant(packageName.startsWith('sms:') ? '' : title, body, vpa: vpa, incoming: _isIncoming(direction)));
    return ParsedPaymentInfo(
      amount: reading.amount ?? 0,
      direction: direction,
      status: ParsedPaymentStatus.success,
      merchantOrEntity: payee.isNotEmpty ? payee : (vpa ?? 'Unknown'),
      rawMerchant: reading.payee ?? '',
      vpa: vpa,
      paymentMethod: _detectPaymentMethod(packageName, text),
      sourceAccountHint: last == null ? null : 'XX$last',
      accountLast4: last?.length == 4 ? last : null,
      referenceNumber: ref ?? utr,
      utrRrn: utr,
      categoryHint: _detectCategory(payee, text, direction),
      rawHash: computeRawHash(packageName: packageName, title: title, body: body, timestamp: timestamp),
      timestamp: timestamp,
      statedBalance: reading.balance,
    );
  }

  /// A message about an account and an amount that [parse] couldn't make sense of: worth asking about.
  static bool isWorthAsking(String title, String body) {
    final text = '$title $body';
    if (shouldIgnoreMessage(text) || _notExecutedRegex.hasMatch(text)) return false;
    if (_failedRegex.hasMatch(text) && !_moneyCameBack(text)) return false;
    // A masked number such as XX1234 names an account in any language.
    final aboutAccount = _accountHintRegex.hasMatch(text) ||
        _utr12Regex.hasMatch(text) ||
        RegExp(r'(?:[xX]{2,}|\*{2,})\d{3,}').hasMatch(text);
    return aboutAccount && (isForeign(text) || _amountRegex.hasMatch(text) || _findBalance(text) != null);
  }

  /// First guesses at the parts of [body], for the user to confirm.
  static ({Span? amount, Span? balance, Span? account}) guess(String body) {
    Span? group(RegExpMatch? m, List<int> groups) {
      if (m == null) return null;
      final value = [for (final g in groups) m.group(g)].nonNulls.firstOrNull;
      if (value == null) return null;
      final at = body.indexOf(value, m.start);
      return at < 0 ? null : (start: at, end: at + value.length);
    }

    final balance = _findBalance(body);
    final amount = _amountRegex.allMatches(body).where((m) => balance == null || m.end <= balance.start || m.start >= balance.end);
    return (
      amount: group(amount.firstOrNull, [1, 2, 3]),
      balance: group(balance, [1, 2, 3]),
      account: group(_accountHintRegex.firstMatch(body), [1]),
    );
  }

  String? _extractUtr12(String text, String? ref) {
    final utrMatch = _utr12Regex.firstMatch(text);
    if (utrMatch != null) return utrMatch.group(1);

    if (ref != null && RegExp(r'^\d{12}$').hasMatch(ref)) {
      return ref;
    }

    if (text.toLowerCase().contains('upi')) {
      final standalone12 = RegExp(r'(?<!\+91)(?<!\d)\b([1-9]\d{11})\b(?!\d)').firstMatch(text);
      if (standalone12 != null) return standalone12.group(1);
    }

    return null;
  }

  String? _extractVpa(String text) {
    return _vpaRegex.firstMatch(text)?.group(1)?.toLowerCase();
  }

  bool _isAtmWithdrawal(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('deposit') && !lower.contains('withdraw') && !lower.contains('wdl')) return false;
    return lower.contains('atm wdl') ||
        lower.contains('at atm') ||
        lower.contains('cash wdl') ||
        lower.contains('cash withdrawal') ||
        (lower.contains('atm') && (lower.contains('withdrawn') || lower.contains('debited')));
  }

  bool _isUpiLiteTopup(String text) {
    final lower = text.toLowerCase();
    final mentionsLite = lower.contains('upi lite') || lower.contains('upilite');
    if (!mentionsLite) return false;
    return lower.contains('added') ||
        lower.contains('loaded') ||
        lower.contains('top-up') ||
        lower.contains('top up') ||
        lower.contains('topup') ||
        lower.contains('recharged') ||
        lower.contains('to upi lite') ||
        lower.contains('into upi lite') ||
        lower.contains('wallet load') ||
        (lower.contains('transferred') && lower.contains('wallet'));
  }

  bool _isUpiLiteSpend(String text) {
    final lower = text.toLowerCase();
    final mentionsLite = lower.contains('upi lite') || lower.contains('upilite');
    if (!mentionsLite) return false;
    return lower.contains('paid') ||
        lower.contains('spent') ||
        lower.contains('sent') ||
        lower.contains('debited') ||
        lower.contains('payment') ||
        lower.contains('using upi lite') ||
        lower.contains('via upi lite') ||
        lower.contains('from upi lite');
  }

  ParsedPaymentStatus _detectStatus(String text) {
    final cameBack = _moneyCameBack(text);
    if (!cameBack && _failedRegex.hasMatch(text)) return ParsedPaymentStatus.failed;
    if (RegExp(r'\bpending\b|\bprocessing\b(?!\s+(?:fee|charge))', caseSensitive: false).hasMatch(text)) {
      return ParsedPaymentStatus.pending;
    }
    if (cameBack && RegExp(r'\breversed\b', caseSensitive: false).hasMatch(text)) return ParsedPaymentStatus.reversed;
    return ParsedPaymentStatus.success;
  }

  ParsedPaymentDirection _detectDirection(String text) {
    final lower = text.toLowerCase();

    int indexOf(RegExp r) => r.firstMatch(text)?.start ?? text.length;

    // 1. Money that came back, whatever it was for. A credit the bank takes back is the exception.
    if (_moneyCameBack(text)) {
      final takenBack = RegExp(r'\bcredit\w*\b.*\brevers', caseSensitive: false, dotAll: true).hasMatch(text) &&
          !_debitVerbRegex.hasMatch(text);
      return takenBack ? ParsedPaymentDirection.outflow : ParsedPaymentDirection.refund;
    }

    // 2. Investments. A payout into the bank is money in; units credited to a folio aren't.
    if (_investRegex.hasMatch(text)) {
      final payout = indexOf(_creditVerbRegex) < indexOf(_debitVerbRegex) &&
          _accountHintRegex.hasMatch(text) &&
          !RegExp(r'\b(?:units?|allotted|demat)\b', caseSensitive: false).hasMatch(text);
      return payout ? ParsedPaymentDirection.inflow : ParsedPaymentDirection.investment;
    }

    // 3. Transfers (self / between accounts)
    if (lower.contains('transferred to self') ||
        lower.contains('self transfer') ||
        lower.contains('sent to self') ||
        lower.contains('own account') ||
        // Between two account numbers; a transfer to a person or shop is spending.
        (lower.contains('transferred') && _accountHintRegex.allMatches(text).length > 1 && !_vpaRegex.hasMatch(text))) {
      return ParsedPaymentDirection.transfer;
    }

    // 4. Whichever happened first is what happened to this account: ICICI writes
    // "Acct XX123 debited for Rs 250; SWIGGY credited".
    final debit = indexOf(_debitVerbRegex);
    final refund = indexOf(_refundRegex);
    final credit = indexOf(_creditVerbRegex);
    if (debit < refund && debit < credit) return ParsedPaymentDirection.outflow;
    if (refund < text.length) return ParsedPaymentDirection.refund;
    if (credit < text.length) return ParsedPaymentDirection.inflow;
    if (RegExp(r'payment.*(?:success|completed)', caseSensitive: false, dotAll: true).hasMatch(text)) {
      return ParsedPaymentDirection.outflow;
    }

    return ParsedPaymentDirection.unknown;
  }

  double? _extractAmount(String text) {
    final match = _amountRegex.firstMatch(text);
    if (match == null) return null;

    final rawStr = (match.group(1) ?? match.group(2) ?? match.group(3))
        ?.replaceAll(',', '')
        .trim();
    if (rawStr == null) return null;

    final number = double.tryParse(rawStr);
    final unit = RegExp(r'^(?:\s*(lakh|lac|crore)s?|(k))\b', caseSensitive: false).firstMatch(text.substring(match.end));
    if (number == null || unit == null) return number;
    final times = unit.group(2) != null ? 1000 : (unit.group(1)!.toLowerCase() == 'crore' ? 10000000 : 100000);
    return (number * times * 100).round() / 100;
  }

  String _detectPaymentMethod(String packageName, String text) {
    final lower = text.toLowerCase();
    final pkg = packageName.toLowerCase();

    if (pkg.contains('paisa') ||
        pkg.contains('upi') ||
        pkg.contains('phonepe') ||
        pkg.contains('navi') ||
        lower.contains('upi')) {
      return 'UPI';
    }
    if (lower.contains('card') || lower.contains('visa') || lower.contains('mastercard') || lower.contains('rupay')) {
      return 'CARD';
    }
    if (lower.contains('netbanking') || lower.contains('neft') || lower.contains('rtgs') || lower.contains('imps')) {
      return 'NETBANKING';
    }
    if (lower.contains('wallet') || pkg.contains('paytm')) {
      return 'WALLET';
    }
    return 'UNKNOWN';
  }

  static bool _isIncoming(ParsedPaymentDirection d) =>
      d == ParsedPaymentDirection.inflow || d == ParsedPaymentDirection.refund;

  String _extractRawMerchant(String title, String body, {String? vpa, bool incoming = false}) {
    // 1. Check "spent on ... at <Merchant> on ..." (Common credit/debit card SMS)
    final spentAtMatch = RegExp(
      r'(?:spent|used)\s+(?:on\s+.*?at|at)\s+([A-Za-z0-9\s&.,\-_]+?)(?:\s+(?:on|using|via|ref|avl|avl\s+lmt|bal|\.|$))',
      caseSensitive: false,
    ).firstMatch(body);
    if (spentAtMatch != null) {
      final m = spentAtMatch.group(1)?.trim();
      if (m != null && m.length > 1 && !_isAmountString(m)) return m;
    }

    // 2. Check "Info: BIL*<Merchant>" or "Info: <Merchant>" (ICICI/Axis/HDFC format)
    final infoMatch = RegExp(
      r'Info:\s*(?:BIL\*|VPS\*|POS\*)?([A-Za-z0-9\s&.,\-_]+?)(?:\s+(?:on|via|ref|bal|avbl|\.|$))',
      caseSensitive: false,
    ).firstMatch(body);
    if (infoMatch != null) {
      final m = infoMatch.group(1)?.trim();
      if (m != null && m.length > 1 && !_isAmountString(m)) return m;
    }

    // 3. Check "to VPA <vpa>" (HDFC/SBI UPI format: "to VPA swiggy@hdfcbank")
    final vpaMatch = RegExp(r'(?:to\s+VPA|VPA)\s+([A-Za-z0-9._-]+@[A-Za-z0-9]+)', caseSensitive: false).firstMatch(body);
    if (vpaMatch != null) {
      final matchedVpa = vpaMatch.group(1)?.trim();
      if (matchedVpa != null && matchedVpa.contains('@')) {
        return matchedVpa.split('@').first;
      }
    }

    // 4. Check "via UPI: <ref>-<merchant>" (Axis format: "via UPI: 123456789012-ZOMATO")
    final upiRefMerchantMatch = RegExp(
      r'via\s+UPI:\s*[A-Za-z0-9]+-([A-Za-z0-9\s&.,\-_]+?)(?:\s+(?:bal|ref|\.|$))',
      caseSensitive: false,
    ).firstMatch(body);
    if (upiRefMerchantMatch != null) {
      final m = upiRefMerchantMatch.group(1)?.trim();
      if (m != null && m.length > 1 && !_isAmountString(m)) return m;
    }

    // 4b. Check "trf to <Merchant> Refno" (SBI UPI SMS format)
    final trfMatch = RegExp(
      r'\btrf\s+to\s+([A-Za-z0-9\s&.,\-_]+?)(?:\s+(?:Refno|Ref|on|if\s+not|$))',
      caseSensitive: false,
    ).firstMatch(body);
    if (trfMatch != null) {
      final m = trfMatch.group(1)?.trim();
      if (m != null && m.length > 1 && !_isAmountString(m)) return m;
    }

    // 5. Money in comes "from X" or "by X"; money out goes "to X" or "at X"
    for (final (i, pattern) in (incoming ? [_receivedFromRegex, _paidToRegex] : [_paidToRegex, _receivedFromRegex]).indexed) {
      for (final match in pattern.allMatches(body)) {
        final m = match.group(1)!.trim().replaceAll(RegExp(r'[\s.,_-]+$'), '');
        if (m.length < 2 || _isAmountString(m) || _notANameRegex.hasMatch(m)) continue;
        if (!incoming && i == 1 && m.toLowerCase().contains('bank')) continue; // "from HDFC Bank"
        return m;
      }
    }

    // 7. Check "UPI/DR/<UTR>/<MERCHANT>/<VPA>" or "UPI/<merchant>/"
    final upiDrMatch = RegExp(r'UPI/(?:DR|CR)/\d{8,14}/([^/]+)', caseSensitive: false).firstMatch(body);
    if (upiDrMatch != null) {
      return upiDrMatch.group(1)!.trim();
    }
    final upiSlashMatch = RegExp(r'UPI/([A-Za-z0-9_ -]+)/', caseSensitive: false).firstMatch(body);
    if (upiSlashMatch != null) {
      return upiSlashMatch.group(1)!.trim();
    }

    // 8. If VPA was detected inline (e.g. Navi / GPay), use its handle
    if (vpa != null && vpa.contains('@')) {
      return vpa.split('@').first;
    }

    // 9. Fallback to clean title if title isn't a generic app name
    final cleanedTitle = title.trim();
    final lowerTitle = cleanedTitle.toLowerCase();
    if (cleanedTitle.isNotEmpty &&
        !lowerTitle.contains('payment') &&
        !lowerTitle.contains('transaction') &&
        !lowerTitle.contains('alert') &&
        !lowerTitle.contains('google pay') &&
        !lowerTitle.contains('phonepe') &&
        !lowerTitle.contains('paytm') &&
        !lowerTitle.contains('navi') &&
        !lowerTitle.contains('hdfc') &&
        !lowerTitle.contains('sbi') &&
        !lowerTitle.contains('icici') &&
        !lowerTitle.contains('axis')) {
      return cleanedTitle;
    }

    return '';
  }

  static bool _isAmountString(String str) {
    final lower = str.toLowerCase().trim();
    return lower.startsWith('rs') || lower.startsWith('inr') || lower.startsWith('₹') || RegExp(r'^[\d,.]+$').hasMatch(str);
  }

  String _normalizeMerchant(String raw) {
    if (raw.isEmpty) return '';

    var clean = raw;
    clean = clean.replaceFirst(RegExp(r'^M/S\.?\s+', caseSensitive: false), '');
    clean = clean.replaceAll(RegExp(r'^(?:UPI/|PAYTM-|GPAY-|BIL\*|VPS\*|POS\*|E-COM\*|POS/|NEFT-|IMPS-|\*|\s)+', caseSensitive: false), '');
    clean = clean.replaceAll(RegExp(r'(?:\.com|\.in|@okaxis|@oksbi|@okhdfcbank|@ibl|@ybl|@icici|@paytm|@upi|@axl|@barodampay)$', caseSensitive: false), '');
    clean = clean.replaceAll(RegExp(r'\s+(?:Private\s+Limited|Pvt\s+Ltd|Ltd|India|Bangalore|Mumbai|Delhi|Stores?|Online)\b', caseSensitive: false), '');
    clean = clean.replaceAll(RegExp(r'[-_*/]+'), ' ');
    clean = clean.trim();

    final brand = MerchantRules.brand(clean);
    if (brand != null) return brand;

    if (clean.length > 1) {
      final words = clean.split(' ').where((w) => w.isNotEmpty);
      clean = words.map((w) {
        if (w.length <= 1 || RegExp(r'^(?:[A-Za-z]\.)+$').hasMatch(w)) return w.toUpperCase();
        return w[0].toUpperCase() + w.substring(1).toLowerCase();
      }).join(' ');
    }

    return clean;
  }

  String _detectCategory(String merchant, String text, ParsedPaymentDirection direction) {
    if (direction == ParsedPaymentDirection.investment) return 'Investments';
    if (direction == ParsedPaymentDirection.transfer) return 'Transfers';
    if (direction == ParsedPaymentDirection.refund) return 'Refunds';

    final combined = '$merchant $text'.toLowerCase();

    if (combined.contains('salary') || combined.contains('payroll') || combined.contains('stipend') || combined.contains('bonus')) {
      return 'Salary';
    }

    final tag = MerchantRules.tag(merchant, text);
    if (tag != null) return tag;

    if (direction == ParsedPaymentDirection.inflow) {
      return 'Income';
    }

    return 'General';
  }
}
