import 'package:isar_community/isar.dart';
import '../../models/financial_event.dart';
import '../../models/money_category.dart';
import '../../models/money_plan.dart';
import '../../models/vpa_rule.dart';
import 'auto_tagger_service.dart';

class CategoryException implements Exception {
  final String message;
  const CategoryException(this.message);

  @override
  String toString() => message;
}

/// The user's tags. The starting set can be renamed, removed and reordered like any other.
class CategoryService {
  final Isar isar;
  CategoryService(this.isar);

  static const starters = <(String, int, String)>[
    ('Food', 0xFF4E9F3D, 'food'),
    ('Groceries', 0xFFB9C93A, 'basket'),
    ('Transport', 0xFF6C93F7, 'car'),
    ('Bills', 0xFFFF5B45, 'bill'),
    ('Shopping', 0xFF9A63E8, 'bag'),
    ('Health', 0xFFF0689F, 'health'),
    ('Subscriptions', 0xFFFFB31A, 'repeat'),
    ('Entertainment', 0xFF16A39B, 'game'),
    ('Chai', 0xFFB87333, 'cup'),
    ('Split', 0xFFF3D9B1, 'people'),
    ('Rent', 0xFF3D56C5, 'key'),
    ('Fuel', 0xFFFF5B45, 'fuel'),
    ('Travel', 0xFF6C93F7, 'travel'),
    ('Education', 0xFFFFB31A, 'school'),
    ('Fitness', 0xFF4E9F3D, 'gym'),
    ('Self care', 0xFFF0689F, 'self care'),
    ('Home', 0xFFB87333, 'furniture'),
    ('Gifts', 0xFF9A63E8, 'gift'),
  ];

  /// Names the app uses itself.
  static const reserved = {'Other', 'General'};

  Future<List<MoneyCategory>> all() async {
    final rows = await isar.moneyCategorys.where().findAll();
    final known = {for (final r in rows) r.name.toLowerCase()};
    // New starters go after the user's own order
    final next = rows.fold<int>(0, (n, r) => r.position >= n ? r.position + 1 : n);
    // Removed starters stay behind as redirects, so this never brings them back.
    final missing = [
      for (final (i, (name, color, icon)) in starters.indexed)
        if (!known.contains(name.toLowerCase()))
          MoneyCategory()
            ..name = name
            ..colorValue = color
            ..icon = icon
            ..position = next + i,
    ];
    if (missing.isNotEmpty) {
      await isar.writeTxn(() => isar.moneyCategorys.putAllByName(missing));
      rows.addAll(missing);
    }
    return rows.where((c) => c.mergedInto == null).toList()
      ..sort((a, b) => a.position != b.position ? a.position.compareTo(b.position) : a.id.compareTo(b.id));
  }

  /// Follows renames and removals, so "Food" from the parser lands in "Meals" if that's its name now.
  Future<String> resolve(String name) async {
    var current = name;
    for (var i = 0; i < 20; i++) {
      final next = (await isar.moneyCategorys.getByName(current))?.mergedInto;
      if (next == null) break;
      current = next;
    }
    return current;
  }

  /// Adds a category, or changes [original] when given. Its payments and remembered payees follow.
  Future<void> save({String? original, required String name, required int colorValue, required String icon}) async {
    final clean = name.trim();
    if (clean.isEmpty) throw const CategoryException('Enter a name');
    if (reserved.any((r) => r.toLowerCase() == clean.toLowerCase())) throw CategoryException('$clean is already used by the app');
    final live = await all();
    final clash = live.any((c) => c.name != original && c.name.toLowerCase() == clean.toLowerCase());
    if (clash) throw CategoryException('You already have $clean');

    final before = live.where((c) => c.name == original).firstOrNull;
    await isar.writeTxn(() async {
      if (before != null && before.name != clean) await _redirect(before, clean);
      await isar.moneyCategorys.putByName(MoneyCategory()
        ..name = clean
        ..colorValue = colorValue
        ..icon = icon
        ..position = before?.position ?? (live.isEmpty ? 0 : live.last.position + 1));
    });
  }

  /// Removes [name], moving its payments to [moveTo].
  Future<void> remove(String name, {required String moveTo}) async {
    final row = (await all()).where((c) => c.name == name).firstOrNull; // Also saves the starters
    if (row == null || name == moveTo) return;
    await isar.writeTxn(() => _redirect(row, moveTo));
  }

  Future<void> reorder(List<String> names) async {
    await all();
    await isar.writeTxn(() async {
      for (final (i, name) in names.indexed) {
        final row = await isar.moneyCategorys.getByName(name);
        if (row != null) await isar.moneyCategorys.put(row..position = i);
      }
    });
  }

  Future<int> countPayments(String name) => isar.financialEvents.filter().categoryEqualTo(name).count();

  Future<void> _redirect(MoneyCategory row, String target) async {
    final events = await isar.financialEvents.filter().categoryEqualTo(row.name).findAll();
    await isar.financialEvents.putAll([for (final e in events) e..category = target]);
    final rules = await isar.vpaRules.filter().tagIdEqualTo(row.name).findAll();
    await isar.vpaRules.putAll([for (final r in rules) r..tagId = target]);
    final plans = await isar.plannedPayments.filter().categoryEqualTo(row.name).findAll();
    await isar.plannedPayments.putAll([for (final p in plans) p..category = target]);
    final budgets = await isar.moneyBudgets.filter().tagsElementEqualTo(row.name).findAll();
    await isar.moneyBudgets.putAll([
      for (final b in budgets) b..tags = {for (final t in b.tags) t == row.name ? target : t}.toList(),
    ]);
    await isar.moneyCategorys.put(row..mergedInto = target);
  }

  /// Tags a payment, remembers the payee, and tags their other waiting payments too.
  /// Returns how many payments were tagged.
  Future<int> tag(int eventId, String category) async {
    final event = await isar.financialEvents.get(eventId);
    if (event == null) return 0;
    final waiting = await isar.financialEvents.filter().needsReviewEqualTo(true).findAll();
    final same = [event, ...waiting.where((e) => e.id != event.id && _samePayee(e, event))];
    await isar.writeTxn(() => isar.financialEvents.putAll([
          for (final e in same)
            e
              ..category = category
              ..emoji = ''
              ..needsReview = false
              ..confidence = 'observed',
        ]));
    await remember(event, category);
    return same.length;
  }

  Future<void> remember(FinancialEvent event, String category) => AutoTaggerService.upsertRule(
        isar: isar,
        pattern: event.vpaOrMerchant.isNotEmpty ? event.vpaOrMerchant : event.merchantOrEntity,
        fallbackMerchant: event.merchantOrEntity,
        tagId: category,
        emoji: '',
      );

  static bool _samePayee(FinancialEvent a, FinancialEvent b) {
    final target = AutoTaggerService.resolveRuleTarget(
      pattern: b.vpaOrMerchant.isNotEmpty ? b.vpaOrMerchant : b.merchantOrEntity,
      fallbackMerchant: b.merchantOrEntity,
    );
    if (target == null) return false;
    return a.vpaOrMerchant.trim().toLowerCase() == target.pattern ||
        a.merchantOrEntity.trim().toLowerCase() == target.pattern;
  }
}
