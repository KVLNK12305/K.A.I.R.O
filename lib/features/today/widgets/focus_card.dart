import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/focus_timer_service.dart';
import '../../../core/theme/kairo_design_system.dart';
import 'today_controls.dart';

/// The running focus session. Renders nothing when there isn't one.
class FocusCard extends ConsumerWidget {
  const FocusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = ref.watch(focusTimerProvider);
    final session = focus.activeSession;
    if (session == null) return const SizedBox.shrink();

    final timer = ref.read(focusTimerProvider.notifier);
    final minutes = (focus.secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (focus.secondsRemaining % 60).toString().padLeft(2, '0');
    final exits = focus.distractionCount;

    return Padding(
      padding: const EdgeInsets.only(bottom: KairoTheme.lg),
      child: KairoCard(
        padding: const EdgeInsets.all(KairoTheme.xl),
        borderColor: KairoTheme.observed,
        child: Column(
          children: [
            Text(
              focus.isPaused ? 'Paused' : 'Focusing on ${session.title}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 15),
            ),
            const SizedBox(height: KairoTheme.sm),
            Text(
              '$minutes:$seconds',
              style: const TextStyle(
                color: KairoTheme.textPrimary,
                fontSize: 64,
                height: 1.1,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            if (exits > 0)
              Text(
                exits == 1 ? 'You left the app once' : 'You left the app $exits times',
                style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 13),
              ),
            const SizedBox(height: KairoTheme.lg),
            BigButton(
              label: focus.isPaused ? 'Resume' : 'Pause',
              icon: focus.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              onPressed: focus.isPaused ? timer.resumeSession : timer.pauseSession,
            ),
            const SizedBox(height: KairoTheme.sm),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final logged = await timer.completeSession();
                if (logged == null) return;
                messenger.showSnackBar(SnackBar(content: Text('Logged ${logged.actualDurationMinutes} min.')));
              },
              child: const Text('End session'),
            ),
          ],
        ),
      ),
    );
  }
}
