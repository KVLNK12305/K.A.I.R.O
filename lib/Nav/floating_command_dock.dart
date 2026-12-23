import 'dart:ui';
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildNavItem(0, Icons.adjust_rounded, 'Today'),
                _buildNavItem(1, Icons.hourglass_bottom_rounded, 'Time'),
                _buildNavItem(2, Icons.account_balance_wallet_outlined, 'Money'),
                _buildNavItem(3, Icons.more_horiz_rounded, 'More'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = currentIndex == index;
    final color = isSelected ? KairoTheme.textPrimary : KairoTheme.textSecondary;
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () => onItemSelected(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutQuart,
          width: 76,
          height: 50,
          decoration: BoxDecoration(
            color: isSelected ? KairoTheme.surfaceElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
