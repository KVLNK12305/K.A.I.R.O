import 'package:isar_community/isar.dart';
import '../../models/vpa_rule.dart';

class AutoTagMatch {
  final String tagId;
  final String emoji;
  final VpaRule? matchedRule;
  final String stage; // 'dictionary' | 'heuristic'

  const AutoTagMatch({
    required this.tagId,
    required this.emoji,
    this.matchedRule,
    required this.stage,
  });
}

/// 3-Stage Local Auto-Tagger:
/// 1) Dictionary Match (`VpaRule` exact VPA or keyword).
/// 2) Heuristics (time-window + amount bounds on VpaRules, plus small-ticket chai/tea heuristics).
/// 3) Unknown Fallback (`null` -> caller sets `needsReview = true` and prompts actionable notification).
class AutoTaggerService {
  /// "raj" is in "raj stores" but not in "rajesh".
  static bool _hasWords(String text, String words) =>
      RegExp('(?<![\\p{L}\\p{N}])${RegExp.escape(words)}(?![\\p{L}\\p{N}])', unicode: true).hasMatch(text);

  static String timeWindowFor(DateTime timestamp) {
    final h = timestamp.hour;
    if (h >= 5 && h < 12) return 'morning';
    if (h >= 12 && h < 17) return 'afternoon';
    if (h >= 17 && h < 21) return 'evening';
    return 'night';
  }

  /// Pure rule matcher for unit testing and resolution engine use.
  static AutoTagMatch? matchRules({
    required List<VpaRule> rules,
    required String vpa,
    required String merchant,
    required String body,
    required double amount,
    required DateTime timestamp,
  }) {
    final cleanVpa = vpa.trim().toLowerCase();
    final combined = '$cleanVpa $merchant $body'.toLowerCase();
    final window = timeWindowFor(timestamp);

    VpaRule? bestRule;
    int bestScore = -1;

    for (final rule in rules) {
      final pattern = rule.pattern.trim().toLowerCase();
      if (pattern.isEmpty) continue;

      final bool textMatches = switch (rule.matchType) {
        VpaRuleMatchType.exactVpa => cleanVpa.isNotEmpty && cleanVpa == pattern,
        VpaRuleMatchType.keyword => _hasWords(combined, pattern),
      };
      if (!textMatches) continue;

      if (rule.timeWindow != null &&
          rule.timeWindow!.isNotEmpty &&
          rule.timeWindow!.toLowerCase() != window) {
        continue;
      }
      if (rule.minAmount != null && amount < rule.minAmount!) {
        continue;
      }
      if (rule.maxAmount != null && amount > rule.maxAmount!) {
        continue;
      }

      int score = rule.matchType == VpaRuleMatchType.exactVpa ? 100 : 50;
      if (rule.timeWindow != null && rule.timeWindow!.isNotEmpty) score += 20;
      if (rule.minAmount != null || rule.maxAmount != null) score += 15;
      score += rule.hitCount.clamp(0, 10);

      if (score > bestScore) {
        bestScore = score;
        bestRule = rule;
      }
    }

    if (bestRule != null) {
      final hasConstraint = (bestRule.timeWindow != null && bestRule.timeWindow!.isNotEmpty) ||
          bestRule.minAmount != null ||
          bestRule.maxAmount != null;
      return AutoTagMatch(
        tagId: bestRule.tagId,
        emoji: bestRule.emoji.isNotEmpty ? bestRule.emoji : '🏷️',
        matchedRule: bestRule,
        stage: hasConstraint ? 'heuristic' : 'dictionary',
      );
    }

    // Built-in Stage 2 heuristic: small morning/evening debit at local chai/tea/tapri vendors
    if (amount <= 80.0 &&
        (window == 'evening' || window == 'morning') &&
        RegExp(r'\b(chai|tea|tapri|kadak|irani|coffee)\b', caseSensitive: false).hasMatch(combined)) {
      return const AutoTagMatch(
        tagId: 'Chai',
        emoji: '☕',
        stage: 'heuristic',
      );
    }

    return null;
  }

  /// Queries Isar `VpaRule`s, applies Stage 1 + Stage 2 matching, and bumps `hitCount` on hit.
  static Future<AutoTagMatch?> matchAndRecordHit({
    required Isar isar,
    required String vpa,
    required String merchant,
    required String body,
    required double amount,
    required DateTime timestamp,
  }) async {
    final rules = await isar.vpaRules.where().findAll();
    final match = matchRules(
      rules: rules,
      vpa: vpa,
      merchant: merchant,
      body: body,
      amount: amount,
      timestamp: timestamp,
    );

    if (match?.matchedRule != null) {
      final rule = match!.matchedRule!;
      await isar.writeTxn(() async {
        rule.hitCount += 1;
        rule.lastHitAt = DateTime.now();
        await isar.vpaRules.put(rule);
      });
    }

    return match;
  }

