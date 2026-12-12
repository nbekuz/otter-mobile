import 'dart:convert';

import '../../data/models/ui/ui_models.dart';

class WidgetTaskItem {
  const WidgetTaskItem({
    required this.id,
    required this.title,
    required this.completed,
    required this.priority,
    this.dueTime,
    this.dueLabel,
    this.hasRepeat = false,
  });

  final String id;
  final String title;
  final bool completed;
  final Priority priority;
  final String? dueTime;
  final String? dueLabel;
  final bool hasRepeat;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'completed': completed,
        'priority': priority.name,
        'dueTime': dueTime,
        'dueLabel': dueLabel,
        'hasRepeat': hasRepeat,
      };

  factory WidgetTaskItem.fromJson(Map<String, dynamic> json) {
    final p = json['priority']?.toString() ?? 'none';
    return WidgetTaskItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      completed: json['completed'] == true,
      priority: Priority.values.firstWhere(
        (e) => e.name == p,
        orElse: () => Priority.none,
      ),
      dueTime: json['dueTime'] as String?,
      dueLabel: json['dueLabel'] as String?,
      hasRepeat: json['hasRepeat'] == true,
    );
  }

  factory WidgetTaskItem.fromTask(Task task, {required String selectedDate}) {
    final hasTime = (task.dueTime?.trim().isNotEmpty ?? false);
    final isToday = selectedDate == _todayKey();
    String? label;
    if (hasTime) {
      label = task.dueTime;
    } else if (isToday) {
      label = 'Сегодня';
    } else {
      label = task.dueDate;
    }
    return WidgetTaskItem(
      id: task.id,
      title: task.title,
      completed: task.completed,
      priority: task.priority,
      dueTime: hasTime ? task.dueTime : null,
      dueLabel: label,
      hasRepeat: task.repeat != RepeatType.none,
    );
  }
}

class WidgetDayCell {
  const WidgetDayCell({
    required this.dateKey,
    required this.day,
    required this.weekdayLabel,
    required this.isSelected,
    required this.isToday,
  });

  final String dateKey;
  final int day;
  final String weekdayLabel;
  final bool isSelected;
  final bool isToday;

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'day': day,
        'weekdayLabel': weekdayLabel,
        'isSelected': isSelected,
        'isToday': isToday,
      };

  factory WidgetDayCell.fromJson(Map<String, dynamic> json) => WidgetDayCell(
        dateKey: json['dateKey']?.toString() ?? '',
        day: (json['day'] as num?)?.toInt() ?? 1,
        weekdayLabel: json['weekdayLabel']?.toString() ?? '',
        isSelected: json['isSelected'] == true,
        isToday: json['isToday'] == true,
      );
}

class WidgetSnapshot {
  const WidgetSnapshot({
    required this.selectedDate,
    required this.monthTitle,
    required this.todayDay,
    required this.weekDays,
    required this.tasks,
  });

  final String selectedDate;
  final String monthTitle;
  final int todayDay;
  final List<WidgetDayCell> weekDays;
  final List<WidgetTaskItem> tasks;

  Map<String, dynamic> toJson() => {
        'selectedDate': selectedDate,
        'monthTitle': monthTitle,
        'todayDay': todayDay,
        'weekDays': weekDays.map((e) => e.toJson()).toList(),
        'tasks': tasks.map((e) => e.toJson()).toList(),
      };

  String encode() => jsonEncode(toJson());

  factory WidgetSnapshot.fromJson(Map<String, dynamic> json) => WidgetSnapshot(
        selectedDate: json['selectedDate']?.toString() ?? _todayKey(),
        monthTitle: json['monthTitle']?.toString() ?? '',
        todayDay: (json['todayDay'] as num?)?.toInt() ?? DateTime.now().day,
        weekDays: (json['weekDays'] as List? ?? [])
            .whereType<Map>()
            .map((e) => WidgetDayCell.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        tasks: (json['tasks'] as List? ?? [])
            .whereType<Map>()
            .map((e) => WidgetTaskItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  factory WidgetSnapshot.decode(String raw) =>
      WidgetSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

String _todayKey() {
  final n = DateTime.now();
  final m = n.month.toString().padLeft(2, '0');
  final d = n.day.toString().padLeft(2, '0');
  return '${n.year}-$m-$d';
}

const widgetWeekdayLabels = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];
