import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'category_style.dart';

/// Look of the Money section, in the spirit of Ivy Wallet: near-black pages, solid blocks of
/// colour, pills, very bold headings and big figures.
abstract final class Money {
  static const page = Color(0xFF111114);
  static const card = Color(0xFF1C1C20);
  static const raised = Color(0xFF2B2B30);
  static const hairline = Color(0xFF35353B);

  static const text = Color(0xFFFAFAFA);
  static const secondary = Color(0xFFB9B8BF);
  static const muted = Color(0xFF9A99A1);

  static const spent = Color(0xFFF29F30);
  static const received = Color(0xFF14CC9E);
  static const saved = Color(0xFF4CC3FF);
  static const problem = Color(0xFFFF6078);
  static const accent = Color(0xFF6B4DFF);

  static const green = LinearGradient(colors: [Color(0xFF14CC9E), Color(0xFF49F2C8)]);
  static const purple = LinearGradient(colors: [Color(0xFF5B3DF0), Color(0xFF7D62FF)]);
  static const white = LinearGradient(colors: [Color(0xFFFAFAFA), Color(0xFFA9A8B0)]);
  static const orange = LinearGradient(colors: [Color(0xFFF29F30), Color(0xFFFFC06B)]);

  // Both fonts are variable, so the weight goes to the font's own axis. Raleway defaults to
  // old-style digits, and Open Sans has no rupee sign, so it borrows Raleway's.
  static TextStyle _sans(double size, double line, int weight, Color color) => TextStyle(
        fontFamily: 'Raleway',
        fontSize: size,
        height: line / size,
        letterSpacing: 0,
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        fontVariations: [FontVariation('wght', weight.toDouble())],
        fontFeatures: const [FontFeature.liningFigures()],
        color: color,
      );
  static TextStyle number(double size, {int weight = 700, Color color = text}) => TextStyle(
        fontFamily: 'Open Sans',
        fontFamilyFallback: const ['Raleway'],
        fontSize: size,
        height: 1.25,
        letterSpacing: 0,
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        fontVariations: [FontVariation('wght', weight.toDouble())],
        color: color,
      );

  static final title = _sans(24, 32, 800, text);
  static final heading = _sans(20, 28, 800, text);
  static final body = _sans(16, 24, 700, text);
  static final button = _sans(15, 20, 700, text);
  static final caption = _sans(14, 20, 500, secondary);
  static final meta = _sans(12, 16, 600, muted);
  static final figure = number(16);

  static final _rupees = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  static String rupees(double amount) => _rupees.format(amount);

  static const maxCategories = 5;

  /// The largest five categories, with the rest gathered under "Other".
  static List<(String, double)> topCategories(Map<String, double> byCategory) {
    final sorted = byCategory.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final named = sorted.where((e) => e.key != 'Other').take(maxCategories).toList();
    final rest = sorted.where((e) => !named.contains(e)).fold<double>(0, (sum, e) => sum + e.value);
    return [for (final e in named) (e.key, e.value), if (rest > 0) ('Other', rest)];
  }
}

/// A figure the way Ivy writes it: light currency, heavy rupees, small raised paise.
class BigAmount extends StatelessWidget {
  final double amount;
  final double size;
  final Color color;
  const BigAmount(this.amount, {super.key, this.size = 40, this.color = Money.text});

