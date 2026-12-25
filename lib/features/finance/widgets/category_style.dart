import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/models/account.dart';
import '../../../core/services/finance/category_service.dart';
import '../../../main.dart' show isar;

/// Colours offered for accounts and categories.
const moneyPalette = [
  Color(0xFF4E9F3D), Color(0xFF9A63E8), Color(0xFFFFB31A), Color(0xFFFF5B45), Color(0xFF6C93F7), Color(0xFF3D56C5),
  Color(0xFFF0689F), Color(0xFFF3D9B1), Color(0xFFB9C93A), Color(0xFFB87333), Color(0xFF16A39B), Color(0xFFA89E90),
];

/// The colours these replaced, in the same order. Saved tags and accounts still hold them.
const _before = [
  0xFF14CC9E, 0xFF6B4DFF, 0xFFF29F30, 0xFFFF4060, 0xFF4CC3FF, 0xFF2B4C9B,
  0xFFFF6BD6, 0xFFA8F0DC, 0xFFD7F04C, 0xFFB07A4F, 0xFF45E6E6, 0xFF939199,
];

/// A saved colour as it looks now. What is saved stays as it was.
Color savedColor(int value) {
  final i = _before.indexOf(value);
  return i < 0 ? Color(value) : moneyPalette[i];
}

/// Icons to choose from, by what they're for. The names are saved, so they can't change.
const moneyIconGroups = <String, Map<String, IconData>>{
  'Food and drink': {
    'food': Icons.restaurant_rounded,
    'cup': Icons.local_cafe_outlined,
    'basket': Icons.shopping_basket_outlined,
    'fast food': Icons.fastfood_outlined,
    'pizza': Icons.local_pizza_outlined,
    'ice cream': Icons.icecream_outlined,
    'bakery': Icons.bakery_dining_outlined,
    'drink': Icons.local_bar_outlined,
  },
  'Getting around': {
    'car': Icons.directions_car_outlined,
    'fuel': Icons.local_gas_station_outlined,
    'bike': Icons.two_wheeler_rounded,
    'taxi': Icons.local_taxi_outlined,
    'bus': Icons.directions_bus_outlined,
    'train': Icons.train_outlined,
    'travel': Icons.flight_outlined,
    'hotel': Icons.hotel_outlined,
    'parking': Icons.local_parking_rounded,
  },
  'Home and bills': {
    'home': Icons.home_outlined,
    'key': Icons.key_outlined,
    'bill': Icons.receipt_long_outlined,
    'phone': Icons.smartphone_rounded,
    'power': Icons.bolt_outlined,
    'water': Icons.water_drop_outlined,
    'wifi': Icons.wifi_rounded,
    'tv': Icons.tv_outlined,
    'furniture': Icons.chair_outlined,
    'repair': Icons.handyman_outlined,
    'laundry': Icons.local_laundry_service_outlined,
  },
  'Shopping': {
    'bag': Icons.shopping_bag_outlined,
    'clothes': Icons.checkroom_outlined,
    'laptop': Icons.laptop_outlined,
    'watch': Icons.watch_outlined,
    'jewellery': Icons.diamond_outlined,
    'toys': Icons.toys_outlined,
    'gift': Icons.card_giftcard_rounded,
    'flower': Icons.local_florist_outlined,
  },
  'Health and care': {
    'health': Icons.favorite_border_rounded,
    'medicine': Icons.medication_outlined,
    'hospital': Icons.local_hospital_outlined,
    'gym': Icons.fitness_center_rounded,
    'sport': Icons.sports_cricket_outlined,
    'self care': Icons.spa_outlined,
    'haircut': Icons.content_cut_rounded,
  },
  'Fun': {
    'game': Icons.sports_esports_outlined,
    'movie': Icons.movie_outlined,
    'music': Icons.headphones_outlined,
    'ticket': Icons.confirmation_number_outlined,
    'party': Icons.celebration_outlined,
    'camera': Icons.camera_alt_outlined,
    'art': Icons.palette_outlined,
  },
  'Learning and work': {
    'book': Icons.menu_book_outlined,
    'school': Icons.school_outlined,
    'work': Icons.work_outline_rounded,
    'pen': Icons.edit_outlined,
    'printing': Icons.print_outlined,
  },
  'People and giving': {
    'people': Icons.group_outlined,
    'child': Icons.child_care_outlined,
    'pet': Icons.pets_outlined,
    'temple': Icons.temple_hindu_outlined,
    'donation': Icons.volunteer_activism_outlined,
  },
  'Money': {
    'tag': Icons.sell_outlined,
    'cash': Icons.payments_outlined,
    'bank': Icons.account_balance_outlined,
    'card': Icons.credit_card_rounded,
    'savings': Icons.savings_outlined,
    'chart': Icons.trending_up_rounded,
    'insurance': Icons.shield_outlined,
    'tax': Icons.percent_rounded,
    'swap': Icons.swap_horiz_rounded,
    'repeat': Icons.autorenew_rounded,
  },
};

final moneyIcons = <String, IconData>{for (final group in moneyIconGroups.values) ...group};

class CategoryStyle {
  final Color color;
  final String icon;
  const CategoryStyle(this.color, this.icon);
  IconData get iconData => moneyIcons[icon] ?? Icons.sell_outlined;
}

const _system = <String, CategoryStyle>{
  'Other': CategoryStyle(Color(0xFF7D7265), 'tag'),
  'General': CategoryStyle(Color(0xFFA89E90), 'tag'),
  'Salary': CategoryStyle(Color(0xFF4E9F3D), 'work'),
  'Income': CategoryStyle(Color(0xFF4E9F3D), 'cash'),
  'Refunds': CategoryStyle(Color(0xFF4E9F3D), 'repeat'),
  'Investments': CategoryStyle(Color(0xFF6C93F7), 'chart'),
  'Loan': CategoryStyle(Color(0xFFB87333), 'people'),
  'Interest': CategoryStyle(Color(0xFFFFB31A), 'chart'),
  'Transfers': CategoryStyle(Color(0xFFA89E90), 'swap'),
  'Cash Withdrawal': CategoryStyle(Color(0xFFA89E90), 'cash'),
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
  return CategoryStyles({for (final c in rows) c.name: CategoryStyle(savedColor(c.colorValue), c.icon)});
});

const _accountColors = [Color(0xFF3D56C5), Color(0xFF4E9F3D), Color(0xFF9A63E8), Color(0xFF6C93F7), Color(0xFFFFB31A)];

Color accountColor(Account a) => a.colorValue != null
    ? savedColor(a.colorValue!)
    : switch (a.type) {
        AccountType.cash => const Color(0xFF4E9F3D),
        AccountType.creditCard => const Color(0xFFFF5B45),
        AccountType.upiLite => const Color(0xFFFFB31A),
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
  return (l + 0.05) / 0.05 > 1.05 / (l + 0.05) ? const Color(0xFF1B120C) : Colors.white;
}
