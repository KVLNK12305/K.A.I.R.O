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
    r'(?:(?:\b(?:Rs\.?|INR)|₹)\s*(\d[\d,]*(?:\.\d{1,2})?))|(?:\b(\d[\d,]*(?:\.\d{1,2})?)\s*(?:Rs\.?|INR|₹)\b)|(?:\b(?:debited|credited)\s+by\s+(\d[\d,]*(?:\.\d{1,2})?)\b)',
    caseSensitive: false,
  );

  static final RegExp _refRegex = RegExp(
    r'(?:UPI\s*(?:Ref|Txn)?(?:\s*No)?|Ref(?:\s*No)?|Refno|UTR|RRN|IMPS(?:\s*Ref)?|Txn\s*(?:ID|Id|No|Number)|UPI:)[\s:/-]*([A-Za-z0-9]{6,25})',
    caseSensitive: false,
  );

  static final RegExp _utr12Regex = RegExp(
    r'(?:UPI\s*(?:Ref|Txn)?(?:\s*No)?|Ref(?:\s*No)?|Refno|UTR|RRN|IMPS(?:\s*Ref)?|Txn\s*(?:ID|Id|No|Number)|UPI:|UPI/)[\s:/-]*(\d{12})\b',
    caseSensitive: false,
  );

  static final RegExp _accountHintRegex = RegExp(
    r'(?:A/?C|Acct|Account|Card(?:\s*ending(?:\s*in|\s*with)?)?)\s*(?:no\.?)?\s*[*xX\s-]*(\d{3,4})\b',
    caseSensitive: false,
  );

  static final RegExp _vpaRegex = RegExp(
    r'\b([A-Za-z0-9._-]{2,}@[A-Za-z0-9]{2,})\b',
  );

  static final RegExp _paidToRegex = RegExp(
    r'(?:paid\s+to|sent\s+to|to|at)\s+([A-Za-z0-9\s&.,\-_]+?)(?:\s+(?:using|via|on|from|ref|upi|a/c|card|\.|$))',
    caseSensitive: false,
  );

  static final RegExp _receivedFromRegex = RegExp(
    r'(?:received\s+from|from|by)\s+([A-Za-z0-9\s&.,\-_]+?)(?:\s+(?:on|via|ref|upi|a/c|\.|$))',
    caseSensitive: false,
  );

  static final RegExp _otpRegex = RegExp(
    r'(?:\botp\b|one[\s-]time\s+password|verification\s+code|security\s+code|do\s+not\s+share(?:\s+this|\s+it|\s+your)?|\bpin\s+is\b|\bcvv\b|valid\s+for\s+\d+\s+min)',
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

    // 1. Check payment status
    final status = _detectStatus(combined);
    final amount = _extractAmount(combined);
    if (status == ParsedPaymentStatus.failed) {
      if (amount == null || amount <= 0) return null;
      return ParsedPaymentInfo(
        amount: amount,
        direction: ParsedPaymentDirection.outflow,
        status: ParsedPaymentStatus.failed,
        merchantOrEntity: _extractRawMerchant(title, body),
        rawMerchant: _extractRawMerchant(title, body),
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

    // 4. Extract Reference Number & strict 12-digit UTR/RRN
    final refMatch = _refRegex.firstMatch(combined);
    final referenceNumber = refMatch?.group(1)?.trim();
    final utrRrn = _extractUtr12(combined, referenceNumber);

    // 5. Extract Account Hint & last 4 digits
    final acctMatch = _accountHintRegex.firstMatch(combined);
    final acctDigits = acctMatch?.group(1)?.trim();
    final accountHint = acctDigits != null ? 'XX$acctDigits' : null;
    final accountLast4 = (acctDigits != null && acctDigits.length == 4) ? acctDigits : null;

    // 6. Extract VPA & Merchant
    final vpa = _extractVpa(combined);
    final rawMerchant = _extractRawMerchant(title, body, vpa: vpa);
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
    for (final match in _vpaRegex.allMatches(text)) {
      final candidate = match.group(1)?.trim();
      if (candidate == null) continue;
      final lower = candidate.toLowerCase();
      // Skip common email domains so customer support emails aren't mistaken for VPAs
      if (lower.endsWith('.com') ||
          lower.endsWith('.in') ||
          lower.endsWith('.org') ||
          lower.endsWith('.net') ||
          lower.endsWith('.co')) {
        continue;
      }
      return lower;
    }
    return null;
  }

  bool _isAtmWithdrawal(String text) {
    final lower = text.toLowerCase();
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
    final lower = text.toLowerCase();
    if (lower.contains('failed') ||
        lower.contains('declined') ||
        lower.contains('unsuccessful') ||
        lower.contains('cancelled') ||
        lower.contains('timed out')) {
      return ParsedPaymentStatus.failed;
    }
    if (lower.contains('pending') || lower.contains('processing')) {
      return ParsedPaymentStatus.pending;
    }
    if (lower.contains('reversed')) {
      return ParsedPaymentStatus.reversed;
    }
    return ParsedPaymentStatus.success;
  }

  ParsedPaymentDirection _detectDirection(String text) {
    final lower = text.toLowerCase();

    // 1. Refunds & Reversals
    if (lower.contains('refund') || lower.contains('cashback') || lower.contains('reversal')) {
      return ParsedPaymentDirection.refund;
    }

    // 2. Investments & Capital Allocations
    if (RegExp(r'\b(invested|investment|mutual fund|sip|zerodha|groww|folio|etf|stocks|smallcase)\b', caseSensitive: false).hasMatch(lower)) {
      return ParsedPaymentDirection.investment;
    }

    // 3. Transfers (self / between accounts)
    if (lower.contains('transferred to self') ||
        lower.contains('self transfer') ||
        lower.contains('sent to self') ||
        lower.contains('own account') ||
        (lower.contains('transferred') && lower.contains('a/c') && lower.contains('to'))) {
      return ParsedPaymentDirection.transfer;
    }

    // 4. Inflows
    if (lower.contains('credited') ||
        lower.contains('received') ||
        lower.contains('salary') ||
        lower.contains('deposited')) {
      return ParsedPaymentDirection.inflow;
    }

    // 5. Outflows
    if (lower.contains('paid') ||
        lower.contains('debited') ||
        lower.contains('sent') ||
        lower.contains('spent') ||
        lower.contains('purchase') ||
        lower.contains('withdrawn')) {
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

    return double.tryParse(rawStr);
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

  String _extractRawMerchant(String title, String body, {String? vpa}) {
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

    // 5. Check "paid to X", "sent to X", "to X"
    final paidMatch = _paidToRegex.firstMatch(body);
    if (paidMatch != null) {
      final m = paidMatch.group(1)?.trim();
      if (m != null && m.length > 1 && !_isAmountString(m)) return m;
    }

    // 6. Check "received from X", "from X", "by X"
    final recvMatch = _receivedFromRegex.firstMatch(body);
    if (recvMatch != null) {
      final m = recvMatch.group(1)?.trim();
      if (m != null && m.length > 1 && !_isAmountString(m)) return m;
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
    clean = clean.replaceAll(RegExp(r'^(?:UPI/|PAYTM-|GPAY-|BIL\*|VPS\*|POS\*|E-COM\*|POS/|NEFT-|IMPS-|\*|\s)+', caseSensitive: false), '');
    clean = clean.replaceAll(RegExp(r'(?:\.com|\.in|@okaxis|@oksbi|@okhdfcbank|@ibl|@ybl|@icici|@paytm|@upi|@axl|@barodampay)$', caseSensitive: false), '');
    clean = clean.replaceAll(RegExp(r'\s+(?:Private\s+Limited|Pvt\s+Ltd|Ltd|India|Bangalore|Mumbai|Delhi|Stores?|Online)\b', caseSensitive: false), '');
    clean = clean.replaceAll(RegExp(r'[-_*/]+'), ' ');
    clean = clean.trim();

    final lower = clean.toLowerCase();
    if (lower.contains('swiggy')) return 'Swiggy';
    if (lower.contains('zomato')) return 'Zomato';
    if (lower.contains('blinkit')) return 'Blinkit';
    if (lower.contains('zepto')) return 'Zepto';
    if (lower.contains('instamart')) return 'Instamart';
    if (lower.contains('bigbasket')) return 'BigBasket';
    if (lower.contains('uber')) return 'Uber';
    if (lower.contains('ola')) return 'Ola';
    if (lower.contains('rapido')) return 'Rapido';
    if (lower.contains('netflix')) return 'Netflix';
    if (lower.contains('spotify')) return 'Spotify';
    if (lower.contains('amazon') || lower.contains('amzn')) return 'Amazon';
    if (lower.contains('flipkart')) return 'Flipkart';
    if (lower.contains('myntra')) return 'Myntra';
    if (lower.contains('zara')) return 'Zara';
    if (lower.contains('zerodha')) return 'Zerodha';
    if (lower.contains('groww')) return 'Groww';
    if (lower.contains('airtel')) return 'Airtel';
    if (lower.contains('jio')) return 'Jio';
    if (lower.contains('irctc')) return 'IRCTC';

    if (clean.length > 1) {
      final words = clean.split(' ').where((w) => w.isNotEmpty);
      clean = words.map((w) {
        if (w.length <= 1) return w.toUpperCase();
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

    if (combined.contains('swiggy') ||
        combined.contains('zomato') ||
        combined.contains('mcdonald') ||
        combined.contains('starbucks') ||
        combined.contains('kfc') ||
        combined.contains('domino') ||
        combined.contains('subway') ||
        combined.contains('burger') ||
        combined.contains('pizza') ||
        combined.contains('chaayos') ||
        combined.contains('restaurant') ||
        combined.contains('cafe') ||
        combined.contains('dining') ||
        combined.contains('blinkit') ||
        combined.contains('zepto') ||
        combined.contains('instamart') ||
        combined.contains('bigbasket') ||
        combined.contains('grocery') ||
        combined.contains('supermarket')) {
      return 'Food';
    }

    if (combined.contains('uber') ||
        combined.contains('ola') ||
        combined.contains('rapido') ||
        combined.contains('metro') ||
        combined.contains('fuel') ||
        combined.contains('petrol') ||
        combined.contains('diesel') ||
        combined.contains('shell') ||
        combined.contains('indian oil') ||
        combined.contains('iocl') ||
        combined.contains('hpcl') ||
        combined.contains('bpcl') ||
        combined.contains('fastag') ||
        combined.contains('toll') ||
        combined.contains('irctc') ||
        combined.contains('flight') ||
        combined.contains('airline')) {
      return 'Transport';
    }

    if (combined.contains('netflix') ||
        combined.contains('spotify') ||
        combined.contains('youtube') ||
        combined.contains('prime video') ||
        combined.contains('hotstar') ||
        combined.contains('apple') ||
        combined.contains('google storage') ||
        combined.contains('github') ||
        combined.contains('chatgpt') ||
        combined.contains('openai') ||
        combined.contains('claude') ||
        combined.contains('midjourney') ||
        combined.contains('aws') ||
        combined.contains('digitalocean')) {
      return 'Subscriptions';
    }

    if (combined.contains('amazon') ||
        combined.contains('flipkart') ||
        combined.contains('myntra') ||
        combined.contains('ajio') ||
        combined.contains('meesho') ||
        combined.contains('nykaa') ||
        combined.contains('zara') ||
        combined.contains('h&m') ||
        combined.contains('uniqlo') ||
        combined.contains('decathlon') ||
        combined.contains('shopping')) {
      return 'Shopping';
    }

    if (combined.contains('electricity') ||
        combined.contains('bescom') ||
        combined.contains('water') ||
        combined.contains('gas') ||
        combined.contains('airtel') ||
        combined.contains('jio') ||
        combined.contains('broadband') ||
        combined.contains('wifi') ||
        combined.contains('bill')) {
      return 'Bills';
    }

    if (combined.contains('cult') ||
        combined.contains('gym') ||
        combined.contains('fitness') ||
        combined.contains('pharmacy') ||
        combined.contains('apollo') ||
        combined.contains('1mg') ||
        combined.contains('pharmeasy') ||
        combined.contains('medplus') ||
        combined.contains('hospital') ||
        combined.contains('clinic')) {
      return 'Health';
    }

    if (combined.contains('bookmyshow') ||
        combined.contains('pvr') ||
        combined.contains('inox') ||
        combined.contains('cinepolis') ||
        combined.contains('movie') ||
        combined.contains('cinema') ||
        combined.contains('steam') ||
        combined.contains('playstation')) {
      return 'Entertainment';
    }

    if (direction == ParsedPaymentDirection.inflow) {
      return 'Income';
    }

    return 'General';
  }
}
