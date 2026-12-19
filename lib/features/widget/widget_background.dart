import 'dart:io';

import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/config/env.dart';
import '../../core/network/api_client.dart';
import '../../core/offline/task_list_cache.dart';
import '../../core/storage/token_storage.dart';
import '../../core/providers/providers.dart';
import '../../data/models/ui/ui_models.dart';
import '../../data/services/tasks_service.dart';
import 'home_widget_sync.dart';

const _backgroundActions = {'today', 'prev', 'next', 'day', 'refresh', 'toggle'};

/// Handles home-widget taps without opening the app.
@pragma('vm:entry-point')
Future<void> otterWidgetBackgroundCallback(Uri? uri) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (uri == null) return;
  final action = uri.queryParameters['action'] ?? '';
  debugPrint('[OtterWidget] background action=$action uri=$uri');
  if (!_backgroundActions.contains(action)) return;

  try {
    await Env.load().timeout(const Duration(seconds: 2));
  } catch (e) {
    debugPrint('[OtterWidget] env load failed: $e');
  }

  String? token;
  try {
    token = await TokenStorage().getAccessToken();
  } catch (e) {
    debugPrint('[OtterWidget] token read failed: $e');
    return;
  }
  if (token == null || token.isEmpty) {
    debugPrint('[OtterWidget] no session, clearing widget');
    await HomeWidgetSync.clear();
    return;
  }

  switch (action) {
    case 'today':
      await HomeWidgetSync.goToday();
      await _republishFromCacheOrNetwork();
      return;
    case 'prev':
      await HomeWidgetSync.shiftSelectedWeek(-1);
      await _republishFromCacheOrNetwork();
      return;
    case 'next':
      await HomeWidgetSync.shiftSelectedWeek(1);
      await _republishFromCacheOrNetwork();
      return;
    case 'day':
      final date = uri.queryParameters['date'];
      if (date != null && date.isNotEmpty) {
        await HomeWidgetSync.pickDate(date);
      }
      await _republishFromCacheOrNetwork();
      return;
    case 'refresh':
      await _refreshFromNetwork();
      return;
    case 'toggle':
      final id = uri.queryParameters['id'] ?? '';
      if (id.isNotEmpty) await _toggleTask(id);
      return;
  }
}

Future<void> registerOtterWidgetInteractivity() async {
  if (kIsWeb || !Platform.isAndroid) return;
  try {
    await HomeWidget.registerInteractivityCallback(otterWidgetBackgroundCallback);
  } catch (_) {}
}

Future<List<Task>> _cachedTasks() async {
  final groups = await TaskListCache.load();
  if (groups == null) return const [];
  return [for (final list in groups.values) ...list];
}

Future<void> _republishFromCacheOrNetwork() async {
  final cached = await _cachedTasks();
  if (cached.isNotEmpty) {
    await HomeWidgetSync.publish(allTasks: cached);
    return;
  }
  await _refreshFromNetwork();
}

Future<void> _refreshFromNetwork() async {
  final client = ApiClient(TokenStorage(), null);
  final groups = await TasksService(client).fetchGrouped();
  await TaskListCache.save(groups);
  await HomeWidgetSync.publish(
    allTasks: [for (final list in groups.values) ...list],
  );
}

Future<void> _toggleTask(String id) async {
  final groups = await TaskListCache.load() ?? <TaskGroupKey, List<Task>>{};
  Task? current;
  for (final list in groups.values) {
    for (final task in list) {
      if (task.id == id) current = task;
    }
  }

  final client = ApiClient(TokenStorage(), null);
  final service = TasksService(client);
  current ??= await service.fetchTask(id);

  final optimistic = current.copyWith(
    completed: !current.completed,
    completedAt: !current.completed
        ? DateTime.now().toIso8601String().split('T').first
        : current.completedAt,
  );
  await _storeTask(groups, optimistic);
  await HomeWidgetSync.publish(
    allTasks: [for (final list in groups.values) ...list],
  );

  try {
    final result = await service.toggleComplete(
      id,
      wasCompleted: current.completed,
    );
    final pinned = result.task.copyWith(
      completed: optimistic.completed,
      dueDate: current.dueDate,
      dueTime: current.dueTime,
    );
    final latest = await TaskListCache.load() ?? groups;
    await _storeTask(latest, pinned);
    await HomeWidgetSync.publish(
      allTasks: [for (final list in latest.values) ...list],
    );
    if (optimistic.completed) {
      await _cancelReminder(id, title: current.title);
    }
  } catch (e) {
    debugPrint('[OtterWidget] toggle failed: $e');
    final latest = await TaskListCache.load() ?? groups;
    await _storeTask(latest, current);
    await HomeWidgetSync.publish(
      allTasks: [for (final list in latest.values) ...list],
    );
  }
}

Future<void> _cancelReminder(String taskId, {String? title}) async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    final parsed = int.tryParse(taskId);
    if (parsed != null) await plugin.cancel(parsed);
    final active = await plugin.getActiveNotifications();
    final taskTitle = title?.trim() ?? '';
    for (final item in active) {
      final notificationId = item.id;
      if (notificationId == null) continue;
      final channel = item.channelId;
      if (channel != null &&
          channel.isNotEmpty &&
          channel != 'task_reminders') {
        continue;
      }
      final payload = item.payload ?? '';
      final body = item.body?.trim() ?? '';
      final bigText = item.bigText?.trim() ?? '';
      final matchesPayload = payload == taskId || payload.endsWith(taskId);
      final matchesTitle =
          taskTitle.isNotEmpty && (body == taskTitle || bigText == taskTitle);
      if (matchesPayload ||
          matchesTitle ||
          notificationId.toString() == taskId) {
        await plugin.cancel(notificationId, tag: item.tag);
      }
    }
  } catch (_) {}
}

Future<void> _storeTask(
  Map<TaskGroupKey, List<Task>> groups,
  Task task,
) async {
  for (final key in groups.keys.toList()) {
    groups[key] = [for (final item in groups[key]!) if (item.id != task.id) item];
  }
  final key = TasksNotifier.groupKeyForTask(task);
  groups[key] = [task, ...?groups[key]];
  await TaskListCache.save(groups);
}
