class ParsedStatementNarration {
  final String merchant;
  final String? vpa;
  final String? utrRrn;
  final String? referenceNumber;
  final String paymentMethod;
  final String? directionHint; // 'DEBIT' | 'CREDIT' | 'TRANSFER'
  final bool isAtmWithdrawal;
  final bool isUpiLiteTopup;
  final String? categoryHint;

  const ParsedStatementNarration({
    required this.merchant,
    this.vpa,
    this.utrRrn,
    this.referenceNumber,
    required this.paymentMethod,
    this.directionHint,
    this.isAtmWithdrawal = false,
    this.isUpiLiteTopup = false,
    this.categoryHint,
  });
}

/// Deterministic parser for Indian bank CSV / statement narration strings:
/// - `UPI/DR/<UTR>/<MERCHANT>/<VPA>` & `UPI/CR/<UTR>/<MERCHANT>/<VPA>`
/// - `UPI-<MERCHANT>-<VPA>-<IFSC>-<UTR>-<NOTE>` (HDFC)
/// - `NACH/...`, `ACH D-...`, `ECS/...`, `AUTOPAY`
/// - `ATM WDL`, `ATW-...`, `NWD-...`
/// - `UPI LITE` top-ups
/// - `NEFT/...`, `IMPS/...`, `RTGS/...`
class StatementNarrationParser {
  static final RegExp _utr12Regex = RegExp(r'(?<!\d)(\d{12})(?!\d)');
  static final RegExp _vpaRegex = RegExp(r'\b([A-Za-z0-9._-]{2,}@[A-Za-z0-9]{2,})\b(?!\.(?:com|co|in|org|net|COM|CO|IN|ORG|NET)\b)');

