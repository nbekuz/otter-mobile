import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/providers/providers.dart';
import '../../core/routing/app_router.dart';
import 'home_widget_sync.dart';
import 'widget_tasks.dart';

const _widgetLaunchChannel = MethodChannel('com.nbekdev.otter/widget');

String? _lastHandledUri;
DateTime? _lastHandledAt;

Future<void> initHomeWidgetDeepLinks(WidgetRef ref) async {
  if (kIsWeb) return;
  try {
    final initial = await HomeWidget.initiallyLaunchedFromHomeWidget();
    if (initial != null) {
      await handleWidgetUri(ref, initial);
    }
  } catch (_) {}
  await consumePendingWidgetLaunch(ref);

  HomeWidget.widgetClicked.listen((uri) {
    // ignore: discarded_futures
    handleWidgetUri(ref, uri);
  });
}

Future<void> consumePendingWidgetLaunch(WidgetRef ref) async {
  if (kIsWeb) return;
  try {
    final raw = await _widgetLaunchChannel.invokeMethod<String>('consumeLaunchUri');
    if (raw == null || raw.isEmpty) return;
    await handleWidgetUri(ref, Uri.tryParse(raw));
  } catch (_) {}
}

Future<void> handleWidgetUri(WidgetRef ref, Uri? uri) async {
  if (uri == null) return;
  if (uri.scheme != 'otter' || uri.host != 'widget') {
    // Also accept otter://widget?... parsed as path
    if (!(uri.toString().contains('widget'))) return;
  }

  final key = uri.toString();
  final now = DateTime.now();
  if (_lastHandledUri == key &&
      _lastHandledAt != null &&
      now.difference(_lastHandledAt!) < const Duration(milliseconds: 800)) {
    return;
  }
  _lastHandledUri = key;
  _lastHandledAt = now;

  final action = uri.queryParameters['action'] ?? '';
  final router = await _router();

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
      final fromUri = uri.queryParameters['date'] ?? '';
      final stored = await HomeWidgetSync.loadSelectedDateKey();
      // Day taps update the widget store immediately. Prefer that date so a
      // stale launch URI cannot reopen the form on today.
      final due = stored.length == 10
          ? stored
          : (fromUri.length == 10 ? fromUri : stored);
      await HomeWidgetSync.saveSelectedDateKey(due);
      _go(
        router,
        '/app/new-task?dueDate=$due&returnTo=${Uri.encodeComponent('/app/widget')}',
      );
      await _republish(ref);
      return;
    case 'refresh':
      await ref.read(tasksStateProvider.notifier).loadGrouped();
      await _republish(ref);
      _go(router, '/app/widget');
      return;
    case 'settings':
      _go(router, '/app/widget-settings');
      return;
    case 'open':
      final id = uri.queryParameters['id'] ?? '';
      if (id.isNotEmpty) {
        // Open existing task in the regular in-app editor.
        await _goUntil(
          router,
          '/app/new-task?taskId=${Uri.encodeComponent(id)}&returnTo=${Uri.encodeComponent('/app/widget')}',
          'new-task',
        );
      } else {
        _go(router, '/app/widget');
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
      _go(router, '/app/widget');
      await _republish(ref);
      return;
  }

  await _republish(ref);
  _go(router, '/app/widget');
}

Future<GoRouter?> _router() async {
  for (var i = 0; i < 20; i++) {
    final routerCtx = appRootNavigatorKey.currentContext;
    final router = routerCtx != null ? GoRouter.maybeOf(routerCtx) : null;
    if (router != null) return router;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return null;
}

void _go(GoRouter? router, String location) {
  router?.go(location);
}

Future<void> _goUntil(GoRouter? router, String location, String marker) async {
  if (router == null) return;
  for (var i = 0; i < 6; i++) {
    router.go(location);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final current = router.routerDelegate.currentConfiguration.uri.toString();
    if (current.contains(marker)) return;
  }
}

Future<void> _republish(WidgetRef ref) async {
  final tasks = flattenTasks(ref.read(tasksStateProvider));
  final key = await HomeWidgetSync.loadSelectedDateKey();
  await HomeWidgetSync.publish(allTasks: tasks, selectedDateKey: key);
}
