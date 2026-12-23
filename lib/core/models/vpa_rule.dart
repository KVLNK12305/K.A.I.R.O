import 'package:isar_community/isar.dart';

part 'vpa_rule.g.dart';

enum VpaRuleMatchType {
  exactVpa,
  keyword,
}

@collection
class VpaRule {
  Id id = Isar.autoIncrement;

  /// Exact VPA (e.g. `chaiwala@okicici`) or lowercase keyword/substring.
  @Index()
  late String pattern;

  @enumerated
  VpaRuleMatchType matchType = VpaRuleMatchType.exactVpa;

  /// Target tag / category label (e.g. `Food`, `Chai`, `Travel`).
  late String tagId;

  /// Display emoji (e.g. `☕`, `🍔`, `🚕`).
  String emoji = '';

  /// Optional time window: `'morning'`, `'afternoon'`, `'evening'`, `'night'`.
  String? timeWindow;

  double? minAmount;
  double? maxAmount;

  int hitCount = 0;
  DateTime createdAt = DateTime.now();
  DateTime? lastHitAt;

  VpaRule();
}
