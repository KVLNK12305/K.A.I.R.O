import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/models/account.dart';
import '../../../core/services/finance/category_service.dart';
import '../../../main.dart' show isar;

/// Colours offered for accounts and categories.
const moneyPalette = [
  Color(0xFF14CC9E), Color(0xFF6B4DFF), Color(0xFFF29F30), Color(0xFFFF4060), Color(0xFF4CC3FF), Color(0xFF2B4C9B),
  Color(0xFFFF6BD6), Color(0xFFA8F0DC), Color(0xFFD7F04C), Color(0xFFB07A4F), Color(0xFF45E6E6), Color(0xFF939199),
];

const moneyIcons = <String, IconData>{
  'tag': Icons.sell_outlined,
  'food': Icons.restaurant_rounded,
  'cup': Icons.local_cafe_outlined,
  'basket': Icons.shopping_basket_outlined,
  'car': Icons.directions_car_outlined,
  'fuel': Icons.local_gas_station_outlined,
  'travel': Icons.flight_outlined,
  'bill': Icons.receipt_long_outlined,
  'home': Icons.home_outlined,
  'phone': Icons.smartphone_rounded,
  'bag': Icons.shopping_bag_outlined,
  'clothes': Icons.checkroom_outlined,
  'health': Icons.favorite_border_rounded,
  'gym': Icons.fitness_center_rounded,
  'repeat': Icons.autorenew_rounded,
  'game': Icons.sports_esports_outlined,
  'movie': Icons.movie_outlined,
  'music': Icons.headphones_outlined,
  'book': Icons.menu_book_outlined,
  'people': Icons.group_outlined,
  'gift': Icons.card_giftcard_rounded,
  'pet': Icons.pets_outlined,
  'work': Icons.work_outline_rounded,
  'chart': Icons.trending_up_rounded,
  'swap': Icons.swap_horiz_rounded,
  'cash': Icons.payments_outlined,
};

class CategoryStyle {
  final Color color;
  final String icon;
  const CategoryStyle(this.color, this.icon);
  IconData get iconData => moneyIcons[icon] ?? Icons.sell_outlined;
}

const _system = <String, CategoryStyle>{
  'Other': CategoryStyle(Color(0xFF6E6D74), 'tag'),
  'General': CategoryStyle(Color(0xFF939199), 'tag'),
  'Salary': CategoryStyle(Color(0xFF14CC9E), 'work'),
  'Income': CategoryStyle(Color(0xFF14CC9E), 'cash'),
  'Refunds': CategoryStyle(Color(0xFF14CC9E), 'repeat'),
  'Investments': CategoryStyle(Color(0xFF4CC3FF), 'chart'),
  'Loan': CategoryStyle(Color(0xFFB07A4F), 'people'),
  'Interest': CategoryStyle(Color(0xFFF29F30), 'chart'),
  'Transfers': CategoryStyle(Color(0xFF939199), 'swap'),
  'Cash Withdrawal': CategoryStyle(Color(0xFF939199), 'cash'),
};

/// Every tag's look, in the user's order. Names the app uses itself have a fixed look.
class CategoryStyles {
  final Map<String, CategoryStyle> _styles;
  const CategoryStyles([this._styles = const {}]);

  CategoryStyle of(String name) =>
      _styles[name] ??
      _system[name] ??
      CategoryStyle(moneyPalette[name.codeUnits.fold(0, (a, b) => a + b) % moneyPalette.length], 'tag');

  List<String> get names => _styles.keys.toList();
}

final categoryServiceProvider = Provider<CategoryService>((_) => CategoryService(isar));

final categoryStylesProvider = FutureProvider<CategoryStyles>((ref) async {
  final rows = await ref.watch(categoryServiceProvider).all();
  return CategoryStyles({for (final c in rows) c.name: CategoryStyle(Color(c.colorValue), c.icon)});
});

const _accountColors = [Color(0xFF2B4C9B), Color(0xFF14CC9E), Color(0xFF6B4DFF), Color(0xFF4CC3FF), Color(0xFFF29F30)];

Color accountColor(Account a) => a.colorValue != null
    ? Color(a.colorValue!)
    : switch (a.type) {
        AccountType.cash => const Color(0xFF14CC9E),
        AccountType.creditCard => const Color(0xFFFF4060),
        AccountType.upiLite => const Color(0xFFF29F30),
        _ => _accountColors[(a.id - 1).abs() % _accountColors.length],
      };

IconData accountIcon(Account a) => switch (a.type) {
      AccountType.cash => Icons.payments_outlined,
      AccountType.creditCard => Icons.credit_card_rounded,
      AccountType.upiLite => Icons.bolt_rounded,
      AccountType.investmentBroker || AccountType.mutualFundFolio => Icons.trending_up_rounded,
      AccountType.bankSavings => Icons.account_balance_outlined,
    };

/// Black or white, whichever reads better on [c].
Color inkOn(Color c) {
  final l = c.computeLuminance();
  return (l + 0.05) / 0.05 > 1.05 / (l + 0.05) ? const Color(0xFF111114) : Colors.white;
}
