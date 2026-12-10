import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/today/today_page.dart';
import '../features/mirror/mirror_page.dart';
import '../features/finance/finance_page.dart';
import '../features/order/order_page.dart';
import '../features/roulette/roulette_page.dart';
import '../core/theme/kairo_design_system.dart';
import 'floating_command_dock.dart';
import 'quick_command_sheet.dart';

class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold> {
  int _currentIndex = 0;
  bool _isDockVisible = true;

  final List<Widget> _pages = const [
    TodayPage(),
    MirrorPage(),
    FinancePage(),
    OrderPage(),
    RoulettePage(),
  ];

  void _switchTab(int index) {
    setState(() {
      _currentIndex = index;
      _isDockVisible = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final hideDock = keyboardOpen || !_isDockVisible;

    return Scaffold(
      backgroundColor: KairoTheme.background,
      body: NotificationListener<UserScrollNotification>(
        onNotification: (notification) {
          if (notification.direction == ScrollDirection.reverse && _isDockVisible) {
            setState(() => _isDockVisible = false);
          } else if (notification.direction == ScrollDirection.forward && !_isDockVisible) {
            setState(() => _isDockVisible = true);
          }
          return false;
        },
        child: Stack(
          children: [
            // Preserve scroll position and state across tab switches
            Positioned.fill(
              child: IndexedStack(
                index: _currentIndex,
                children: _pages,
              ),
            ),

            // Floating command dock kept mounted to prevent InheritedWidget deactivation during IME hide
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutQuart,
              left: 0,
              right: 0,
              bottom: hideDock ? -120 : (bottomPadding + 16),
              child: IgnorePointer(
                ignoring: hideDock,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: hideDock ? 0.0 : 1.0,
                  child: Center(
                    child: FloatingCommandDock(
                      currentIndex: _currentIndex,
                      onItemSelected: _switchTab,
                      onQuickCommand: () => QuickCommandSheet.show(
                        context,
                        ref: ref,
                        onSwitchTab: _switchTab,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
