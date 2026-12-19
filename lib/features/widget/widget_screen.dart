import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/otter_colors.dart';
import '../../shared/widgets/app_toast.dart';
import 'calendar_home_widget_panel.dart';
import 'home_widget_sync.dart';
import 'widget_calendar_logic.dart';
import 'widget_appearance.dart';
import 'widget_tasks.dart';

final widgetSelectedDateProvider =
    StateProvider<DateTime>((ref) => DateTime.now());

/// Resizable calendar widget surface for Windows / preview / deep-link.
class WidgetScreen extends ConsumerStatefulWidget {
  const WidgetScreen({super.key});

  @override
  ConsumerState<WidgetScreen> createState() => _WidgetScreenState();
}

class _WidgetScreenState extends ConsumerState<WidgetScreen> {
  bool _refreshing = false;
  WidgetAppearance _appearance = const WidgetAppearance();

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final key = await HomeWidgetSync.loadSelectedDateKey();
      final appearance = await WidgetAppearanceStore.load();
      if (!mounted) return;
      ref.read(widgetSelectedDateProvider.notifier).state = parseDateKey(key);
      setState(() => _appearance = appearance);
      await _refreshTasks(silent: true);
    });
  }

  Future<void> _sync(DateTime selected) async {
    final key = formatDateKey(selected);
    await HomeWidgetSync.saveSelectedDateKey(key);
    final tasks = flattenTasks(ref.read(tasksStateProvider));
    await HomeWidgetSync.publish(allTasks: tasks, selectedDateKey: key);
  }

  Future<void> _refreshTasks({bool silent = false}) async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await ref.read(tasksStateProvider.notifier).loadGrouped();
      final sel = ref.read(widgetSelectedDateProvider);
      await _sync(sel);
      if (!silent && mounted) {
        showAppToast(
          context,
          'Список задач обновлён',
          type: AppToastType.success,
        );
      }
    } catch (_) {
      if (!silent && mounted) {
        showAppToast(context, 'Не удалось обновить');
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _openCreate() async {
    final due = formatDateKey(ref.read(widgetSelectedDateProvider));
    await context.push(
      '/app/new-task?dueDate=$due&returnTo=${Uri.encodeComponent('/app/widget')}',
    );
    if (!mounted) return;
    await _refreshTasks(silent: true);
  }

  Future<void> _openTask(String id) async {
    // Existing task → open in the regular in-app editor.
    await context.push(
      '/app/new-task?taskId=${Uri.encodeComponent(id)}&returnTo=${Uri.encodeComponent('/app/widget')}',
    );
    if (!mounted) return;
    await _refreshTasks(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = OtterColors.isDarkOf(context);
    final selected = ref.watch(widgetSelectedDateProvider);
    final tasksState = ref.watch(tasksStateProvider);
    final all = flattenTasks(tasksState);
    final snapshot = buildWidgetSnapshot(
      selected: selected,
      allTasks: all,
      showCompleted: _appearance.showCompleted,
    );

    ref.listen(tasksStateProvider, (_, next) {
      final sel = ref.read(widgetSelectedDateProvider);
      // ignore: discarded_futures
      HomeWidgetSync.publish(
        allTasks: flattenTasks(next),
        selectedDateKey: formatDateKey(sel),
      );
    });

    return Scaffold(
      backgroundColor: OtterColors.pageBg(isDark),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 720),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: CalendarHomeWidgetPanel(
                snapshot: snapshot,
                appearance: _appearance,
                refreshing: _refreshing,
                onToday: () async {
                  final now = DateTime.now();
                  ref.read(widgetSelectedDateProvider.notifier).state = now;
                  await _sync(now);
                },
                onPrevWeek: () async {
                  final next = shiftWeek(selected, -1);
                  ref.read(widgetSelectedDateProvider.notifier).state = next;
                  await _sync(next);
                },
                onNextWeek: () async {
                  final next = shiftWeek(selected, 1);
                  ref.read(widgetSelectedDateProvider.notifier).state = next;
                  await _sync(next);
                },
                onPickDate: (dateKey) async {
                  final d = parseDateKey(dateKey);
                  ref.read(widgetSelectedDateProvider.notifier).state = d;
                  await _sync(d);
                },
                onAddTask: () {
                  // ignore: discarded_futures
                  _openCreate();
                },
                onOpenTask: (id) {
                  // ignore: discarded_futures
                  _openTask(id);
                },
                onToggleComplete: (id) async {
                  final task = ref
                      .read(tasksStateProvider.notifier)
                      .findTaskById(id);
                  if (task == null) return;
                  await ref
                      .read(tasksStateProvider.notifier)
                      .completeTask(task);
                  await _sync(ref.read(widgetSelectedDateProvider));
                },
                onRefresh: () {
                  // ignore: discarded_futures
                  _refreshTasks();
                },
                onSettings: () async {
                  await context.push('/app/widget-settings');
                  final appearance = await WidgetAppearanceStore.load();
                  if (!mounted) return;
                  setState(() => _appearance = appearance);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