  /// Shared payment-gateway/aggregator VPA handles & domains that must never become exactVpa rules.
  static final List<String> gatewayHandlePrefixes = [
    'razorpay',
    'payu',
    'cashfree',
    'billdesk',
    'ccavenue',
    'paytmqr',
    'bharatpe',
    'phonepemerchant',
    'pinelabs',
    'easebuzz',
    'juspay',
    'instamojo',
    'stripe',
  ];

  /// Returns true when [vpaOrPattern] belongs to a shared payment gateway / generic aggregator QR
  /// (e.g. `razorpay@okaxis`, `payu@icici`, `cashfree@ybl`, `paytmqr281005@paytm`).
  static bool isSharedGatewayVpa(
    String vpaOrPattern, {
    List<String>? extraPrefixes,
  }) {
    final clean = vpaOrPattern.trim().toLowerCase();
    if (!clean.contains('@')) return false;
    final atIdx = clean.indexOf('@');
    final handle = clean.substring(0, atIdx);
    final domain = clean.substring(atIdx + 1);
    final allPrefixes = extraPrefixes == null
        ? gatewayHandlePrefixes
        : [...gatewayHandlePrefixes, ...extraPrefixes.map((e) => e.trim().toLowerCase())];

    for (final p in allPrefixes) {
      if (p.isEmpty) continue;
      if (handle.startsWith(p) || domain == p || domain.startsWith('$p.')) {
        return true;
      }
    }
    return false;
  }

  static bool isGenericOrGatewayName(String text) {
    final clean = text.trim().toLowerCase();
    if (clean.length < 2) return true;
    if (RegExp(r'^\d+$').hasMatch(clean)) return true;
    if (clean == 'unknown' ||
        clean == 'unknown upi' ||
        clean == 'general outflow' ||
        clean == 'debit / outflow' ||
        clean == 'credit / inflow') {
      return true;
    }
    for (final p in gatewayHandlePrefixes) {
      if (clean == p || clean == '$p payments') return true;
    }
    return false;
  }

  /// Resolves the normalized pattern and rule match type, excluding shared gateway VPAs
  /// from creating `exactVpa` rules and falling back to [fallbackMerchant] keywords.
  static ({String pattern, VpaRuleMatchType matchType})? resolveRuleTarget({
    required String pattern,
    String? fallbackMerchant,
    VpaRuleMatchType? matchType,
  }) {
    var clean = pattern.trim().toLowerCase();
    VpaRuleMatchType resolvedType;

    if (isSharedGatewayVpa(clean)) {
      final merchantCandidate = (fallbackMerchant ?? '').trim().toLowerCase();
      if (isGenericOrGatewayName(merchantCandidate) || merchantCandidate.contains('@')) {
        return null;
      }
      clean = merchantCandidate;
      resolvedType = VpaRuleMatchType.keyword;
    } else if (isGenericOrGatewayName(clean)) {
      final merchantCandidate = (fallbackMerchant ?? '').trim().toLowerCase();
      if (isGenericOrGatewayName(merchantCandidate)) return null;
      clean = merchantCandidate;
      resolvedType = VpaRuleMatchType.keyword;
    } else {
      resolvedType = matchType ??
          (clean.contains('@') ? VpaRuleMatchType.exactVpa : VpaRuleMatchType.keyword);
    }

    return (pattern: clean, matchType: resolvedType);
  }

  /// Saves or updates a VpaRule when the user tags a transaction in-app or via notification.
  /// Shared gateway VPAs never create an `exactVpa` rule; instead falls back to [fallbackMerchant]
  /// keyword matching or skips rule persistence (tagging the single event only).
  static Future<VpaRule?> upsertRule({
    required Isar isar,
    required String pattern,
    required String tagId,
    required String emoji,
    String? fallbackMerchant,
    VpaRuleMatchType? matchType,
    String? timeWindow,
    double? minAmount,
    double? maxAmount,
  }) async {
    final targetSpec = resolveRuleTarget(
      pattern: pattern,
      fallbackMerchant: fallbackMerchant,
      matchType: matchType,
    );
    if (targetSpec == null) return null;

    final clean = targetSpec.pattern;
    final resolvedType = targetSpec.matchType;

    final existing = await isar.vpaRules
        .filter()
        .patternEqualTo(clean)
        .findAll();

    VpaRule? target;
    for (final r in existing) {
      if (r.matchType == resolvedType &&
          (r.timeWindow ?? '') == (timeWindow ?? '') &&
          r.minAmount == minAmount &&
          r.maxAmount == maxAmount) {
        target = r;
        break;
      }
    }

    final rule = target ??
        (VpaRule()
          ..pattern = clean
          ..matchType = resolvedType
          ..timeWindow = timeWindow
          ..minAmount = minAmount
          ..maxAmount = maxAmount
          ..createdAt = DateTime.now());

    rule.tagId = tagId;
    rule.emoji = emoji;
    rule.hitCount += 1;
    rule.lastHitAt = DateTime.now();

    await isar.writeTxn(() async {
      await isar.vpaRules.put(rule);
    });

    return rule;
  }
}