  static ParsedStatementNarration parse(String narration) {
    final clean = narration.trim();
    if (clean.isEmpty) {
      return const ParsedStatementNarration(
        merchant: 'Statement Entry',
        paymentMethod: 'STATEMENT',
      );
    }

    final lower = clean.toLowerCase();
    final vpa = _extractVpa(clean);
    final utrMatch = _utr12Regex.firstMatch(clean);
    final utr12 = utrMatch?.group(1);

    // 1. ATM Withdrawal Detection (`ATM WDL`, `ATW-`, `NWD-`, `CASH WDL`)
    if (_isAtmNarration(lower)) {
      return ParsedStatementNarration(
        merchant: 'ATM Withdrawal',
        utrRrn: utr12,
        referenceNumber: utr12 ?? _extractAlnumRef(clean),
        paymentMethod: 'CASH',
        directionHint: 'TRANSFER',
        isAtmWithdrawal: true,
        categoryHint: 'Cash Withdrawal',
      );
    }

    // 2. UPI Lite Top-up (`UPI LITE`, `UPILITE`, `upilite@`)
    if (_isUpiLiteNarration(lower, vpa)) {
      return ParsedStatementNarration(
        merchant: 'UPI Lite Top-Up',
        vpa: vpa,
        utrRrn: utr12,
        referenceNumber: utr12 ?? _extractAlnumRef(clean),
        paymentMethod: 'UPI',
        directionHint: 'TRANSFER',
        isUpiLiteTopup: true,
        categoryHint: 'Transfers',
      );
    }

    // 3. Standard NPCI / SBI / ICICI / Axis slash UPI narration:
    //    `UPI/DR/<UTR>/<MERCHANT>/<VPA>[/...]` or `UPI/CR/<UTR>/<MERCHANT>/<VPA>`
    if (lower.startsWith('upi/') || lower.contains('upi/dr/') || lower.contains('upi/cr/')) {
      final segments = clean.split('/').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      String? dirHint;
      String? slashUtr = utr12;
      String? merchantSeg;
      String? vpaSeg = vpa;

      for (int i = 0; i < segments.length; i++) {
        final seg = segments[i];
        final segUpper = seg.toUpperCase();
        if (segUpper == 'DR') {
          dirHint = 'DEBIT';
        } else if (segUpper == 'CR') {
          dirHint = 'CREDIT';
        } else if (RegExp(r'^\d{12}$').hasMatch(seg)) {
          slashUtr ??= seg;
        } else if (seg.contains('@') && !seg.toLowerCase().endsWith('.com')) {
          vpaSeg ??= seg.toLowerCase();
        } else if (i > 0 &&
            segUpper != 'UPI' &&
            segUpper != 'UPIAR' &&
            segUpper != 'UPIAB' &&
            merchantSeg == null &&
            !RegExp(r'^\d+$').hasMatch(seg)) {
          merchantSeg = seg;
        }
      }

      final resolvedMerchant = _cleanMerchant(
        merchantSeg ?? (vpaSeg != null ? vpaSeg.split('@').first : clean),
      );
      return ParsedStatementNarration(
        merchant: resolvedMerchant,
        vpa: vpaSeg?.toLowerCase(),
        utrRrn: slashUtr,
        referenceNumber: slashUtr ?? _extractAlnumRef(clean),
        paymentMethod: 'UPI',
        directionHint: dirHint,
      );
    }

    // 4. HDFC hyphenated UPI format:
    //    `UPI-<MERCHANT>-<VPA>-<IFSC>-<12_DIGIT_UTR>-<REMARKS>`
    if (lower.startsWith('upi-')) {
      final parts = clean.split('-').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      String? hdfcUtr = utr12;
      String? hdfcVpa;
      String? hdfcMerchant;

      for (int i = 1; i < parts.length; i++) {
        final p = parts[i];
        if (RegExp(r'^\d{12}$').hasMatch(p)) {
          hdfcUtr ??= p;
        } else if (p.contains('@')) {
          hdfcVpa ??= p.toLowerCase();
        } else if (RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$', caseSensitive: false).hasMatch(p)) {
          // Skip IFSC code token
          continue;
        } else if (hdfcMerchant == null && p.length > 1) {
          hdfcMerchant = p;
        }
      }

      return ParsedStatementNarration(
        merchant: _cleanMerchant(
          hdfcMerchant ?? (hdfcVpa != null ? hdfcVpa.split('@').first : clean),
        ),
        vpa: hdfcVpa?.toLowerCase(),
        utrRrn: hdfcUtr,
        referenceNumber: hdfcUtr ?? _extractAlnumRef(clean),
        paymentMethod: 'UPI',
      );
    }

    // 5. NACH / ACH / ECS Auto-debits
    if (lower.startsWith('nach') ||
        lower.startsWith('ach ') ||
        lower.startsWith('ach/') ||
        lower.startsWith('ach-') ||
        lower.startsWith('ecs') ||
        lower.contains('/nach/') ||
        lower.contains('autopay')) {
      final parts = clean.split(RegExp(r'[/\-]+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      final meaningful = parts.where((p) {
        final u = p.toUpperCase();
        return u != 'NACH' &&
            u != 'ACH' &&
            u != 'ECS' &&
            u != 'TP' &&
            u != 'DR' &&
            u != 'CR' &&
            u != 'D' &&
            !RegExp(r'^\d{6,}$').hasMatch(p);
      }).toList();

      final payee = meaningful.isNotEmpty ? _cleanMerchant(meaningful.first) : 'NACH Mandate';
      final isSip = RegExp(r'\b(sip|mutual\s*fund|iccl|bse|zerodha|groww|kuvera|coin|folio|mf)\b',
              caseSensitive: false)
          .hasMatch(clean);

      return ParsedStatementNarration(
        merchant: payee,
        vpa: vpa,
        utrRrn: utr12,
        referenceNumber: utr12 ?? _extractAlnumRef(clean),
        paymentMethod: 'NACH',
        categoryHint: isSip ? 'Investment' : 'Bills',
      );
    }

    // 6. NEFT / IMPS / RTGS
    if (lower.contains('neft') || lower.contains('imps') || lower.contains('rtgs')) {
      final parts = clean.split(RegExp(r'[/\-]+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      final meaningful = parts.where((p) {
        final u = p.toUpperCase();
        return u != 'NEFT' &&
            u != 'IMPS' &&
            u != 'RTGS' &&
            u != 'INWARD' &&
            u != 'OUTWARD' &&
            !RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$', caseSensitive: false).hasMatch(p) &&
            !RegExp(r'^[A-Z0-9]{10,22}$').hasMatch(p);
      }).toList();

      return ParsedStatementNarration(
        merchant: _cleanMerchant(meaningful.isNotEmpty ? meaningful.first : clean),
        vpa: vpa,
        utrRrn: utr12,
        referenceNumber: utr12 ?? _extractAlnumRef(clean),
        paymentMethod: 'NETBANKING',
      );
    }

    // 7. Card POS / ECOM / BillPay
    final cardLike = lower.startsWith('pos') ||
        lower.startsWith('ecom') ||
        lower.startsWith('vps*') ||
        lower.startsWith('bil*') ||
        lower.contains('debit card') ||
        lower.contains('credit card');

    return ParsedStatementNarration(
      merchant: _cleanMerchant(clean),
      vpa: vpa,
      utrRrn: utr12,
      referenceNumber: utr12 ?? _extractAlnumRef(clean),
      paymentMethod: cardLike ? 'CARD' : 'STATEMENT',
    );
  }

  static bool _isAtmNarration(String lower) {
    return lower.contains('atm wdl') ||
        lower.contains('atm cash') ||
        lower.contains('cash wdl') ||
        lower.contains('cash withdrawal') ||
        lower.startsWith('atw-') ||
        lower.startsWith('atw/') ||
        lower.startsWith('nwd-') ||
        lower.startsWith('nwd/') ||
        RegExp(r'\batm\b.*\b(wdl|withdrawn|debit)\b', caseSensitive: false).hasMatch(lower);
  }

  static bool _isUpiLiteNarration(String lower, String? vpa) {
    if (lower.contains('upi lite') || lower.contains('upilite')) return true;
    if (vpa != null && vpa.contains('upilite')) return true;
    return false;
  }

  static String? _extractVpa(String text) {
    for (final match in _vpaRegex.allMatches(text)) {
      final cand = match.group(1)?.trim().toLowerCase();
      if (cand == null) continue;
      if (cand.endsWith('.com') || cand.endsWith('.in') || cand.endsWith('.org') || cand.endsWith('.net')) {
        continue;
      }
      return cand;
    }
    return null;
  }

  static String? _extractAlnumRef(String text) {
    final match = RegExp(r'\b([A-Z]{2,6}\d{6,18}|\d{9,16})\b').firstMatch(text);
    return match?.group(1);
  }

  static String _cleanMerchant(String raw) {
    var s = raw
        .replaceAll(RegExp(r'^(POS|ECOM|VPS\*|BIL\*|IBL\*|ATW-|NWD-)\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.length > 48) s = s.substring(0, 48).trim();
    return s.isEmpty ? 'Statement Entry' : s;
  }
}
