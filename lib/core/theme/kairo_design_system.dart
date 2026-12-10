import 'dart:async';
import 'package:flutter/material.dart';

/// K.A.I.R.O. Design System Tokens & Semantic Primitives
/// Principles: Sharp, Sparse, Editorial, High Information Density, Zero Slop.
class KairoTheme {
  // ─── Semantic Palette ───
  static const Color background = Color(0xFF000000); // Pure Black
  static const Color surface = Color(0xFF0D0D0D);    // Deep Charcoal
  static const Color surfaceElevated = Color(0xFF161616); // Modals / Inputs / Elevated
  static const Color border = Color(0xFF222222);     // 1px Hairline Border
  static const Color borderActive = Color(0xFF383838);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xB3FFFFFF); // 70%
  static const Color textMuted = Color(0x61FFFFFF);     // 38%
  static const Color textFaint = Color(0x38FFFFFF);     // 22%

  // ─── Epistemic Source Colors ───
  static const Color observed = Color(0xFF8DC0FA);    // Pastel Blue: Active device telemetry
  static const Color inferred = Color(0xFFD1C4E9);    // Pastel Purple: Baseline model inference
  static const Color recommended = Color(0xFFFAD168); // Pastel Amber: Action guidance / priority
  static const Color success = Color(0xFFC7F3C6);     // Pastel Mint: Verifiable completion
  static const Color warning = Color(0xFFFF6B6B);     // Muted Coral Red: Divergence / risk

  // ─── Spacing Scale ───
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 28.0;

  // ─── Corner Radii (Disciplined, Non-Bubbly) ───
  static const double radiusSm = 4.0;
  static const double radiusMd = 8.0;
  static const double radiusLg = 12.0;

  // ─── Typography Presets ───
  static const TextStyle display = TextStyle(
    color: textPrimary,
    fontSize: 26,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.5,
  );

  static const TextStyle title = TextStyle(
    color: textPrimary,
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
  );

  static const TextStyle sectionHeader = TextStyle(
    color: textMuted,
    fontSize: 10,
    fontWeight: FontWeight.w800,
    fontFamily: 'monospace',
    letterSpacing: 1.5,
  );

  static const TextStyle monoNumber = TextStyle(
    color: textPrimary,
    fontSize: 20,
    fontWeight: FontWeight.w900,
    fontFamily: 'monospace',
  );

  static const TextStyle body = TextStyle(
    color: textSecondary,
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle meta = TextStyle(
    color: textMuted,
    fontSize: 11,
    fontWeight: FontWeight.w500,
  );
}

/// Minimalist Card Container with sharp corners and hairline border
class KairoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  const KairoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(KairoTheme.lg),
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? KairoTheme.surface,
        borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
        border: Border.all(color: borderColor ?? KairoTheme.border, width: 1),
      ),
      child: child,
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: card,
      );
    }
    return card;
  }
}

/// Sparse, tracked section header with optional trailing action
class KairoSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const KairoSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.xl, KairoTheme.xl, KairoTheme.sm),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: KairoTheme.sectionHeader,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Metric display with source annotation (Observed, Inferred, Calendar)
class KairoMetric extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final String? subtitle;
  final Color? accentColor;
  final String? sourceTag; // e.g. "OBSERVED", "INFERRED", "CALENDAR"

  const KairoMetric({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.subtitle,
    this.accentColor,
    this.sourceTag,
  });

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? KairoTheme.textPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label.toUpperCase(), style: KairoTheme.sectionHeader),
            if (sourceTag != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Text(
                  sourceTag!,
                  style: TextStyle(
                    color: color,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
              ),
            ),
            if (unit != null) ...[
              const SizedBox(width: 4),
              Text(unit!, style: TextStyle(color: color.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!, style: KairoTheme.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ],
    );
  }
}

enum KairoStatusType {
  observed,
  inferred,
  recommended,
  success,
  warning,
  muted,
}

/// Semantic Status Chip with sharp borders
class KairoStatus extends StatelessWidget {
  final String label;
  final Color? color;
  final KairoStatusType? type;

  const KairoStatus({
    super.key,
    required this.label,
    this.color,
    this.type,
  });

