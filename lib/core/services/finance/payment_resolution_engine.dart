import 'package:isar/isar.dart';
import '../../models/financial_event.dart';
import '../../models/raw_financial_transaction.dart';
import '../../models/account.dart';
import 'auto_tagger_service.dart';
import 'payment_ingestion_adapter.dart';

class PaymentResolutionEngine {
  final Isar isar;

  PaymentResolutionEngine(this.isar);

  static const Duration dedupWindow = Duration(minutes: 2);

  /// Computes a deterministic deduplication fingerprint.
  /// Rounds timestamp to a 15-minute bucket so near-simultaneous notifications/SMS
  /// for the same transaction match, while separate purchases throughout the day remain unique.
  static String computeFingerprint({
    required double amount,
    required DateTime timestamp,
    required String merchant,
    String? referenceNumber,
    String? accountHint,
  }) {
    if (referenceNumber != null && referenceNumber.trim().isNotEmpty) {
      return 'ref:${referenceNumber.trim().toUpperCase()}';
    }

    final bucketMinute = (timestamp.minute ~/ 15) * 15;
    final bucketDate = DateTime(timestamp.year, timestamp.month, timestamp.day, timestamp.hour, bucketMinute);
    final normMerchant = normalizeMerchant(merchant).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final normAmount = amount.toStringAsFixed(2);
    final normAcct = accountHint?.trim().toLowerCase() ?? '';

    final raw = '$normAmount|$bucketDate|$normMerchant|$normAcct';
    return _fnv1a64('fp', raw);
  }

  static String computeRawHash(RawFinancialTransaction raw) {
    final payload = raw.rawPayload.isNotEmpty
        ? raw.rawPayload
        : '${raw.source}|${raw.amount.toStringAsFixed(2)}|${raw.timestamp.millisecondsSinceEpoch}|${raw.rawTitle}|${raw.rawBody}';
    return _fnv1a64('raw', payload);
  }

