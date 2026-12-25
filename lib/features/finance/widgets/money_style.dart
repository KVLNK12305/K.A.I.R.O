import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/finance/paise.dart';
import '../../../core/services/finance/money_settings.dart';
import 'category_style.dart';

/// Look of Money and Time: true black, rice-white figures, and flat colour that always means the
/// same thing. White is the main action and marigold is what's selected.
abstract final class Money {
  static bool get _light => MoneySettings.current.light;
  static Color _pick(int dark, int light) => Color(_light ? light : dark);

  static Color get page => _pick(0xFF000000, 0xFFFBF7EE);
  static Color get card => _pick(0xFF000000, 0xFFFFFFFF); // Told apart by its outline
  static Color get raised => _pick(0xFF2A201A, 0xFFEFE6D6);
  static Color get hairline => _pick(0xFF45372D, 0xFFD5C8B4);

  static Color get text => _pick(0xFFFBF7EE, 0xFF1B120C);
  static Color get secondary => _pick(0xFFCFC5B6, 0xFF51463B);
  static Color get muted => _pick(0xFFA89E90, 0xFF6A5E51);

  // Checked for contrast and colour blindness, side by side and against the page
  static Color get spent => _pick(0xFFF0689F, 0xFFC2347A);
  static Color get received => _pick(0xFF4E9F3D, 0xFF3A6B14);
  static Color get saved => _pick(0xFF6C93F7, 0xFF2C56B8);
  static Color get problem => _pick(0xFFFF5B45, 0xFFC4290F);
  static Color get accent => _pick(0xFFFFB31A, 0xFFD98200);

  /// Meals and other plain things in a chart.
  static Color get neutral => _pick(0xFFD8CDBB, 0xFFA79A86);

  /// The main button.
  static Color get main => _pick(0xFFFBF7EE, 0xFF1B120C);

  /// Text and icons on bright blocks, in either theme.
  static const ink = Color(0xFF1B120C);

  // One variable font for everything. Big figures are set narrower.
  static TextStyle _type(double size, double height, int weight, Color color, {double width = 100}) => TextStyle(
        fontFamily: 'Anek Latin',
        fontSize: size,
        height: height,
        leadingDistribution: TextLeadingDistribution.even,
        letterSpacing: 0,
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        fontVariations: [FontVariation('wght', weight.toDouble()), FontVariation('wdth', width)],
        color: color,
      );
  static TextStyle _sans(double size, double line, int weight, Color color) => _type(size, line / size, weight, color);
  static TextStyle number(double size, {int weight = 700, Color? color}) =>
      _type(size, 1.25, weight, color ?? text, width: size >= 28 ? 80 : 100);

  static TextStyle get title => _sans(24, 32, 800, text);
  static TextStyle get heading => _sans(20, 28, 800, text);
  static TextStyle get body => _sans(16, 24, 700, text);
  static TextStyle get button => _sans(15, 20, 700, text);
  static TextStyle get caption => _sans(14, 20, 500, secondary);
  static TextStyle get meta => _sans(12, 16, 600, muted);
  static TextStyle get figure => number(16);

  static final _rupees = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  /// Shown in place of every amount while the user hides them.
  static const hiddenAmount = '₹ ••••';
  static bool get hidden => MoneySettings.current.hidden;

  static String rupees(double amount) => hidden ? hiddenAmount : _rupees.format(amount);

  static final _compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  static String short(double amount) => hidden ? '₹ ••' : _compact.format(amount);

  static const maxCategories = 5;

  /// The largest five categories, with the rest gathered under "Other".
  static List<(String, double)> topCategories(Map<String, double> byCategory) {
    final sorted = byCategory.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final named = sorted.where((e) => e.key != 'Other').take(maxCategories).toList();
    final rest = sumMoney(sorted.where((e) => !named.contains(e)).map((e) => e.value));
    return [for (final e in named) (e.key, e.value), if (rest > 0) ('Other', rest)];
  }
}

/// A big figure: light currency, heavy rupees, small raised paise.
class BigAmount extends StatelessWidget {
  final double amount;
  final double size;
  final Color? color;
  const BigAmount(this.amount, {super.key, this.size = 40, this.color});