  Color _resolveColor() {
    if (color != null) return color!;
    switch (type) {
      case KairoStatusType.observed:
        return KairoTheme.observed;
      case KairoStatusType.inferred:
        return KairoTheme.inferred;
      case KairoStatusType.recommended:
        return KairoTheme.recommended;
      case KairoStatusType.success:
        return KairoTheme.success;
      case KairoStatusType.warning:
        return KairoTheme.warning;
      case KairoStatusType.muted:
      default:
        return KairoTheme.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = _resolveColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: activeColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
        border: Border.all(color: activeColor.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: activeColor,
          fontSize: 9,
          fontWeight: FontWeight.w900,
          fontFamily: 'monospace',
          letterSpacing: 0.8,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Editorial Button with sharp borders and restrained style
class KairoButton extends StatelessWidget {
  final String? label;
  final String? text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isPrimary;
  final bool isFullWidth;
  final bool isLoading;

  const KairoButton({
    super.key,
    this.label,
    this.text,
    required this.onPressed,
    this.icon,
    this.isPrimary = true,
    this.isFullWidth = false,
    this.isLoading = false,
  });

  String get _buttonText => (text ?? label ?? '').toUpperCase();

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (isLoading) {
      content = const SizedBox(
        height: 14,
        width: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
      );
    } else if (icon != null) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15),
          const SizedBox(width: 8),
          Flexible(child: Text(_buttonText, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      );
    } else {
      content = Text(_buttonText);
    }

    final btnStyle = isPrimary
        ? ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm)),
            textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.1, fontFamily: 'monospace'),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: KairoTheme.border, width: 1),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm)),
            textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.1, fontFamily: 'monospace'),
          );

    final widget = isPrimary
        ? ElevatedButton(onPressed: isLoading ? null : onPressed, style: btnStyle, child: content)
        : OutlinedButton(onPressed: isLoading ? null : onPressed, style: btnStyle, child: content);

    if (isFullWidth) {
      return SizedBox(width: double.infinity, child: widget);
    }
    return widget;
  }
}

/// 1px Hairline Divider
class KairoDivider extends StatelessWidget {
  final double verticalMargin;
  final EdgeInsetsGeometry? margin;
  const KairoDivider({super.key, this.verticalMargin = KairoTheme.lg, this.margin});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin ?? EdgeInsets.symmetric(vertical: verticalMargin),
      child: const Divider(height: 1, color: KairoTheme.border),
    );
  }
}

/// Honest Empty State (No pretend data)
class KairoEmptyState extends StatelessWidget {
  final String title;
  final String description;
  final Widget? action;

  const KairoEmptyState({
    super.key,
    required this.title,
    required this.description,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(KairoTheme.xxl),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: KairoTheme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                fontFamily: 'monospace',
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: KairoTheme.textFaint,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// NumberFlow-inspired smooth numeric roll-up for KPIs and counters.
class KairoAnimatedNumber extends StatelessWidget {
  final double value;
  final String Function(double value) formatter;
  final TextStyle style;
  final Duration duration;

  const KairoAnimatedNumber({
    super.key,
    required this.value,
    required this.formatter,
    required this.style,
    this.duration = const Duration(milliseconds: 380),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return Text(formatter(animatedValue), style: style);
      },
    );
  }
}

/// shadcn/ui-inspired compact text field with monospace label and inline error.
class KairoTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? label;
  final String? hint;
  final String? errorText;
  final TextInputType? keyboardType;
  final String? prefixText;
  final TextStyle? style;
  final bool autofocus;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  const KairoTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.errorText,
    this.keyboardType,
    this.prefixText,
    this.style,
    this.autofocus = false,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!.toUpperCase(),
            style: const TextStyle(
              color: KairoTheme.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
        ],
        TextField(
          controller: controller,
          autofocus: autofocus,
          keyboardType: keyboardType,
          maxLines: maxLines,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: style ?? const TextStyle(color: KairoTheme.textPrimary, fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: prefixText,
            prefixStyle: const TextStyle(
              color: KairoTheme.textMuted,
              fontSize: 18,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
            ),
            errorText: errorText,
            errorStyle: const TextStyle(color: KairoTheme.warning, fontSize: 10, fontFamily: 'monospace'),
          ),
        ),
      ],
    );
  }
}

