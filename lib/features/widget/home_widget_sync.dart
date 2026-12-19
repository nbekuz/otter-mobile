import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/ui/ui_models.dart';
import 'widget_appearance.dart';
import 'widget_calendar_logic.dart';

const kOtterWidgetProviderName = 'OtterCalendarWidgetProvider';
const kOtterWidgetAndroidName = 'OtterCalendarWidgetProvider';
const _selectedDateKey = 'otter.widget.selectedDate';

bool get supportsHomeWidget {
  if (kIsWeb) return false;
  return Platform.isAndroid;
}

/// Publishes calendar/task snapshot to the Android home-screen widget.
class HomeWidgetSync {
  HomeWidgetSync._();

  static Future<String> loadSelectedDateKey() async {
    if (supportsHomeWidget) {
      try {
        final fromWidget = await HomeWidget.getWidgetData<String>('selectedDate');
        if (fromWidget != null && fromWidget.length == 10) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_selectedDateKey, fromWidget);
          return fromWidget;
        }
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_selectedDateKey) ?? formatDateKey(DateTime.now());
  }

  static Future<void> saveSelectedDateKey(String dateKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_selectedDateKey, dateKey);
    if (!supportsHomeWidget) return;
    try {
      await HomeWidget.saveWidgetData<String>('selectedDate', dateKey);
    } catch (_) {}
  }

  static Future<void> goToday() async {
    await saveSelectedDateKey(formatDateKey(DateTime.now()));
  }

  static Future<void> shiftSelectedWeek(int weeks) async {
    final current = parseDateKey(await loadSelectedDateKey());
    await saveSelectedDateKey(formatDateKey(shiftWeek(current, weeks)));
  }

  static Future<void> pickDate(String dateKey) async {
    await saveSelectedDateKey(dateKey);
  }

  static Future<void> publish({
    required List<Task> allTasks,
    String? selectedDateKey,
  }) async {
    if (!supportsHomeWidget) return;

    final key = selectedDateKey ?? await loadSelectedDateKey();
    await saveSelectedDateKey(key);
    final selected = parseDateKey(key);
    final appearance = await WidgetAppearanceStore.load();
    final snapshot = buildWidgetSnapshot(
      selected: selected,
      allTasks: allTasks,
      maxTasks: 100,
      showCompleted: appearance.showCompleted,
    );
    await WidgetAppearanceStore.publish(appearance);

    try {
      await HomeWidget.setAppGroupId('group.com.nbekdev.otter');
    } catch (_) {
      /* Android ignores app group */
    }

    await HomeWidget.saveWidgetData<String>('snapshot', snapshot.encode());
    await HomeWidget.saveWidgetData<String>('selectedDate', snapshot.selectedDate);
    await HomeWidget.saveWidgetData<String>('monthTitle', snapshot.monthTitle);
    await HomeWidget.saveWidgetData<int>('todayDay', snapshot.todayDay);
    await HomeWidget.saveWidgetData<String>(
      'weekJson',
      jsonEncode(snapshot.weekDays.map((e) => e.toJson()).toList()),
    );
    await HomeWidget.saveWidgetData<String>(
      'tasksJson',
      jsonEncode(snapshot.tasks.map((e) => e.toJson()).toList()),
    );
    await HomeWidget.saveWidgetData<String>(
      'allTasksJson',
      jsonEncode([
        for (final task in allTasks)
          {
            'id': task.id,
            'title': task.title,
            'dueDate': task.dueDate ?? '',
            'dueTime': task.dueTime ?? '',
            'completed': task.completed,
            'priority': task.priority.name,
            'repeat': task.repeat != RepeatType.none,
          },
      ]),
    );

    for (var i = 0; i < 8; i++) {
      final t = i < snapshot.tasks.length ? snapshot.tasks[i] : null;
      await HomeWidget.saveWidgetData<String>('task_${i}_id', t?.id ?? '');
      await HomeWidget.saveWidgetData<String>('task_${i}_title', t?.title ?? '');
      await HomeWidget.saveWidgetData<String>(
        'task_${i}_label',
        t?.dueLabel ?? '',
      );
      await HomeWidget.saveWidgetData<String>(
        'task_${i}_priority',
        t?.priority.name ?? '',
      );
      await HomeWidget.saveWidgetData<bool>(
        'task_${i}_completed',
        t?.completed ?? false,
      );
      await HomeWidget.saveWidgetData<bool>(
        'task_${i}_repeat',
        t?.hasRepeat ?? false,
      );
      await HomeWidget.saveWidgetData<bool>('task_${i}_visible', t != null);
    }

    for (var i = 0; i < 7; i++) {
      final d = i < snapshot.weekDays.length ? snapshot.weekDays[i] : null;
      await HomeWidget.saveWidgetData<String>('day_${i}_key', d?.dateKey ?? '');
      await HomeWidget.saveWidgetData<String>(
        'day_${i}_label',
        d?.weekdayLabel ?? '',
      );
      await HomeWidget.saveWidgetData<int>('day_${i}_num', d?.day ?? 0);
      await HomeWidget.saveWidgetData<bool>(
        'day_${i}_selected',
        d?.isSelected ?? false,
      );
      await HomeWidget.saveWidgetData<bool>(
        'day_${i}_today',
        d?.isToday ?? false,
      );
    }

    await HomeWidget.saveWidgetData<bool>('loggedIn', true);
    await HomeWidget.updateWidget(
      name: kOtterWidgetProviderName,
      androidName: kOtterWidgetAndroidName,
      qualifiedAndroidName: 'com.nbekdev.otter.OtterCalendarWidgetProvider',
    );
  }

  /// Removes task titles from the home widget after logout.
  static Future<void> clear() async {
    if (!supportsHomeWidget) return;
    try {
      await HomeWidget.setAppGroupId('group.com.nbekdev.otter');
    } catch (_) {}
    await HomeWidget.saveWidgetData<bool>('loggedIn', false);
    await HomeWidget.saveWidgetData<String>('tasksJson', '[]');
    await HomeWidget.saveWidgetData<String>('allTasksJson', '[]');
    for (var i = 0; i < 8; i++) {
      await HomeWidget.saveWidgetData<String>('task_${i}_id', '');
      await HomeWidget.saveWidgetData<String>('task_${i}_title', '');
      await HomeWidget.saveWidgetData<String>('task_${i}_label', '');
      await HomeWidget.saveWidgetData<bool>('task_${i}_completed', false);
      await HomeWidget.saveWidgetData<bool>('task_${i}_visible', false);
    }
    await HomeWidget.updateWidget(
      name: kOtterWidgetProviderName,
      androidName: kOtterWidgetAndroidName,
      qualifiedAndroidName: 'com.nbekdev.otter.OtterCalendarWidgetProvider',
    );
  }
}