  @override
  Widget build(BuildContext context) {
    if (Money.hidden) {
      return Text(Money.hiddenAmount, semanticsLabel: 'Amount hidden', style: Money.number(size, weight: 800, color: color));
    }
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
      shape: StadiumBorder(side: color == null ? BorderSide(color: Money.hairline, width: 2) : BorderSide.none),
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
          side: BorderSide(color: Money.hairline),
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
  const MoneyButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.primary = true,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final filled = primary && enabled;
    final ink = !enabled
        ? Money.muted
        : filled
            ? inkOn(Money.main)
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
            color: filled ? Money.main : Money.raised,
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

  /// For keys and tokens: shown as dots, and kept out of the keyboard's suggestions.
  final bool secret;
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
    this.secret = false,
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
      obscureText: secret,
      enableSuggestions: !secret,
      autocorrect: !secret,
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
              labelStyle: Money.button.copyWith(fontSize: 14, color: value == selected ? inkOn(Money.accent) : Money.text),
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
    // Pages are pure black too, so the edge needs a line of its own
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(color: Money.hairline),
    ),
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
              decoration: BoxDecoration(color: Money.hairline, borderRadius: BorderRadius.circular(2)),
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

/// A slim list line: a round icon, two lines of text, and a figure.
class MoneyRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? below;
  final Widget? trailing;
  final VoidCallback? onTap;
  const MoneyRow({super.key, required this.leading, required this.title, this.subtitle, this.below, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: Money.button, maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (subtitle != null) Text(subtitle!, style: Money.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ?below,
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              ],
            ),
          ),
        ),
      );
}

class RoundIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  const RoundIcon(this.icon, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, size: 20, color: inkOn(color)),
      );
}

/// Rows that belong together, on one card.
class MoneyGroup extends StatelessWidget {
  final List<Widget> children;
  const MoneyGroup(this.children, {super.key});

  @override
  Widget build(BuildContext context) =>
      MoneyCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: children));
}

/// How far along something is. Colour is backed up by the text beside it.
class MoneyBar extends StatelessWidget {
  final double share;
  final Color color;
  const MoneyBar(this.share, this.color, {super.key});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: share.isFinite ? share.clamp(0, 1).toDouble() : 0,
          minHeight: 8,
          color: color,
          backgroundColor: Money.hairline,
        ),
      );
}

/// One column on a phone. Two on a tablet, or a phone on its side.
class MoneyColumns extends StatelessWidget {
  final List<Widget> first;
  final List<Widget> second;
  const MoneyColumns({super.key, required this.first, required this.second});

  static const wide = 700.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, box) {
          Widget column(List<Widget> children) =>
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
          if (box.maxWidth < wide || first.isEmpty || second.isEmpty) return column([...first, ...second]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: column(first)),
              const SizedBox(width: 24),
              Expanded(child: column(second)),
            ],
          );
        },
      );
}

/// Ask before something that can't be undone.
Future<bool> confirmMoney(BuildContext context, {required String title, required String note, String action = 'Delete'}) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Money.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: Money.heading),
      content: Text(note, style: Money.caption),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Keep it', style: Money.button),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action, style: Money.button.copyWith(color: Money.problem)),
        ),
      ],
    ),
  );
  return sure == true;
}

PreferredSizeWidget moneyAppBar(String title, {List<Widget>? actions}) => AppBar(
      backgroundColor: Money.page,
      foregroundColor: Money.text,
      iconTheme: IconThemeData(color: Money.text),
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      title: Text(title, style: Money.title),
      actions: actions,
    );

class MoneySwitch extends StatelessWidget {
  final String label;
  final bool on;
  final ValueChanged<bool>? onChanged;
  final String? note;
  const MoneySwitch(this.label, this.on, this.onChanged, {super.key, this.note});

  @override
  Widget build(BuildContext context) => SwitchListTile(
        value: on,
        onChanged: onChanged,
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: Money.button),
        subtitle: note == null ? null : Text(note!, style: Money.meta),
        activeThumbColor: inkOn(Money.accent),
        activeTrackColor: Money.accent,
        inactiveThumbColor: Money.muted,
        inactiveTrackColor: Money.raised,
      );
}
