import 'package:isar_community/isar.dart';

part 'money_category.g.dart';

/// A tag for money, with the look and order the user gave it.
@collection
class MoneyCategory {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String name;

  late int colorValue;
  late String icon;
  int position = 0;

  /// Set once this name was renamed or removed: payments that would get it go here instead.
  String? mergedInto;

  MoneyCategory();
}
