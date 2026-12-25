import 'package:material_ui/material_ui.dart';
import '../../Nav/smooth_page_route.dart';
import '../../core/theme/kairo_design_system.dart';
import '../assistant/assistant_page.dart';
import '../needs/needs_page.dart';
import '../order/order_page.dart';
import '../profile/profile_page.dart';
import '../projects/projects_page.dart';
import '../roulette/roulette_page.dart';
import '../today/widgets/daily_shloka_modal.dart';
import '../wardrobe/wardrobe_page.dart';
import '../workout/workout_page.dart';

/// Everything that isn't part of the daily loop.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget page) => Navigator.push(context, SmoothPageRoute(page: page));

    return Scaffold(
      backgroundColor: KairoTheme.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(KairoTheme.sm, KairoTheme.lg, KairoTheme.sm, 110),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: KairoTheme.md, vertical: KairoTheme.sm),
              child: Text('More', style: KairoTheme.display),
            ),
            _MoreRow(Icons.auto_awesome_outlined, 'Ask', 'Questions and suggestions about your plans, sleep and training', () => open(const AssistantPage())),
            _MoreRow(Icons.settings_outlined, 'Settings and backup', 'You, connections, permissions, your data', () => open(const ProfilePage())),
            _MoreRow(Icons.flag_outlined, 'Commitments and decisions', 'Long-running goals, decision log, parked ideas', () => open(const _WithBackBar(OrderPage()))),
            _MoreRow(Icons.hub_outlined, 'Projects', 'Repositories and architecture', () => open(const ProjectsPage())),
            _MoreRow(Icons.inventory_2_outlined, 'Needs', 'Things to buy, replace or repair', () => open(const NeedsPage())),
            _MoreRow(Icons.fitness_center_rounded, 'Gym', 'Workouts, routines and progress', () => open(const WorkoutPage())),
            _MoreRow(Icons.history_rounded, 'Weekly topic and past reviews', 'Reading prompt and earlier autopsies', () => open(const _WithBackBar(RoulettePage()))),
            _MoreRow(Icons.menu_book_outlined, 'Daily shloka', 'Bhagavad Gita verse for today', () => DailyShlokaModal.show(context)),
            _MoreRow(Icons.checkroom_outlined, 'Wardrobe', 'Your capsule wardrobe', () => open(const WardrobePage())),
          ],
        ),
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _MoreRow(this.icon, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: KairoTheme.textSecondary, size: 22),
      title: Text(title, style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 13)),
      trailing: const Icon(Icons.chevron_right_rounded, color: KairoTheme.textMuted),
    );
  }
}

/// These pages were tabs, so they have no back button of their own.
class _WithBackBar extends StatelessWidget {
  final Widget child;
  const _WithBackBar(this.child);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KairoTheme.background,
      appBar: AppBar(toolbarHeight: 44),
      body: MediaQuery.removePadding(context: context, removeTop: true, child: child),
    );
  }
}
