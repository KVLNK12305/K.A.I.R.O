import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/task.dart';
import '../../../core/services/daily_plan_service.dart';
import '../../../core/theme/kairo_design_system.dart';
import 'today_controls.dart';

/// Quick capture plus everything still open.
class TaskList extends ConsumerStatefulWidget {
  const TaskList({super.key});

  @override
  ConsumerState<TaskList> createState() => _TaskListState();
}

class _TaskListState extends ConsumerState<TaskList> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _controller.text.trim();
    if (title.isEmpty) return;
    _controller.clear();
    await ref.read(dailyPlanServiceProvider).addTask(title);
    if (mounted) ref.invalidate(openTasksProvider);
  }

  Future<void> _complete(Task task) async {
    final service = ref.read(dailyPlanServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    await service.setTaskCompleted(task.id, true);
    if (!mounted) return;
    ref.invalidate(openTasksProvider);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text('Done: ${task.title}'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          await service.setTaskCompleted(task.id, false);
          if (mounted) ref.invalidate(openTasksProvider);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(openTasksProvider).value ?? const <Task>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Tasks', style: KairoTheme.title),
        const SizedBox(height: KairoTheme.sm),
        PlainField(
          controller: _controller,
          hint: 'Add a task',
          onSubmitted: (_) => _add(),
          suffix: IconButton(
            tooltip: 'Add task',
            icon: const Icon(Icons.add_rounded, color: KairoTheme.textPrimary),
            onPressed: _add,
          ),
        ),
        const SizedBox(height: KairoTheme.xs),
        for (final task in tasks)
          CheckboxListTile(
            key: ValueKey(task.id),
            value: false,
            onChanged: (_) => _complete(task),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(task.title, style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 16)),
          ),
      ],
    );
  }
}
