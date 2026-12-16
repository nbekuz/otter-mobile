import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:otter_mobile/data/models/ui/ui_models.dart';
import 'package:otter_mobile/features/widget/widget_calendar_logic.dart';
import 'package:otter_mobile/features/widget/widget_snapshot.dart';

Task _task({
  required String id,
  required String title,
  String? dueDate,
  String? dueTime,
  Priority priority = Priority.none,
  RepeatType repeat = RepeatType.none,
  bool completed = false,
}) {
  return Task(
    id: id,
    title: title,
    dueDate: dueDate,
    dueTime: dueTime,
    priority: priority,
    repeat: repeat,
    completed: completed,
    createdAt: '2026-12-16T00:00:00Z',
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
  });

  test('week strip starts on Monday and marks selected/today', () {
    final selected = DateTime(2026, 12, 16); // Wednesday
    final days = buildWeekDays(selected);
    expect(days.map((d) => d.weekdayLabel).toList(), [
      'пн',
      'вт',
      'ср',
      'чт',
      'пт',
      'сб',
      'вс',
    ]);
    expect(days.first.dateKey, '2026-12-14');
    expect(days.last.dateKey, '2026-12-20');
    expect(days.where((d) => d.isSelected).single.dateKey, '2026-12-16');
  });

  test('shiftWeek moves selected date by 7 days', () {
    final next = shiftWeek(DateTime(2026, 12, 16), 1);
    expect(formatDateKey(next), '2026-12-23');
    final prev = shiftWeek(DateTime(2026, 12, 16), -1);
    expect(formatDateKey(prev), '2026-12-09');
  });

  test('tasks for selected date keep time, repeat and priority', () {
    final tasks = [
      _task(
        id: '1',
        title: 'Позже',
        dueDate: '2026-12-16',
        dueTime: '11:20',
        priority: Priority.low,
      ),
      _task(
        id: '2',
        title: 'Раньше',
        dueDate: '2026-12-16',
        dueTime: '10:00',
        priority: Priority.high,
        repeat: RepeatType.daily,
      ),
      _task(
        id: '3',
        title: 'Другой день',
        dueDate: '2026-12-17',
        dueTime: '09:00',
      ),
      _task(
        id: '4',
        title: 'Без времени',
        dueDate: '2026-12-16',
      ),
    ];

    final snapshot = buildWidgetSnapshot(
      selected: DateTime(2026, 12, 16),
      allTasks: tasks,
    );

    expect(snapshot.tasks.map((t) => t.id).toList(), ['2', '1', '4']);
    expect(snapshot.tasks[0].dueLabel, '10:00');
    expect(snapshot.tasks[0].hasRepeat, isTrue);
    expect(snapshot.tasks[0].priority, Priority.high);
    expect(snapshot.tasks[2].dueLabel, isNotEmpty);
  });

  test('month title is Russian', () {
    expect(monthTitleRu(DateTime(2026, 12, 5)).toLowerCase(), contains('декабр'));
  });
}
