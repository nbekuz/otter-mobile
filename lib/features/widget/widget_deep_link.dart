import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/providers/providers.dart';
import '../../core/routing/app_router.dart';
import 'home_widget_sync.dart';
import 'widget_tasks.dart';

Future<void> initHomeWidgetDeepLinks(WidgetRef ref) async {
  if (kIsWeb) return;
  try {
    final initial = await HomeWidget.initiallyLaunchedFromHomeWidget();
    if (initial != null) {
      await handleWidgetUri(ref, initial);
    }
  } catch (_) {}

  HomeWidget.widgetClicked.listen((uri) {
    // ignore: discarded_futures
    handleWidgetUri(ref, uri);
  });
}

Future<void> handleWidgetUri(WidgetRef ref, Uri? uri) async {
  if (uri == null) return;
  if (uri.scheme != 'otter' || uri.host != 'widget') {
    // Also accept otter://widget?... parsed as path
    if (!(uri.toString().contains('widget'))) return;
  }

  final action = uri.queryParameters['action'] ?? '';
  final routerCtx = appRootNavigatorKey.currentContext;
  final router = routerCtx != null ? GoRouter.maybeOf(routerCtx) : null;

  switch (action) {
    case 'today':
      await HomeWidgetSync.goToday();
      break;
    case 'prev':
      await HomeWidgetSync.shiftSelectedWeek(-1);
      break;
    case 'next':
      await HomeWidgetSync.shiftSelectedWeek(1);
      break;
    case 'day':
      final date = uri.queryParameters['date'];
      if (date != null && date.isNotEmpty) {
        await HomeWidgetSync.pickDate(date);
      }
      break;
    case 'add':
      final due = await HomeWidgetSync.loadSelectedDateKey();
      router?.go(
        '/app/new-task?dueDate=$due&returnTo=${Uri.encodeComponent('/app/widget')}',
      );
      await _republish(ref);
      return;
    case 'refresh':
      await ref.read(tasksStateProvider.notifier).loadGrouped();
      await _republish(ref);
      router?.go('/app/widget');
      return;
    case 'settings':
      router?.go('/app/widget');
      // Settings sheet opens from WidgetScreen; also allow full settings.
      router?.push('/app/settings');
      return;
    case 'open':
      final id = uri.queryParameters['id'] ?? '';
      if (id.isNotEmpty) {
        // Open existing task in the regular in-app editor.
        router?.go(
          '/app/new-task?taskId=${Uri.encodeComponent(id)}&returnTo=${Uri.encodeComponent('/app/widget')}',
        );
      } else {
        router?.go('/app/widget');
      }
      return;
    case 'toggle':
      final id = uri.queryParameters['id'] ?? '';
      if (id.isNotEmpty) {
        final task = ref.read(tasksStateProvider.notifier).findTaskById(id);
        if (task != null) {
          await ref.read(tasksStateProvider.notifier).completeTask(task);
        }
      }
      break;
    default:
      router?.go('/app/widget');
      await _republish(ref);
      return;
  }

  await _republish(ref);
  router?.go('/app/widget');
}

Future<void> _republish(WidgetRef ref) async {
  final tasks = flattenTasks(ref.read(tasksStateProvider));
  final key = await HomeWidgetSync.loadSelectedDateKey();
  await HomeWidgetSync.publish(allTasks: tasks, selectedDateKey: key);
}
