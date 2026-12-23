import 'package:material_ui/material_ui.dart';
import '../../../core/theme/kairo_design_system.dart';

/// Full-width primary action, sized to be hit without aiming.
class BigButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  const BigButton({super.key, required this.label, this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? null : Icon(icon, size: 24),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: KairoTheme.textPrimary,
        foregroundColor: Colors.black,
        minimumSize: const Size.fromHeight(56),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusMd)),
      ),
    );
  }
}

class PlainField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? error;
  final Widget? suffix;
  final bool autofocus;
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;

  const PlainField({
    super.key,
    required this.controller,
    required this.hint,
    this.error,
    this.suffix,
    this.autofocus = false,
    this.action = TextInputAction.done,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
          borderSide: BorderSide(color: color),
        );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: action,
      onSubmitted: onSubmitted,
      style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        errorText: error,
        hintStyle: const TextStyle(color: KairoTheme.textSecondary, fontSize: 16, fontWeight: FontWeight.w400),
        fillColor: KairoTheme.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: KairoTheme.lg, vertical: 14),
        border: border(KairoTheme.border),
        enabledBorder: border(KairoTheme.border),
        focusedBorder: border(KairoTheme.textSecondary),
        suffixIcon: suffix,
      ),
    );
  }
}

/// Bottom sheet that stays above the keyboard.
Future<T?> showTodaySheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: KairoTheme.surface,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
    ),
    builder: (ctx) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        KairoTheme.xl,
        KairoTheme.xl,
        KairoTheme.xl,
        MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.paddingOf(ctx).bottom + KairoTheme.xl,
      ),
      child: child,
    ),
  );
}

class PickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const PickChip({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: KairoTheme.surfaceElevated,
      selectedColor: KairoTheme.textPrimary,
      side: const BorderSide(color: KairoTheme.borderActive),
      labelStyle: TextStyle(
        color: selected ? Colors.black : KairoTheme.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
