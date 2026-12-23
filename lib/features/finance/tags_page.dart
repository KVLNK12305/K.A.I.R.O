import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'widgets/category_style.dart';
import 'widgets/money_charts.dart' show CategoryIcon;
import 'widgets/money_sheets.dart';
import 'widgets/money_style.dart';

/// Every tag. Tap to change one, drag to reorder: the first ones are offered first.
class TagsPage extends ConsumerStatefulWidget {
  const TagsPage({super.key});

  @override
  ConsumerState<TagsPage> createState() => _TagsPageState();
}

class _TagsPageState extends ConsumerState<TagsPage> {
  /// The order just dropped, shown until it has been saved.
  List<String>? _dropped;

  Future<void> _move(List<String> names, int from, int to) async {
    final next = [...names];
    next.insert(to, next.removeAt(from));
    setState(() => _dropped = next);
    await ref.read(categoryServiceProvider).reorder(next);
    ref.invalidate(categoryStylesProvider);
    await ref.read(categoryStylesProvider.future);
    if (mounted) setState(() => _dropped = null);
  }

  @override
  Widget build(BuildContext context) {
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    final names = _dropped ?? styles.names;
    return Scaffold(
      backgroundColor: Money.page,
      appBar: AppBar(
        backgroundColor: Money.page,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        title: Text('Tags', style: Money.title),
      ),
      body: ReorderableListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        buildDefaultDragHandles: false,
        proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
        header: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text('Drag your most used tags to the top. They’re offered first.', style: Money.caption),
        ),
        itemCount: names.length,
        onReorderItem: (from, to) => _move(names, from, to),
        itemBuilder: (_, i) {
          final name = names[i];
          return Padding(
            key: ValueKey(name),
            padding: const EdgeInsets.only(bottom: 8),
            child: MoneyCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: () => CategorySheet.show(context, name: name, style: styles.of(name)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                  child: Row(
                    children: [
                      CategoryIcon(styles.of(name)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(name, style: Money.body, overflow: TextOverflow.ellipsis)),
                      ReorderableDragStartListener(
                        index: i,
                        child: const SizedBox.square(
                          dimension: 48,
                          child: Icon(Icons.drag_handle_rounded, color: Money.muted, semanticLabel: 'Drag to reorder'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: MoneyButton('New tag', icon: Icons.add_rounded, onPressed: () => CategorySheet.show(context)),
        ),
      ),
    );
  }
}
