import 'dart:convert';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

/// The user's choices for the Money section. [current] is loaded before the app starts.
class MoneySettings {
  static const storageKey = 'kairo_money_settings';
  static MoneySettings current = const MoneySettings();

  /// Day a money month begins, 1 to 28. Payday, for many people.
  final int monthStart;
  final double? goal;
  final bool hidden;
  final bool locked;
  final bool light;

  /// Rupees per unit of each currency, as last typed by the user.
  final Map<String, double> rates;

  const MoneySettings({
    this.monthStart = 1,
    this.goal,
    this.hidden = false,
    this.locked = false,
    this.light = false,
    this.rates = const {},
  });

  MoneySettings copyWith({
    int? monthStart,
    double? Function()? goal,
    bool? hidden,
    bool? locked,
    bool? light,
    Map<String, double>? rates,
  }) =>
      MoneySettings(
        monthStart: monthStart ?? this.monthStart,
        goal: goal == null ? this.goal : goal(),
        hidden: hidden ?? this.hidden,
        locked: locked ?? this.locked,
        light: light ?? this.light,
        rates: rates ?? this.rates,
      );

  String encode() => jsonEncode({
        'monthStart': monthStart,
        'goal': goal,
        'hidden': hidden,
        'locked': locked,
        'light': light,
        'rates': rates,
      });

  /// Anything unreadable falls back to the default, so a bad value can't stop the app.
  static MoneySettings decode(String? source) {
    try {
      final j = jsonDecode(source!) as Map<String, dynamic>;
      final start = j['monthStart'], goal = j['goal'], rates = j['rates'];
      return MoneySettings(
        monthStart: start is int ? start.clamp(1, 28) : 1,
        goal: goal is num && goal > 0 ? goal.toDouble() : null,
        hidden: j['hidden'] == true,
        locked: j['locked'] == true,
        light: j['light'] == true,
        rates: {
          if (rates is Map)
            for (final e in rates.entries)
              if (e.value is num) '${e.key}': (e.value as num).toDouble(),
        },
      );
    } catch (_) {
      return const MoneySettings();
    }
  }

  static Future<MoneySettings> load() async =>
      current = decode((await SharedPreferences.getInstance()).getString(storageKey));

  Future<void> save() async {
    current = this;
    await (await SharedPreferences.getInstance()).setString(storageKey, encode());
  }
}

/// A month as the user counts it. "December" starts on December's [MoneySettings.monthStart].
abstract final class MoneyMonth {
  static DateTime of(DateTime date) =>
      DateTime(date.year, date.day >= MoneySettings.current.monthStart ? date.month : date.month - 1);

  static DateTime start(DateTime month) => DateTime(month.year, month.month, MoneySettings.current.monthStart);

  /// The first moment that no longer belongs to [month].
  static DateTime end(DateTime month) => DateTime(month.year, month.month + 1, MoneySettings.current.monthStart);

  static DateTime lastDay(DateTime month) => DateTime(month.year, month.month + 1, MoneySettings.current.monthStart - 1);

  static int days(DateTime month) => daysBetween(start(month), end(month));

  /// 1 for the month's first day.
  static int dayNumber(DateTime month, DateTime date) => daysBetween(start(month), date) + 1;

  static DateTime dateOf(DateTime month, int dayNumber) =>
      DateTime(month.year, month.month, MoneySettings.current.monthStart + dayNumber - 1);

  /// Whole days, whatever clocks do in between.
  static int daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  static String label(DateTime month) {
    if (MoneySettings.current.monthStart == 1) {
      return DateFormat(month.year == DateTime.now().year ? 'MMMM' : 'MMM yyyy').format(month);
    }
    final day = DateFormat('d MMM');
    return '${day.format(start(month))} – ${day.format(lastDay(month))}';
  }
}