  @override
  Widget build(BuildContext context) {
    final paise = ((amount.abs() * 100).round() % 100).toString().padLeft(2, '0');
    final whole = NumberFormat.decimalPattern('en_IN').format((amount.abs() * 100).round() ~/ 100);
    return Semantics(
      label: '${amount < 0 ? 'minus ' : ''}₹$whole.$paise',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${amount < 0 ? '-' : ''}₹ ', style: Money.number(size, weight: 300, color: color)),
            Text(whole, style: Money.number(size, weight: 800, color: color)),
            Padding(
              padding: EdgeInsets.only(top: size * 0.12, left: 2),
              child: Text('.$paise', style: Money.number(size * 0.42, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A coloured pill naming a category, or an outlined one naming an account.
class MoneyPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;
  const MoneyPill(this.label, this.icon, {super.key, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final ink = color == null ? Money.text : inkOn(color!);
    return Material(
      color: color ?? Colors.transparent,
      shape: StadiumBorder(side: color == null ? const BorderSide(color: Money.hairline, width: 2) : BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: onTap == null ? 8 : 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 8),
              Flexible(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Money.meta.copyWith(color: ink)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  const RoundButton(this.icon, this.tooltip, {super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 20),
        style: IconButton.styleFrom(
          backgroundColor: Money.raised,
          disabledBackgroundColor: Money.card,
          foregroundColor: Money.text,
          disabledForegroundColor: Money.muted,
          minimumSize: const Size(48, 48),
        ),
      );
}

class MoneyCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const MoneyCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => Material(
        color: Money.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(padding: padding, child: child),
      );
}

class MoneyHeading extends StatelessWidget {
  final String label;
  final String? action;
  final VoidCallback? onAction;
  final double top;
  const MoneyHeading(this.label, {super.key, this.action, this.onAction, this.top = 32});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(child: Semantics(header: true, child: Text(label, style: Money.heading))),
              if (action != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: Money.received,
                    textStyle: Money.button,
                    padding: const EdgeInsets.only(left: 12),
                    minimumSize: const Size(48, 48),
                  ),
                  child: Text(action!),
                ),
            ],
          ),
        ),
      );
}

class MoneyButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final Gradient gradient;
  const MoneyButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.primary = true,
    this.danger = false,
    this.gradient = Money.purple,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final filled = primary && enabled;
    final ink = !enabled
        ? Money.muted
        : filled
            ? inkOn(gradient.colors.first)
            : (danger ? Money.problem : Money.text);
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            gradient: filled ? gradient : null,
            color: filled ? null : Money.raised,
          ),
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 20, color: ink), const SizedBox(width: 8)],
                    Flexible(child: Text(label, textAlign: TextAlign.center, style: Money.button.copyWith(color: ink))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? error;
  final bool amount;
  final bool autofocus;
  final int maxLines;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  const MoneyField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.error,
    this.amount = false,
    this.autofocus = false,
    this.maxLines = 1,
    this.keyboard,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: 2));
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLines: maxLines,
      minLines: 1,
      onChanged: onChanged,
      keyboardType: amount ? const TextInputType.numberWithOptions(decimal: true) : keyboard,
      cursorColor: Money.received,
      style: amount ? Money.number(20) : Money.body,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: error,
        prefixText: amount ? '₹ ' : null,
        prefixStyle: Money.number(20, weight: 300, color: Money.muted),
        labelStyle: Money.caption,
        floatingLabelStyle: Money.caption,
        hintStyle: Money.body.copyWith(color: Money.muted),
        errorStyle: Money.meta.copyWith(color: Money.problem),
        filled: true,
        fillColor: Money.raised,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: border(Money.raised),
        focusedBorder: border(Money.accent),
        errorBorder: border(Money.problem),
        focusedErrorBorder: border(Money.problem),
      ),
    );
  }
}

/// One choice out of a few.
class MoneyChoices<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T? selected;
  final ValueChanged<T>? onSelected;
  const MoneyChoices({super.key, required this.options, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        children: [
          for (final (value, label) in options)
            ChoiceChip(
              label: Text(label),
              selected: value == selected,
              onSelected: onSelected == null ? null : (_) => onSelected!(value),
              showCheckmark: false,
              labelStyle: Money.button.copyWith(fontSize: 14, color: Money.text),
              selectedColor: Money.accent,
              backgroundColor: Colors.transparent,
              disabledColor: Money.card,
              side: BorderSide(color: value == selected ? Money.accent : Money.hairline, width: 2),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
        ],
      );
}

Future<T?> showMoneySheet<T>(BuildContext context, {required String title, String? note, required Widget child}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Money.page,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 32,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(color: const Color(0xFF45454A), borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Text(title, style: Money.heading),
          if (note != null) ...[const SizedBox(height: 4), Text(note, style: Money.caption)],
          const SizedBox(height: 20),
          child,
        ],
      ),
    ),
  );
}

void showMoneyMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Money.raised,
    content: Text(message, style: Money.body),
  ));
}