/// Vaul-inspired bottom sheet wrapper with drag handle, header, and keyboard clearance.
class KairoSheet {
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    String? subtitle,
    List<ChangeNotifier> disposeOnClose = const [],
    required WidgetBuilder builder,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: KairoTheme.surface,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
        side: BorderSide(color: KairoTheme.border, width: 1),
      ),
      builder: (ctx) {
        return KairoSheetControllerScope(
          controllers: disposeOnClose,
          child: Padding(
            padding: EdgeInsets.only(
              left: KairoTheme.xl,
              right: KairoTheme.xl,
              top: KairoTheme.md,
              bottom: MediaQuery.viewInsetsOf(ctx).bottom + KairoTheme.xl,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: KairoTheme.md),
                      decoration: BoxDecoration(
                        color: KairoTheme.borderActive,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          title.toUpperCase(),
                          style: const TextStyle(
                            color: KairoTheme.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'monospace',
                            letterSpacing: 1.3,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: KairoTheme.textMuted, size: 18),
                        onPressed: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          Navigator.pop(ctx);
                        },
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle, style: KairoTheme.meta),
                  ],
                  const SizedBox(height: KairoTheme.lg),
                  builder(ctx),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Disposes modal-local controllers only once the route finishes its exit animation
/// and the widget subtree has fully deactivated and unmounted.
class KairoSheetControllerScope extends StatefulWidget {
  final List<ChangeNotifier> controllers;
  final Widget child;

  const KairoSheetControllerScope({
    super.key,
    required this.controllers,
    required this.child,
  });

  @override
  State<KairoSheetControllerScope> createState() => _KairoSheetControllerScopeState();
}

class _KairoSheetControllerScopeState extends State<KairoSheetControllerScope> {
  @override
  void dispose() {
    super.dispose();
    for (final c in widget.controllers) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Sonner-inspired non-blocking top toast with semantic accent and optional action.
class KairoToast {
  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _activeEntry?.remove();
    _activeEntry = null;
  }

  static void show(
    BuildContext context,
    String message, {
    KairoStatusType type = KairoStatusType.observed,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),
  }) {
    dismiss();

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null || !overlay.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(message),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
          action: actionLabel != null && onAction != null
              ? SnackBarAction(label: actionLabel, onPressed: onAction)
              : null,
        ),
      );
      return;
    }

    final Color accent = switch (type) {
      KairoStatusType.success => KairoTheme.success,
      KairoStatusType.warning => KairoTheme.warning,
      KairoStatusType.recommended => KairoTheme.recommended,
      KairoStatusType.inferred => KairoTheme.inferred,
      KairoStatusType.muted => KairoTheme.textSecondary,
      KairoStatusType.observed => KairoTheme.observed,
    };

    final IconData icon = switch (type) {
      KairoStatusType.success => Icons.check_circle_outline_rounded,
      KairoStatusType.warning => Icons.error_outline_rounded,
      KairoStatusType.recommended => Icons.bolt_rounded,
      _ => Icons.info_outline_rounded,
    };

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) {
        return _ToastOverlayWidget(
          message: message,
          accent: accent,
          icon: icon,
          actionLabel: actionLabel,
          onAction: onAction == null
              ? null
              : () {
                  dismiss();
                  onAction();
                },
          onDismiss: dismiss,
        );
      },
    );

    _activeEntry = entry;
    overlay.insert(entry);
    _dismissTimer = Timer(duration, dismiss);
  }
}

class _ToastOverlayWidget extends StatefulWidget {
  final String message;
  final Color accent;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  const _ToastOverlayWidget({
    required this.message,
    required this.accent,
    required this.icon,
    required this.onDismiss,
    this.actionLabel,
    this.onAction,
  });

  @override
  State<_ToastOverlayWidget> createState() => _ToastOverlayWidgetState();
}

class _ToastOverlayWidgetState extends State<_ToastOverlayWidget> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))..forward();
    _slide = Tween<Offset>(begin: const Offset(0, -0.35), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: topInset + 10,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: Dismissible(
              key: ValueKey(widget.message),
              direction: DismissDirection.up,
              onDismissed: (_) => widget.onDismiss(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: KairoTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
                  border: Border.all(color: widget.accent.withValues(alpha: 0.45), width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(widget.icon, color: widget.accent, size: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.message,
                        style: const TextStyle(
                          color: KairoTheme.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (widget.actionLabel != null && widget.onAction != null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: widget.onAction,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: widget.accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
                            border: Border.all(color: widget.accent.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            widget.actionLabel!.toUpperCase(),
                            style: TextStyle(
                              color: widget.accent,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ],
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