  static String _fnv1a64(String prefix, String input) {
    int hash = 0xcbf29ce484222325;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0x7FFFFFFFFFFFFFFF;
    }
    return '${prefix}_${hash.toRadixString(16).padLeft(16, '0')}';
  }

  /// Pure 2-tier duplicate matcher:
  /// 1) Match on 12-digit UTR/RRN or referenceNumber if present in both.
  /// 2) Fallback: match on exact amount + same direction/type + timestamp within ±2 minutes.
  static FinancialEvent? findDuplicateMatch(
    FinancialEvent candidate,
    Iterable<FinancialEvent> existingEvents,
  ) {
    final candUtr = (candidate.utrRrn ?? '').trim().toUpperCase();
    final candRef = (candidate.referenceNumber ?? '').trim().toUpperCase();

    for (final existing in existingEvents) {
      final exUtr = (existing.utrRrn ?? '').trim().toUpperCase();
      final exRef = (existing.referenceNumber ?? '').trim().toUpperCase();

      if (candUtr.isNotEmpty && (candUtr == exUtr || candUtr == exRef)) {
        return existing;
      }
      if (candRef.isNotEmpty && (candRef == exRef || candRef == exUtr)) {
        return existing;
      }
    }

    for (final existing in existingEvents) {
      final sameAmount = (candidate.amount - existing.amount).abs() < 0.005;
      final sameType = candidate.type == existing.type;
      final withinWindow = candidate.timestamp.difference(existing.timestamp).abs() <= dedupWindow;

      if (sameAmount && sameType && withinWindow) {
        return existing;
      }

      // Tier 2b: Batch CSV / Statement backfill matching on same calendar day
      // when statement row has midnight timestamp (no time-of-day) and shares
      // a merchant/ATM/method signature with a live SMS/NOTIFICATION row.
      final candIsStmt = candidate.source == 'STATEMENT';
      final exIsStmt = existing.source == 'STATEMENT';
      if (candIsStmt != exIsStmt && sameAmount && sameType) {
        final sameDay = candidate.timestamp.year == existing.timestamp.year &&
            candidate.timestamp.month == existing.timestamp.month &&
            candidate.timestamp.day == existing.timestamp.day;
        if (sameDay && _sharesStatementSignature(candidate, existing)) {
          return existing;
        }
      }
    }

    return null;
  }

  static bool _sharesStatementSignature(FinancialEvent a, FinancialEvent b) {
    final aVpa = a.vpaOrMerchant.trim().toLowerCase();
    final bVpa = b.vpaOrMerchant.trim().toLowerCase();
    if (aVpa.contains('@') && bVpa.contains('@') && aVpa == bVpa) {
      return true;
    }

    final aText = '${a.merchantOrEntity} ${a.vpaOrMerchant} ${a.notes}'.toLowerCase();
    final bText = '${b.merchantOrEntity} ${b.vpaOrMerchant} ${b.notes}'.toLowerCase();
    if ((aText.contains('atm') || a.category == 'Cash Withdrawal') &&
        (bText.contains('atm') || b.category == 'Cash Withdrawal')) {
      return true;
    }
    if ((aText.contains('upi lite') || aText.contains('upilite')) &&
        (bText.contains('upi lite') || bText.contains('upilite'))) {
      return true;
    }

    final aClean = normalizeMerchant(a.merchantOrEntity)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    final bClean = normalizeMerchant(b.merchantOrEntity)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (aClean.length >= 4 && bClean.length >= 4) {
      return aClean.contains(bClean) || bClean.contains(aClean);
    }
    return false;
  }

  /// Merges complementary metadata from an incoming duplicate (e.g. bank SMS after UPI app
  /// notification or vice versa) into [target] without creating a second transaction.
  /// Returns true if [target] was enriched.
  static bool mergeRicherMetadata(FinancialEvent target, FinancialEvent incoming) {
    bool changed = false;

    bool isGenericName(String s) {
      final lower = s.trim().toLowerCase();
      return lower.isEmpty ||
          lower == 'unknown' ||
          lower == 'general outflow' ||
          lower == 'debit / outflow' ||
          lower == 'credit / inflow';
    }

    // Preserve VPA if incoming has one and target doesn't
    final incomingHasVpa = incoming.vpaOrMerchant.contains('@');
    final targetHasVpa = target.vpaOrMerchant.contains('@');
    if (incomingHasVpa && !targetHasVpa) {
      target.vpaOrMerchant = incoming.vpaOrMerchant;
      changed = true;
    } else if (isGenericName(target.vpaOrMerchant) && !isGenericName(incoming.vpaOrMerchant)) {
      target.vpaOrMerchant = incoming.vpaOrMerchant;
      changed = true;
    }

    // Prefer richer human merchant label (e.g. "Ramesh Chai" over "9876543210" or "Unknown")
    final targetDigitsOnly = RegExp(r'^\d+$').hasMatch(target.merchantOrEntity.trim());
    final incomingDigitsOnly = RegExp(r'^\d+$').hasMatch(incoming.merchantOrEntity.trim());
    if ((isGenericName(target.merchantOrEntity) || (targetDigitsOnly && !incomingDigitsOnly)) &&
        !isGenericName(incoming.merchantOrEntity)) {
      target.merchantOrEntity = incoming.merchantOrEntity;
      changed = true;
    }

    // Prefer UTR/RRN & referenceNumber if missing
    if ((target.utrRrn == null || target.utrRrn!.isEmpty) &&
        incoming.utrRrn != null &&
        incoming.utrRrn!.isNotEmpty) {
      target.utrRrn = incoming.utrRrn;
      changed = true;
    }
    if ((target.referenceNumber == null || target.referenceNumber!.isEmpty) &&
        incoming.referenceNumber != null &&
        incoming.referenceNumber!.isNotEmpty) {
      target.referenceNumber = incoming.referenceNumber;
      changed = true;
    }

    // Prefer accountLast4 from bank SMS if UPI notification lacked it
    if ((target.accountLast4 == null || target.accountLast4!.isEmpty) &&
        incoming.accountLast4 != null &&
        incoming.accountLast4!.isNotEmpty) {
      target.accountLast4 = incoming.accountLast4;
      changed = true;
    }

    if (target.sourceAccountId == null && incoming.sourceAccountId != null) {
      target.sourceAccountId = incoming.sourceAccountId;
      changed = true;
    }
    if (target.destinationAccountId == null && incoming.destinationAccountId != null) {
      target.destinationAccountId = incoming.destinationAccountId;
      changed = true;
    }

    // Upgrade generic category if complementary source identified a real one
    if ((target.category == 'General' || target.category.isEmpty) &&
        incoming.category != 'General' &&
        incoming.category.isNotEmpty) {
      target.category = incoming.category;
      target.needsReview = incoming.needsReview;
      changed = true;
    }
    if (target.emoji.isEmpty && incoming.emoji.isNotEmpty) {
      target.emoji = incoming.emoji;
      changed = true;
    }

    if (incoming.isSelfTransfer && !target.isSelfTransfer) {
      target.isSelfTransfer = true;
      target.type = FinancialEventType.transfer;
      target.category = 'Transfers';
      target.emoji = '🔄';
      target.needsReview = false;
      changed = true;
    }

    return changed;
  }

  /// Checks whether [raw] is a credit card bill repayment (`Bank -> CreditCard`) rather than consumption spend.
  static bool isCreditCardBillPayment(RawFinancialTransaction raw, List<Account> ownAccounts) {
    final text = '${raw.rawTitle} ${raw.rawBody} ${raw.rawMerchant} ${raw.vpa}'.toLowerCase();
    final isCardPurchase = text.contains('spent on credit card') ||
        text.contains('spent on card') ||
        text.contains('card purchase') ||
        text.contains('atm wdl');
    if (isCardPurchase) return false;

    final hasBillVerb = text.contains('payment') ||
        text.contains('paid') ||
        text.contains('bill') ||
        text.contains('repay') ||
        text.contains('settled') ||
        text.contains('towards') ||
        text.contains('debited') ||
        text.contains('sent');

    if (text.contains('cc payment') ||
        text.contains('credit card bill') ||
        text.contains('credit card payment') ||
        text.contains('card bill payment') ||
        (text.contains('cred') && (text.contains('cred@') || text.contains('cred.club') || text.contains('paid to cred') || text.contains('trf to cred') || raw.rawMerchant.trim().toLowerCase() == 'cred'))) {
      return hasBillVerb || raw.direction.toUpperCase() == 'DEBIT' || raw.direction.toUpperCase() == 'TRANSFER';
    }

    if (text.contains('billdesk') && (text.contains('card') || text.contains('cc '))) {
      return true;
    }

    for (final acc in ownAccounts) {
      if (acc.type != AccountType.creditCard) continue;
      final last4 = (acc.accountLast4 ?? '').trim();
      if (last4.isEmpty) continue;
      final mentionsTrackedCard = text.contains(last4) &&
          (text.contains('card') || text.contains('cc') || text.contains('bill') || text.contains('cred'));
      final isOutgoingRepayment = raw.direction.toUpperCase() == 'DEBIT' ||
          text.contains('towards') ||
          text.contains('payment');
      if (mentionsTrackedCard && isOutgoingRepayment && raw.accountLast4 != last4) {
        return true;
      }
    }

    return false;
  }

  /// Checks whether [raw] matches an own account VPA, UPI Lite load, credit card repayment, or self-transfer phrase.
  static bool isOwnAccountTransfer(RawFinancialTransaction raw, List<Account> ownAccounts) {
    if (raw.isUpiLiteTopup) return true;
    if (isCreditCardBillPayment(raw, ownAccounts)) return true;

    final rawVpa = raw.vpa.trim().toLowerCase();
    if (rawVpa.isNotEmpty) {
      for (final acc in ownAccounts) {
        final accVpa = (acc.vpa ?? '').trim().toLowerCase();
        if (accVpa.isNotEmpty && accVpa == rawVpa) {
          return true;
        }
      }
    }

    final text = '${raw.rawTitle} ${raw.rawBody} ${raw.rawMerchant}'.toLowerCase();
    if (text.contains('transferred to self') ||
        text.contains('self transfer') ||
        text.contains('sent to self') ||
        text.contains('own account') ||
        text.contains('inter-account') ||
        (text.contains('transfer') && text.contains('to') && text.contains('account'))) {
      return true;
    }

    return raw.direction.toUpperCase() == 'TRANSFER' && !raw.isAtmWithdrawal;
  }

  /// Ingests and resolves a batch of raw transactions.
  Future<IngestionResult> resolveBatch(
    List<RawFinancialTransaction> rawTransactions, {
    required String sourceName,
    int initialIgnoredCount = 0,
    List<String> initialErrors = const [],
    void Function(FinancialEvent event)? onNeedsReview,
  }) async {
    int persisted = 0;
    int duplicates = 0;
    int resolved = 0;
    int ignored = initialIgnoredCount;
    final errors = List<String>.from(initialErrors);

    for (final raw in rawTransactions) {
      try {
        final outcome = await resolveSingle(raw, onNeedsReview: onNeedsReview);
        if (outcome == ResolutionOutcome.persistedAndResolved) {
          persisted++;
          resolved++;
        } else if (outcome == ResolutionOutcome.duplicateSkipped) {
          persisted++;
          duplicates++;
        } else {
          ignored++;
        }
      } catch (e) {
        ignored++;
        errors.add('Failed to resolve transaction: $e');
      }
    }

    return IngestionResult(
      source: sourceName,
      totalReceived: rawTransactions.length + initialIgnoredCount,
      newPersisted: persisted,
      duplicatesSkipped: duplicates,
      resolvedEventsCreated: resolved,
      ignoredOrFailed: ignored,
      errorMessages: errors,
    );
  }

  /// Ingests and resolves a single raw transaction.
  Future<ResolutionOutcome> resolveSingle(
    RawFinancialTransaction raw, {
    void Function(FinancialEvent event)? onNeedsReview,
  }) async {
    if (raw.amount <= 0) {
      return ResolutionOutcome.ignored;
    }

    if (raw.rawHash.isEmpty) {
      raw.rawHash = computeRawHash(raw);
    }

    if (raw.fingerprint.isEmpty) {
      raw.fingerprint = computeFingerprint(
        amount: raw.amount,
        timestamp: raw.timestamp,
        merchant: raw.rawMerchant.isNotEmpty ? raw.rawMerchant : raw.rawTitle,
        referenceNumber: raw.utrRrn ?? raw.referenceNumber,
        accountHint: raw.accountLast4 ?? raw.sourceAccountHint,
      );
    }

    // 1. Strict rawHash idempotency check (exact duplicate payload re-delivery)
    final existingHashRaw = await isar.rawFinancialTransactions
        .filter()
        .rawHashEqualTo(raw.rawHash)
        .findFirst();
    if (existingHashRaw != null) {
      return ResolutionOutcome.duplicateSkipped;
    }

    final accounts = await isar.accounts.where().findAll();
    var classification = _classify(raw, accounts);

    // Stage 1 & Stage 2 Auto-Tagger (VpaRule dictionary + amount/time heuristics)
    if (classification.type == FinancialEventType.outflow) {
      final tagMatch = await AutoTaggerService.matchAndRecordHit(
        isar: isar,
        vpa: raw.vpa,
        merchant: classification.normalizedMerchant,
        body: '${raw.rawTitle} ${raw.rawBody}',
        amount: raw.amount,
        timestamp: raw.timestamp,
      );
      if (tagMatch != null) {
        classification = _ClassificationResult(
          type: classification.type,
          category: tagMatch.tagId,
          emoji: tagMatch.emoji,
          normalizedMerchant: classification.normalizedMerchant,
          isInferred: false,
          isSelfTransfer: false,
          needsReview: false,
        );
      }
    }

    Account? upiLiteAccount;
    if (raw.isUpiLiteTopup || raw.isUpiLiteSpend) {
      upiLiteAccount = accounts.where((a) => a.type == AccountType.upiLite).firstOrNull;
      if (upiLiteAccount == null) {
        final createdLite = Account()
          ..name = 'UPI Lite Wallet'
          ..type = AccountType.upiLite
          ..currentBalance = 0.0
          ..institution = 'UPI Lite'
          ..lastReconciled = DateTime.now();
        await isar.writeTxn(() async {
          await isar.accounts.put(createdLite);
        });
        upiLiteAccount = createdLite;
      }
    }

    final isCardRepay = isCreditCardBillPayment(raw, accounts);
    final matchedAccount = raw.isUpiLiteSpend
        ? upiLiteAccount
        : _matchAccountInList(
            accounts,
            accountLast4: raw.accountLast4,
            hint: raw.sourceAccountHint,
          );
    final destAccount = raw.isAtmWithdrawal
        ? accounts.where((a) => a.type == AccountType.cash).firstOrNull
        : (raw.isUpiLiteTopup
            ? upiLiteAccount
            : (isCardRepay ? _matchCreditCardAccount(raw, accounts) : null));

    final candidate = FinancialEvent()
      ..amount = raw.amount
      ..currency = raw.currency
      ..type = classification.type
      ..category = classification.category
      ..emoji = classification.emoji
      ..merchantOrEntity = classification.normalizedMerchant
      ..vpaOrMerchant = raw.vpa.isNotEmpty ? raw.vpa : classification.normalizedMerchant
      ..accountLast4 = raw.accountLast4
      ..isSelfTransfer = classification.isSelfTransfer
      ..sourceAccountId = matchedAccount?.id
      ..destinationAccountId = destAccount?.id
      ..notes = raw.rawBody.isNotEmpty ? raw.rawBody : raw.rawTitle
      ..timestamp = raw.timestamp
      ..referenceNumber = raw.referenceNumber ?? raw.utrRrn
      ..utrRrn = raw.utrRrn
      ..rawHash = raw.rawHash
      ..needsReview = classification.needsReview
      ..source = raw.source
      ..confidence = classification.isInferred ? 'inferred' : 'observed';

    // 2. Check 2-tier deduplication against existing FinancialEvents (UTR/RRN or ±2 min window)
    final existingMatch = await _findExistingEventMatch(candidate);
    if (existingMatch != null) {
      final previousSourceAccountId = existingMatch.sourceAccountId;
      final previousDestAccountId = existingMatch.destinationAccountId;
      final wasSelfTransfer = existingMatch.isSelfTransfer;

      final enriched = mergeRicherMetadata(existingMatch, candidate);

      await isar.writeTxn(() async {
        raw.isResolved = true;
        raw.resolvedFinancialEventId = existingMatch.id;
        await isar.rawFinancialTransactions.put(raw);

        if (enriched) {
          await isar.financialEvents.put(existingMatch);
        }

        // If bank SMS arrived second and linked sourceAccountId for the first time, update balance once
        if (previousSourceAccountId == null && existingMatch.sourceAccountId != null) {
          final acc = await isar.accounts.get(existingMatch.sourceAccountId!);
          if (acc != null) {
            _applyAccountDelta(acc, existingMatch.type, existingMatch.amount, isSource: true);
            await isar.accounts.put(acc);
          }
        }
        if (previousDestAccountId == null && existingMatch.destinationAccountId != null) {
          final dest = await isar.accounts.get(existingMatch.destinationAccountId!);
          if (dest != null) {
            _applyAccountDelta(dest, existingMatch.type, existingMatch.amount, isSource: false);
            await isar.accounts.put(dest);
          }
        }
        // Keep compiler happy about unused check if needed
        if (wasSelfTransfer != existingMatch.isSelfTransfer) {
          await isar.financialEvents.put(existingMatch);
        }
      });

      return ResolutionOutcome.duplicateSkipped;
    }

    // 3. Persist new RawFinancialTransaction + FinancialEvent atomically
    await isar.writeTxn(() async {
      await isar.rawFinancialTransactions.put(raw);
      await isar.financialEvents.put(candidate);

      raw.isResolved = true;
      raw.resolvedFinancialEventId = candidate.id;
      await isar.rawFinancialTransactions.put(raw);

      if (matchedAccount != null) {
        _applyAccountDelta(matchedAccount, candidate.type, candidate.amount, isSource: true);
        await isar.accounts.put(matchedAccount);
      }
      if (destAccount != null && destAccount.id != matchedAccount?.id) {
        _applyAccountDelta(destAccount, candidate.type, candidate.amount, isSource: false);
        await isar.accounts.put(destAccount);
      }
    });

    if (candidate.needsReview) {
      onNeedsReview?.call(candidate);
    }

    return ResolutionOutcome.persistedAndResolved;
  }

  void _applyAccountDelta(
    Account account,
    FinancialEventType type,
    double amount, {
    required bool isSource,
  }) {
    if (isSource) {
      if (type == FinancialEventType.outflow ||
          type == FinancialEventType.investment ||
          type == FinancialEventType.transfer) {
        account.currentBalance -= amount;
      } else if (type == FinancialEventType.inflow) {
        account.currentBalance += amount;
      }
    } else {
      if (type == FinancialEventType.transfer || type == FinancialEventType.investment) {
        account.currentBalance += amount;
      }
    }
  }

  Future<FinancialEvent?> _findExistingEventMatch(FinancialEvent candidate) async {
    final candidates = <FinancialEvent>[];

    if (candidate.utrRrn != null && candidate.utrRrn!.isNotEmpty) {
      final byUtr = await isar.financialEvents
          .filter()
          .utrRrnEqualTo(candidate.utrRrn!)
          .findAll();
      candidates.addAll(byUtr);
    }

    if (candidate.referenceNumber != null && candidate.referenceNumber!.isNotEmpty) {
      final byRef = await isar.financialEvents
          .filter()
          .referenceNumberEqualTo(candidate.referenceNumber!)
          .findAll();
      candidates.addAll(byRef);
    }

    final isStatement = candidate.source == 'STATEMENT';
    final windowStart = isStatement
        ? DateTime(candidate.timestamp.year, candidate.timestamp.month, candidate.timestamp.day)
        : candidate.timestamp.subtract(dedupWindow);
    final windowEnd = isStatement
        ? DateTime(candidate.timestamp.year, candidate.timestamp.month, candidate.timestamp.day, 23, 59, 59, 999)
        : candidate.timestamp.add(dedupWindow);
    final byTime = await isar.financialEvents
        .filter()
        .timestampBetween(windowStart, windowEnd, includeLower: true, includeUpper: true)
        .findAll();
    candidates.addAll(byTime);

    return findDuplicateMatch(candidate, candidates);
  }

  _ClassificationResult _classify(RawFinancialTransaction raw, List<Account> ownAccounts) {
    final text = '${raw.rawTitle} ${raw.rawBody} ${raw.rawMerchant}'.toLowerCase();

    // 1. ATM Cash Withdrawal -> Transfer into Cash Wallet
    if (raw.isAtmWithdrawal) {
      return const _ClassificationResult(
        type: FinancialEventType.transfer,
        category: 'Cash Withdrawal',
        emoji: '💵',
        normalizedMerchant: 'ATM Cash Withdrawal',
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    // 2. Self-Transfer / Own Account / UPI Lite top-up / Credit Card bill repayment
    final isCardRepay = isCreditCardBillPayment(raw, ownAccounts);
    if (isOwnAccountTransfer(raw, ownAccounts)) {
      return _ClassificationResult(
        type: FinancialEventType.transfer,
        category: 'Transfers',
        emoji: isCardRepay ? '💳' : (raw.isUpiLiteTopup ? '⚡' : '🔄'),
        normalizedMerchant: raw.isUpiLiteTopup
            ? 'UPI Lite Top-Up'
            : (isCardRepay ? 'Credit Card Bill Payment' : 'Self-Transfer'),
        isInferred: false,
        isSelfTransfer: true,
        needsReview: false,
      );
    }

    // 3. Investments (Capital Allocation)
    if (text.contains('invested') ||
        text.contains('investment') ||
        text.contains('mutual fund') ||
        text.contains('sip') ||
        text.contains('zerodha') ||
        text.contains('groww') ||
        text.contains('folio') ||
        text.contains('etf') ||
        text.contains('stocks') ||
        text.contains('broker')) {
      return _ClassificationResult(
        type: FinancialEventType.investment,
        category: 'Investments',
        emoji: '📈',
        normalizedMerchant: normalizeMerchant(raw.rawMerchant.isNotEmpty ? raw.rawMerchant : 'Investment'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    // 4. Inflow & Refunds
    if (text.contains('refund') || text.contains('cashback') || text.contains('reversal')) {
      return _ClassificationResult(
        type: FinancialEventType.inflow,
        category: 'Refunds',
        emoji: '↩️',
        normalizedMerchant: normalizeMerchant(raw.rawMerchant.isNotEmpty ? raw.rawMerchant : 'Refund'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    if (text.contains('salary') || text.contains('payroll') || text.contains('stipend')) {
      return _ClassificationResult(
        type: FinancialEventType.inflow,
        category: 'Salary',
        emoji: '💰',
        normalizedMerchant: normalizeMerchant(raw.rawMerchant.isNotEmpty ? raw.rawMerchant : 'Salary'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    if (raw.direction.toUpperCase() == 'CREDIT' ||
        text.contains('credited') ||
        text.contains('received') ||
        text.contains('deposit')) {
      return _ClassificationResult(
        type: FinancialEventType.inflow,
        category: 'Income',
        emoji: '💰',
        normalizedMerchant: normalizeMerchant(raw.rawMerchant.isNotEmpty ? raw.rawMerchant : 'Income'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    // 5. Outflow / Consumption Spending
    final normMerchant = normalizeMerchant(raw.rawMerchant.isNotEmpty ? raw.rawMerchant : raw.rawTitle);
    final category = _categorizeMerchant(normMerchant, text);
    final isUnknown = category == 'General';

    return _ClassificationResult(
      type: FinancialEventType.outflow,
      category: category,
      emoji: _emojiForCategory(category),
      normalizedMerchant: normMerchant.isNotEmpty ? normMerchant : 'General Outflow',
      isInferred: isUnknown,
      isSelfTransfer: false,
      needsReview: isUnknown,
    );
  }

  static String _emojiForCategory(String category) {
    switch (category) {
      case 'Food':
        return '🍔';
      case 'Transport':
        return '🚕';
      case 'Subscriptions':
        return '🔁';
      case 'Shopping':
        return '🛒';
      case 'Bills':
        return '🧾';
      case 'Health':
        return '💊';
      case 'Entertainment':
        return '🎬';
      case 'Investments':
        return '📈';
      case 'Transfers':
        return '🔄';
      case 'Salary':
      case 'Income':
        return '💰';
      default:
        return '💸';
    }
  }

  static String normalizeMerchant(String raw) {
    var m = raw.trim();
    m = m.replaceAll(RegExp(r'^(?:UPI/|PAYTM-|GPAY-|BIL\*|VPS\*|POS\*|E-COM\*|POS/|NEFT-|IMPS-|\*|\s)+', caseSensitive: false), '');
    m = m.replaceAll(RegExp(r'/[A-Za-z0-9]+$', caseSensitive: false), '');
    m = m.replaceAll(RegExp(r'(?:\.com|\.in|@okaxis|@oksbi|@okhdfcbank|@ibl|@ybl|@icici|@paytm|@upi|@axl|@barodampay)$', caseSensitive: false), '');
    m = m.replaceAll(RegExp(r'\s+(?:Private\s+Limited|Pvt\s+Ltd|Ltd|India|Bangalore|Mumbai|Delhi|Stores?|Online)\b', caseSensitive: false), '');
    m = m.replaceAll(RegExp(r'[-_*/]+'), ' ');
    m = m.trim();

    final lower = m.toLowerCase();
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

    if (m.length > 1) {
      final words = m.split(' ').where((w) => w.isNotEmpty);
      m = words.map((w) {
        if (w.length <= 1) return w.toUpperCase();
        return w[0].toUpperCase() + w.substring(1).toLowerCase();
      }).join(' ');
    }
    return m;
  }

  String _categorizeMerchant(String merchant, String fullText) {
    final combined = '$merchant $fullText'.toLowerCase();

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
        combined.contains('blinkit') ||
        combined.contains('zepto') ||
        combined.contains('instamart') ||
        combined.contains('bigbasket') ||
        combined.contains('grocery') ||
        combined.contains('restaurant') ||
        combined.contains('dining') ||
        combined.contains('cafe')) {
      return 'Food';
    }

    if (combined.contains('uber') ||
        combined.contains('ola') ||
        combined.contains('rapido') ||
        combined.contains('metro') ||
        combined.contains('petrol') ||
        combined.contains('fuel') ||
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
        combined.contains('wifi') ||
        combined.contains('broadband') ||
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

    return 'General';
  }

  Account? _matchAccountInList(
    List<Account> accounts, {
    String? accountLast4,
    String? hint,
  }) {
    if (accountLast4 != null && accountLast4.isNotEmpty) {
      for (final acc in accounts) {
        if ((acc.accountLast4 ?? '').trim() == accountLast4) {
          return acc;
        }
      }
    }
    if (hint != null && hint.isNotEmpty) {
      final cleanHint = hint.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toLowerCase();
      for (final acc in accounts) {
        final accName = acc.name.toLowerCase();
        final institution = acc.institution.toLowerCase();
        final last4 = (acc.accountLast4 ?? '').toLowerCase();
        if ((last4.isNotEmpty && cleanHint.contains(last4)) ||
            accName.contains(cleanHint) ||
            institution.contains(cleanHint)) {
          return acc;
        }
      }
    }
    return null;
  }

  Account? _matchCreditCardAccount(RawFinancialTransaction raw, List<Account> accounts) {
    final cards = accounts.where((a) => a.type == AccountType.creditCard).toList();
    if (cards.isEmpty) return null;
    final text = '${raw.rawTitle} ${raw.rawBody} ${raw.rawMerchant}'.toLowerCase();
    for (final c in cards) {
      final last4 = (c.accountLast4 ?? '').trim();
      if (last4.isNotEmpty && text.contains(last4)) return c;
    }
    return cards.first;
  }
}

enum ResolutionOutcome {
  persistedAndResolved,
  duplicateSkipped,
  ignored,
}

class _ClassificationResult {
  final FinancialEventType type;
  final String category;
  final String emoji;
  final String normalizedMerchant;
  final bool isInferred;
  final bool isSelfTransfer;
  final bool needsReview;

  const _ClassificationResult({
    required this.type,
    required this.category,
    required this.emoji,
    required this.normalizedMerchant,
    required this.isInferred,
    required this.isSelfTransfer,
    required this.needsReview,
  });
}
