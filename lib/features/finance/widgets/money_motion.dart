import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'category_style.dart';
import 'money_style.dart';

/// Zero when the user has turned animations off.
Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: milliseconds);

/// A row of choices with one highlight that glides to the picked one.
class GlideSwitch<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final Color? background;
  const GlideSwitch({super.key, required this.options, required this.selected, required this.onSelected, this.background});

  @override
  Widget build(BuildContext context) {
    final index = options.indexWhere((o) => o.$1 == selected);
    final last = options.length - 1;
    return Material(
      color: background ?? Money.card,
      shape: StadiumBorder(side: background == null ? BorderSide(color: Money.hairline) : BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 48,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: motion(context, 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment(last == 0 ? 0 : index / last * 2 - 1, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: DecoratedBox(
                  key: const ValueKey('glide highlight'),
                  decoration: ShapeDecoration(shape: const StadiumBorder(), color: Money.accent),
                ),
              ),
            ),
            Row(
              children: [
                for (final (value, label) in options)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: value == selected,
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          if (value != selected) HapticFeedback.selectionClick();
                          onSelected(value);
                        },
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: AnimatedDefaultTextStyle(
                                duration: motion(context, 240),
                                style: Money.button.copyWith(fontSize: 14, color: value == selected ? inkOn(Money.accent) : Money.secondary),
                                child: Text(label),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Deletes only after being held until it fills up. Letting go early changes nothing.
/// Screen readers and switch access can't hold, so there a tap asks first.
class HoldToDelete extends StatefulWidget {
  final Future<void> Function()? onDelete;

  /// Asked when holding isn't possible.
  final String question;
  final String note;
  const HoldToDelete({super.key, required this.onDelete, required this.question, required this.note});

  static const holdFor = Duration(milliseconds: 800);

  @override
  State<HoldToDelete> createState() => _HoldToDeleteState();
}

class _HoldToDeleteState extends State<HoldToDelete> with SingleTickerProviderStateMixin {
  // This is how long to hold, not decoration, so it stays when animations are off.
  late final _fill = AnimationController(
      vsync: this, duration: HoldToDelete.holdFor, reverseDuration: const Duration(milliseconds: 160), animationBehavior: AnimationBehavior.preserve)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _delete();
    });
  bool _deleting = false;

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_deleting || widget.onDelete == null) return;
    _deleting = true;
    HapticFeedback.mediumImpact();
    try {
      await widget.onDelete!();
    } finally {
      _deleting = false;
      if (mounted) _fill.reverse();
    }
  }

  Future<void> _ask() async {
    if (await confirmMoney(context, title: widget.question, note: widget.note)) await _delete();
  }

  void _letGo() {
    if (!_deleting && _fill.status != AnimationStatus.completed) _fill.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onDelete != null;
    final assisted = MediaQuery.accessibleNavigationOf(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Delete',
      excludeSemantics: true,
      onTap: enabled ? _ask : null,
      child: GestureDetector(
        onTapDown: enabled && !assisted ? (_) => _fill.forward() : null,
        onTapUp: enabled && !assisted ? (_) => _letGo() : null,
        onTapCancel: enabled && !assisted ? _letGo : null,
        onTap: enabled && assisted ? _ask : null,
        child: Material(
          color: Money.raised,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _fill,
                  builder: (_, _) => FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _fill.value,
                    child: ColoredBox(color: Money.problem.withValues(alpha: 0.35)),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52, minWidth: double.infinity),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Center(
                    heightFactor: 1,
                    child: Text(assisted ? 'Delete' : 'Hold to delete',
                        textAlign: TextAlign.center,
                        style: Money.button.copyWith(color: enabled ? Money.problem : Money.muted)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A button that shrinks to a spinner while it works, for things that take a while.
class ProgressButton extends StatelessWidget {
  final String label;
  final String busyLabel;
  final bool busy;
  final VoidCallback onPressed;
  const ProgressButton(this.label, {super.key, required this.busyLabel, required this.busy, required this.onPressed});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, box) => Center(
          child: AnimatedContainer(
            duration: motion(context, 260),
            curve: Curves.easeOutCubic,
            width: busy ? 52 : box.maxWidth,
            constraints: const BoxConstraints(minHeight: 52),
            child: busy
                ? Semantics(
                    label: busyLabel,
                    liveRegion: true,
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.all(14),
                      decoration: ShapeDecoration(shape: const StadiumBorder(), color: Money.main),
                      child: FittedBox(child: CircularProgressIndicator(color: inkOn(Money.main))),
                    ),
                  )
                // Full width from the start and revealed as it grows, so the label never wraps on the way.
                : ClipPath(
                    clipper: const ShapeBorderClipper(shape: StadiumBorder()),
                    child: OverflowBox(
                      minWidth: box.maxWidth,
                      maxWidth: box.maxWidth,
                      fit: OverflowBoxFit.deferToChild,
                      child: MoneyButton(label, onPressed: onPressed),
                    ),
                  ),
          ),
        ),
      );
}

/// Shows where content will be, then fades to it, so nothing jumps and nothing wrong flashes by.
class SkeletonHandoff extends StatelessWidget {
  final bool loading;
  final Widget skeleton;
  final Widget child;
  const SkeletonHandoff({super.key, required this.loading, required this.skeleton, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: motion(context, 200),
        layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
        child: KeyedSubtree(
          key: ValueKey(loading),
          child: loading ? Semantics(label: 'Loading', excludeSemantics: true, child: skeleton) : child,
        ),
      );
}

class SkeletonBlock extends StatelessWidget {
  final double? width;
  final double height;
  const SkeletonBlock({super.key, this.width, required this.height});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: Money.raised, borderRadius: BorderRadius.circular(8)),
      );
}

/// Placeholder rows the size of a [MoneyRow].
class SkeletonRows extends StatelessWidget {
  final int count;
  const SkeletonRows(this.count, {super.key});

  @override
  Widget build(BuildContext context) => MoneyGroup([
        for (var i = 0; i < count; i++)
          SizedBox(
            height: 60,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: Money.raised, shape: BoxShape.circle)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(widthFactor: i.isEven ? 0.6 : 0.45, child: const SkeletonBlock(height: 12)),
                    ),
                  ),
                  const SkeletonBlock(width: 48, height: 12),
                ],
              ),
            ),
          ),
      ]);
}
