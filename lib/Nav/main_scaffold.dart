import 'dart:async';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import '../features/today/today_page.dart';
import '../features/time/time_page.dart';
import '../features/finance/finance_page.dart';
import '../features/more/more_page.dart';
import '../core/theme/kairo_design_system.dart';
import 'floating_command_dock.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  static const _money = 2;

  int _currentIndex = 0;
  int _previousIndex = 0;

  /// Goes up each time the home-screen widget asks to add a transaction.
  int _adds = 0;
  StreamSubscription<Uri?>? _widgetTaps;
  bool _isDockVisible = true;

  Widget get _page => switch (_currentIndex) {
        0 => const TodayPage(),
        1 => const TimePage(),
        _money => FinancePage(key: ValueKey(_adds), addNow: _adds > 0),
        _ => const MorePage(),
      };

  @override
  void initState() {
    super.initState();
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_openFrom).catchError((_) {});
    _widgetTaps = HomeWidget.widgetClicked.listen(_openFrom, onError: (_) {});
  }

  @override
  void dispose() {
    _widgetTaps?.cancel();
    super.dispose();
  }

  void _openFrom(Uri? link) {
    final page = {'today': 0, 'time': 1, 'money': _money}[link?.host];
    if (!mounted || link?.scheme != 'kairo' || page == null) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() {
      if (_currentIndex != page) _previousIndex = _currentIndex;
      _currentIndex = page;
      if (page == _money && link!.path == '/add') _adds++;
    });
  }

  @override
  Widget build(BuildContext context) {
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
            // The active page
            Positioned.fill(
              child: TabEntrance(
                key: ValueKey(_currentIndex),
                fromRight: _currentIndex >= _previousIndex,
                child: _page,
              ),
            ),
            
            // The floating command dock (hidden when keyboard is open or scrolling down)
            if (MediaQuery.of(context).viewInsets.bottom == 0)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOutQuart,
                left: 0,
                right: 0,
                bottom: _isDockVisible ? (MediaQuery.of(context).padding.bottom + 16) : -100,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: _isDockVisible ? 1.0 : 0.0,
                  child: Center(
                    child: FloatingCommandDock(
                      currentIndex: _currentIndex,
                      onItemSelected: (index) {
                        setState(() {
                          if (index != _currentIndex) _previousIndex = _currentIndex;
                          _currentIndex = index;
                          _adds = 0;
                          _isDockVisible = true;
                        });
                      },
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

/// Brings a new tab in with a short fade and slide from the side it sits on in the dock.
/// The old tab leaves at once: two copies of a page must never be alive together.
class TabEntrance extends StatefulWidget {
  final bool fromRight;
  final Widget child;
  const TabEntrance({super.key, required this.fromRight, required this.child});

  @override
  State<TabEntrance> createState() => _TabEntranceState();
}

class _TabEntranceState extends State<TabEntrance> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  late final _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    MediaQuery.disableAnimationsOf(context) ? _controller.value = 1 : _controller.forward();
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: Tween(begin: Offset(widget.fromRight ? 0.06 : -0.06, 0), end: Offset.zero).animate(_curve),
          child: widget.child,
        ),
      );
}
