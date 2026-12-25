import 'package:isar_community/isar.dart';
import 'paise.dart';
import '../../models/financial_event.dart';
import '../../models/raw_financial_transaction.dart';
import '../../models/account.dart';
import 'auto_tagger_service.dart';
import 'account_balance_service.dart';
import 'category_service.dart';
import 'merchant_rules.dart';
import 'payment_ingestion_adapter.dart';
import 'payment_notification_parser.dart';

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

  static bool _isIn(FinancialEvent e) => e.type == FinancialEventType.inflow;
  static bool _isOut(FinancialEvent e) =>
      e.type == FinancialEventType.outflow || e.type == FinancialEventType.investment;

  /// A refund can carry the reference of the payment it returns.
  static bool _opposite(FinancialEvent a, FinancialEvent b) => (_isIn(a) && _isOut(b)) || (_isOut(a) && _isIn(b));

  /// Something in the two messages says they are separate payments, however alike they look.
  static bool _clearlyDifferent(FinancialEvent a, FinancialEvent b) {
    bool differ(String? x, String? y) =>
        (x ?? '').isNotEmpty && (y ?? '').isNotEmpty && x!.trim().toLowerCase() != y!.trim().toLowerCase();
    if (differ(a.utrRrn, b.utrRrn)) return true;
    // Apps and banks number the same payment differently, so other references only count within one source.
    if (a.source == b.source && differ(a.referenceNumber, b.referenceNumber)) return true;
    if (a.vpaOrMerchant.contains('@') && b.vpaOrMerchant.contains('@') && differ(a.vpaOrMerchant, b.vpaOrMerchant)) return true;
    final x = a.accountLast4 ?? '', y = b.accountLast4 ?? '';
    if (x.isNotEmpty && y.isNotEmpty && !x.endsWith(y) && !y.endsWith(x)) return true;
    // Every row of a statement is its own payment. Importing it again is caught by the row's hash.
    return a.source == 'STATEMENT' && b.source == 'STATEMENT';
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
      if (_opposite(candidate, existing)) continue;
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
      if (_clearlyDifferent(candidate, existing)) continue;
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

  /// The card's own "payment received, thank you": your money arriving, not income. Refunds to a card aren't this.
  static bool isCardPaymentReceived(RawFinancialTransaction raw) {
    final text = raw.rawBody.toLowerCase();
    return raw.direction == 'CREDIT' &&
        text.contains('credit card') &&
        RegExp(r'\bpayment\b').hasMatch(text) &&
        !RegExp(r'\b(?:refund(?:ed)?|revers(?:ed|al)|cashback)\b').hasMatch(text);
  }

  /// Checks whether [raw] is a credit card bill repayment (`Bank -> CreditCard`) rather than consumption spend.
  static bool isCreditCardBillPayment(RawFinancialTransaction raw, List<Account> ownAccounts) {
    final text = '${raw.rawTitle} ${raw.rawBody} ${raw.rawMerchant} ${raw.vpa}'.toLowerCase();
    final isCardPurchase = text.contains('spent on credit card') ||
        text.contains('spent on card') ||
        text.contains('card purchase') ||
        text.contains('atm wdl');
    if (isCardPurchase) return false;
    if (isCardPaymentReceived(raw)) return true;

    final hasBillVerb = text.contains('payment') ||
        text.contains('paid') ||
        text.contains('bill') ||
        text.contains('repay') ||
        text.contains('settled') ||
        text.contains('towards') ||
        text.contains('debited') ||
        text.contains('sent');

    if (text.contains('cc payment') ||
        RegExp(r'\bcredit\s*card\s+(?:no\.?\s*)?[x*]*\d{3,}\s+(?:bill|payment|dues?)\b|\btowards\s+(?:your\s+)?credit\s*card\b').hasMatch(text) ||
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
        (raw.direction != 'DEBIT' && raw.direction != 'CREDIT' && text.contains('transfer') && text.contains('to') && text.contains('account'))) {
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
        } else if (outcome == ResolutionOutcome.balanceUpdated) {
          persisted++;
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
    if (raw.amount <= 0 && raw.statedBalance == null) {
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

    // The same SMS seen live and later in the inbox can carry slightly different times.
    if (raw.source == 'SMS' && raw.rawBody.isNotEmpty && (raw.referenceNumber != null || raw.statedBalance != null)) {
      final again = await isar.rawFinancialTransactions
          .where()
          .timestampBetween(raw.timestamp.subtract(const Duration(days: 1)), raw.timestamp.add(const Duration(days: 1)))
          .filter()
          .sourceEqualTo('SMS')
          .rawBodyEqualTo(raw.rawBody)
          .findFirst();
      if (again != null) return ResolutionOutcome.duplicateSkipped;
    }

    await _ensureBankAccount(raw);
    final accounts = await isar.accounts.where().findAll();

    if (raw.amount <= 0) {
      final account = _matchAccountInList(accounts, accountLast4: raw.accountLast4, hint: raw.sourceAccountHint);
      await isar.writeTxn(() async {
        raw.isResolved = account != null;
        await isar.rawFinancialTransactions.put(raw);
        if (account != null) {
          await AccountBalanceService.setStatedBalance(isar, account, raw.statedBalance!, raw.timestamp);
          await AccountBalanceService.refresh(isar);
        }
      });
      return ResolutionOutcome.balanceUpdated;
    }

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
          ) ??
            _onlyAccountAt(accounts, raw);
    final destAccount = raw.isAtmWithdrawal
        ? accounts.where((a) => a.type == AccountType.cash).firstOrNull
        : (raw.isUpiLiteTopup
            ? upiLiteAccount
            : (isCardRepay ? _matchCreditCardAccount(raw, accounts) : null));

    // "Received from your own account": this account is where the money landed.
    final arriving = classification.isSelfTransfer && raw.direction == 'CREDIT' && !raw.isUpiLiteTopup;

    final candidate = FinancialEvent()
      ..amount = raw.amount
      ..currency = raw.currency
      ..type = classification.type
      ..category = await CategoryService(isar).resolve(classification.category)
      ..emoji = classification.emoji
      ..merchantOrEntity = classification.normalizedMerchant
      ..vpaOrMerchant = raw.vpa.isNotEmpty ? raw.vpa : classification.normalizedMerchant
      ..accountLast4 = raw.accountLast4 ?? raw.sourceAccountHint?.replaceAll(RegExp(r'\D'), '')
      ..isSelfTransfer = classification.isSelfTransfer
      ..sourceAccountId = arriving ? null : matchedAccount?.id
      ..destinationAccountId = arriving ? matchedAccount?.id : destAccount?.id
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
        if (matchedAccount != null && raw.statedBalance != null) {
          // The quoted balance already includes this payment, even if the app's alert came a moment later.
          if (existingMatch.timestamp.isAfter(raw.timestamp)) {
            existingMatch.timestamp = raw.timestamp;
            await isar.financialEvents.put(existingMatch);
          }
          await _applyStatedBalance(matchedAccount.id, raw);
        }
        await AccountBalanceService.refresh(isar);
      });

      return ResolutionOutcome.duplicateSkipped;
    }

    final otherHalf = await _findOtherHalf(candidate);
    if (otherHalf != null) {
      await _joinHalves(otherHalf, candidate, raw);
      return ResolutionOutcome.duplicateSkipped;
    }

    final billHalf = isCardRepay ? await _findBillHalf(candidate, accounts) : null;
    if (billHalf != null) {
      await _joinBill(billHalf, candidate, raw);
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
        _applyAccountDelta(matchedAccount, candidate.type, candidate.amount, isSource: !arriving);
        await isar.accounts.put(matchedAccount);
      }
      if (!arriving && destAccount != null && destAccount.id != matchedAccount?.id) {
        _applyAccountDelta(destAccount, candidate.type, candidate.amount, isSource: false);
        await isar.accounts.put(destAccount);
      }
      if (matchedAccount != null && raw.statedBalance != null) {
        await _applyStatedBalance(matchedAccount.id, raw);
      }
      await AccountBalanceService.refresh(isar);
    });

    if (candidate.needsReview) {
      onNeedsReview?.call(candidate);
    }

    return ResolutionOutcome.persistedAndResolved;
  }

  /// Sent from one of your accounts and received in another, under one reference.
  Future<FinancialEvent?> _findOtherHalf(FinancialEvent e) async {
    if ((e.utrRrn ?? '').isEmpty || e.sourceAccountId == null) return null;
    final same = await isar.financialEvents.filter().utrRrnEqualTo(e.utrRrn).findAll();
    for (final other in same) {
      if (_opposite(e, other) &&
          other.sourceAccountId != null &&
          other.sourceAccountId != e.sourceAccountId &&
          (other.amount - e.amount).abs() < 0.005) {
        return other;
      }
    }
    return null;
  }

  /// A card bill shows up twice: leaving the bank, then arriving at the card up to a few days apart,
  /// usually under different references.
  Future<FinancialEvent?> _findBillHalf(FinancialEvent e, List<Account> accounts) async {
    const days = Duration(days: 4);
    final near = await isar.financialEvents
        .filter()
        .timestampBetween(e.timestamp.subtract(days), e.timestamp.add(days))
        .typeEqualTo(FinancialEventType.transfer)
        .isSelfTransferEqualTo(true)
        .sortByTimestamp()
        .findAll();
    final arrival = e.sourceAccountId == null;
    for (final other in near) {
      if ((other.amount - e.amount).abs() >= 0.005 || arrival == (other.sourceAccountId == null)) continue;
      final bank = arrival ? other : e, card = arrival ? e : other;
      if (card.destinationAccountId == null) continue;
      if (bank.destinationAccountId != card.destinationAccountId && _namesItsCard(bank, accounts)) continue;
      if (arrival) {
        // Already matched to an earlier confirmation, so this one is for another payment.
        final confirmed = await isar.rawFinancialTransactions
            .filter()
            .resolvedFinancialEventIdEqualTo(other.id)
            .directionEqualTo('CREDIT')
            .findFirst();
        if (confirmed != null) continue;
        if (other.merchantOrEntity != 'Credit Card Bill Payment') continue;
      }
      return other;
    }
    return null;
  }

  /// Whether the bank's message says which card it paid, or we only guessed.
  static bool _namesItsCard(FinancialEvent bank, List<Account> accounts) {
    final card = accounts.where((a) => a.id == bank.destinationAccountId).firstOrNull;
    final digits = card?.accountLast4 ?? '';
    return digits.isNotEmpty && bank.notes.contains(digits);
  }

  Future<void> _joinBill(FinancialEvent kept, FinancialEvent incoming, RawFinancialTransaction raw) async {
    final arrival = incoming.sourceAccountId == null;
    final from = arrival ? kept.sourceAccountId : incoming.sourceAccountId;
    final to = arrival ? incoming.destinationAccountId : kept.destinationAccountId;
    await isar.writeTxn(() async {
      Future<void> move(int? id, double amount) async {
        final account = id == null ? null : await isar.accounts.get(id);
        if (account != null) await isar.accounts.put(account..currentBalance = addMoney(account.currentBalance, amount));
      }

      if (kept.sourceAccountId == null) await move(from, -kept.amount);
      if (kept.destinationAccountId != to) {
        await move(kept.destinationAccountId, -kept.amount);
        await move(to, kept.amount);
      }
      await isar.financialEvents.put(kept
        ..sourceAccountId = from
        ..destinationAccountId = to
        ..timestamp = arrival ? kept.timestamp : incoming.timestamp);
      raw
        ..isResolved = true
        ..resolvedFinancialEventId = kept.id;
      await isar.rawFinancialTransactions.put(raw);
      if (raw.statedBalance != null && !arrival) await _applyStatedBalance(from!, raw);
      await AccountBalanceService.refresh(isar);
    });
  }

  Future<void> _joinHalves(FinancialEvent kept, FinancialEvent incoming, RawFinancialTransaction raw) async {
    final sent = _isIn(kept) ? incoming : kept;
    final received = _isIn(kept) ? kept : incoming;
    final from = sent.sourceAccountId, to = received.sourceAccountId;
    final started = sent.timestamp.isBefore(received.timestamp) ? sent.timestamp : received.timestamp;
    await isar.writeTxn(() async {
      final account = await isar.accounts.get(incoming.sourceAccountId!);
      if (account != null) {
        _applyAccountDelta(account, incoming.type, incoming.amount, isSource: true);
        await isar.accounts.put(account);
      }
      await isar.financialEvents.put(kept
        ..type = FinancialEventType.transfer
        ..isSelfTransfer = true
        ..category = 'Transfers'
        ..emoji = '🔄'
        ..merchantOrEntity = 'Self-Transfer'
        ..needsReview = false
        ..sourceAccountId = from
        ..destinationAccountId = to
        ..timestamp = started);
      raw
        ..isResolved = true
        ..resolvedFinancialEventId = kept.id;
      await isar.rawFinancialTransactions.put(raw);
      if (raw.statedBalance != null) await _applyStatedBalance(incoming.sourceAccountId!, raw);
      await AccountBalanceService.refresh(isar);
    });
  }

  Future<void> _applyStatedBalance(int accountId, RawFinancialTransaction raw) async {
    final account = await isar.accounts.get(accountId);
    if (account == null) return;
    await AccountBalanceService.setStatedBalance(isar, account, raw.statedBalance!, raw.timestamp);
  }

  /// A bank SMS naming an account we don't know yet is enough to add it, with or without a balance.
  Future<void> _ensureBankAccount(RawFinancialTransaction raw) async {
    if (raw.source != 'SMS') return;
    final own = PaymentNotificationParser.ownAccount('${raw.rawTitle} ${raw.rawBody}');
    final hinted = raw.sourceAccountHint?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (own == null && hinted.length < 3) return;
    final isCard = own?.isCard ?? false;
    final isCreditCard = isCard && raw.rawBody.toLowerCase().contains('credit card');
    if (isCard && !isCreditCard) return; // A debit card number isn't the account number
    final digits = own?.digits ?? hinted;
    final accounts = await isar.accounts.where().findAll();
    if (_matchAccountInList(accounts, accountLast4: raw.accountLast4, hint: raw.sourceAccountHint) != null) return;

    // Reuse the empty starter account instead of leaving it at ₹0 beside the real one.
    Account? starter;
    for (final a in accounts) {
      if (!isCreditCard &&
          a.name == 'Primary Bank (Savings)' &&
          a.accountLast4 == null &&
          a.currentBalance == 0 &&
          await isar.financialEvents.filter().sourceAccountIdEqualTo(a.id).count() == 0) {
        starter = a;
      }
    }
    final bank = AccountBalanceService.bankNameFromSender(raw.rawTitle);
    final account = (starter ?? Account())
      ..name = isCreditCard ? '$bank card' : bank
      ..type = isCreditCard ? AccountType.creditCard : AccountType.bankSavings
      ..institution = bank
      ..accountLast4 = digits;
    await isar.writeTxn(() async {
      await isar.accounts.put(account);
      await AccountBalanceService.linkEarlierPayments(isar, account);
    });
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
        account.currentBalance = subtractMoney(account.currentBalance, amount);
      } else if (type == FinancialEventType.inflow) {
        account.currentBalance = addMoney(account.currentBalance, amount);
      }
    } else {
      if (type == FinancialEventType.transfer || type == FinancialEventType.investment) {
        account.currentBalance = addMoney(account.currentBalance, amount);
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

    // The parser already worked out which way money moved; words like "credited" can refer to the payee.
    final isDebit = raw.direction.toUpperCase() == 'DEBIT';

    // A payout from a broker is money in, not another investment.
    final isCredit = raw.direction.toUpperCase() == 'CREDIT';
    final payee = raw.rawMerchant == 'Unknown' ? '' : raw.rawMerchant;

    // 3. Investments (Capital Allocation)
    if (!isCredit && RegExp(r'\b(?:invested|investment|mutual fund|sip|zerodha|groww|folio|etf|stocks|broker)\b').hasMatch(text)) {
      return _ClassificationResult(
        type: FinancialEventType.investment,
        category: 'Investments',
        emoji: '📈',
        normalizedMerchant: normalizeMerchant(payee.isNotEmpty ? payee : 'Investment'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    // 4. Inflow & Refunds
    if (!isDebit && (text.contains('refund') || text.contains('cashback') || text.contains('reversal') || text.contains('reversed'))) {
      return _ClassificationResult(
        type: FinancialEventType.inflow,
        category: 'Refunds',
        emoji: '↩️',
        normalizedMerchant: normalizeMerchant(payee.isNotEmpty ? payee : 'Refund'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    if (!isDebit && (text.contains('salary') || text.contains('payroll') || text.contains('stipend'))) {
      return _ClassificationResult(
        type: FinancialEventType.inflow,
        category: 'Salary',
        emoji: '💰',
        normalizedMerchant: normalizeMerchant(payee.isNotEmpty ? payee : 'Salary'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    if (raw.direction.toUpperCase() == 'CREDIT' ||
        (!isDebit && (text.contains('credited') || text.contains('received') || text.contains('deposit')))) {
      return _ClassificationResult(
        type: FinancialEventType.inflow,
        category: 'Income',
        emoji: '💰',
        normalizedMerchant: normalizeMerchant(payee.isNotEmpty ? payee : 'Income'),
        isInferred: false,
        isSelfTransfer: false,
        needsReview: false,
      );
    }

    // 5. Outflow / Consumption Spending
    final normMerchant = normalizeMerchant(raw.rawMerchant.isNotEmpty ? raw.rawMerchant : raw.rawTitle);
    final category = MerchantRules.tag('$normMerchant ${raw.vpa}', text) ?? 'General';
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

    final brand = MerchantRules.brand(m);
    if (brand != null) return brand;

    if (m.length > 1) {
      final words = m.split(' ').where((w) => w.isNotEmpty);
      m = words.map((w) {
        if (w.length <= 1 || RegExp(r'^(?:[A-Za-z]\.)+$').hasMatch(w)) return w.toUpperCase();
        return w[0].toUpperCase() + w.substring(1).toLowerCase();
      }).join(' ');
    }
    return m;
  }

  /// Some alerts leave the account number out. With one account at that bank, there's no doubt which it is.
  Account? _onlyAccountAt(List<Account> accounts, RawFinancialTransaction raw) {
    if (raw.source != 'SMS' || raw.sourceAccountHint != null) return null;
    final bank = AccountBalanceService.bankNameFromSender(raw.rawTitle);
    final there = accounts.where((a) => a.type == AccountType.bankSavings && a.institution == bank).toList();
    return there.length == 1 ? there.first : null;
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
        if ((last4.isNotEmpty && cleanHint.endsWith(last4)) ||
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
  balanceUpdated,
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
