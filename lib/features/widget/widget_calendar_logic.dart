import 'package:intl/intl.dart';

import '../../data/models/ui/ui_models.dart';
import 'widget_snapshot.dart';

DateTime parseDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return DateTime.now();
  return DateTime(
    int.tryParse(parts[0]) ?? DateTime.now().year,
    int.tryParse(parts[1]) ?? DateTime.now().month,
    int.tryParse(parts[2]) ?? DateTime.now().day,
  );
}

String formatDateKey(DateTime d) {
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$m-$day';
}

DateTime weekMondayOf(DateTime date) =>
    date.subtract(Duration(days: date.weekday - 1));

String monthTitleRu(DateTime date) => DateFormat('MMMM', 'ru').format(date);

List<WidgetDayCell> buildWeekDays(DateTime selected) {
  final start = weekMondayOf(selected);
  final today = DateTime.now();
  final selectedKey = formatDateKey(selected);
  return List.generate(7, (i) {
    final d = start.add(Duration(days: i));
    final key = formatDateKey(d);
    return WidgetDayCell(
      dateKey: key,
      day: d.day,
      weekdayLabel: widgetWeekdayLabels[i],
      isSelected: key == selectedKey,
      isToday:
          d.year == today.year && d.month == today.month && d.day == today.day,
    );
  });
}

List<Task> tasksForDate(List<Task> all, String dateKey) {
  final matched = all.where((t) => (t.dueDate ?? '') == dateKey).toList();
  matched.sort((a, b) {
    final at = a.dueTime ?? '';
    final bt = b.dueTime ?? '';
    if (at.isEmpty && bt.isEmpty) return a.title.compareTo(b.title);
    if (at.isEmpty) return 1;
    if (bt.isEmpty) return -1;
    return at.compareTo(bt);
  });
  return matched;
}

WidgetSnapshot buildWidgetSnapshot({
  required DateTime selected,
  required List<Task> allTasks,
  int maxTasks = 12,
  bool showCompleted = true,
}) {
  final key = formatDateKey(selected);
  final dayTasks = tasksForDate(allTasks, key)
      .where((task) => showCompleted || !task.completed)
      .take(maxTasks)
      .map((t) => WidgetTaskItem.fromTask(t, selectedDate: key))
      .toList();
  final now = DateTime.now();
  return WidgetSnapshot(
    selectedDate: key,
    monthTitle: monthTitleRu(selected),
    todayDay: now.day,
    weekDays: buildWeekDays(selected),
    tasks: dayTasks,
  );
}

DateTime shiftWeek(DateTime selected, int weeks) =>
    selected.add(Duration(days: 7 * weeks));
