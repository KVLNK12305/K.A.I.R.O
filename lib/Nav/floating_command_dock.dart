import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme/kairo_design_system.dart';

class FloatingCommandDock extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onItemSelected;

  const FloatingCommandDock({
    super.key,
    required this.currentIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(KairoTheme.radiusLg),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0C0C0C).withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(KairoTheme.radiusLg),
              border: Border.all(color: KairoTheme.borderActive, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.7),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SizedBox(
              width: _itemWidth * 4,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // One highlight that travels, so the eye follows it to the new tab.
                  AnimatedPositioned(
                    duration: _duration(context),
                    curve: Curves.easeOutCubic,
                    left: _itemWidth * currentIndex,
                    child: Container(
                      key: const ValueKey('dock highlight'),
                      width: _itemWidth,
                      height: 50,
                      decoration: BoxDecoration(
                        color: KairoTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      _buildNavItem(context, 0, Icons.adjust_rounded, 'Today'),
                      _buildNavItem(context, 1, Icons.hourglass_bottom_rounded, 'Time'),
                      _buildNavItem(context, 2, Icons.account_balance_wallet_outlined, 'Money'),
                      _buildNavItem(context, 3, Icons.more_horiz_rounded, 'More'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _itemWidth = 76.0;

  static Duration _duration(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260);

  Widget _buildNavItem(BuildContext context, int index, IconData icon, String label) {
    final isSelected = currentIndex == index;
    final duration = _duration(context);
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () {
          if (!isSelected) HapticFeedback.selectionClick();
          onItemSelected(index);
        },
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: _itemWidth,
          height: 50,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: isSelected ? 1 : 0),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (_, t, _) {
              final color = Color.lerp(KairoTheme.textSecondary, KairoTheme.textPrimary, t);
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.scale(scale: 1 + 0.12 * t, child: Icon(icon, size: 20, color: color)),
                  const SizedBox(height: 2),
                  Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
