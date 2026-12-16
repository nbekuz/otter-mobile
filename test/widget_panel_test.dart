import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:otter_mobile/data/models/ui/ui_models.dart';
import 'package:otter_mobile/features/widget/calendar_home_widget_panel.dart';
import 'package:otter_mobile/features/widget/widget_calendar_logic.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
  });

  testWidgets('widget panel shows calendar controls and task row', (tester) async {
    var today = 0;
    var prev = 0;
    var next = 0;
    var add = 0;
    var refresh = 0;
    var settings = 0;
    String? opened;
    String? toggled;
    String? picked;

    final snapshot = buildWidgetSnapshot(
      selected: DateTime(2026, 12, 16),
      allTasks: [
        Task(
          id: 't1',
          title: 'Тест 6',
          dueDate: '2026-12-16',
          dueTime: '10:00',
          priority: Priority.high,
          completed: false,
          repeat: RepeatType.daily,
          createdAt: '2026-12-16T00:00:00Z',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 720,
            child: CalendarHomeWidgetPanel(
              snapshot: snapshot,
              onToday: () => today++,
              onPrevWeek: () => prev++,
              onNextWeek: () => next++,
              onPickDate: (key) => picked = key,
              onAddTask: () => add++,
              onOpenTask: (id) => opened = id,
              onToggleComplete: (id) => toggled = id,
              onRefresh: () => refresh++,
              onSettings: () => settings++,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Тест 6'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    expect(find.byTooltip('Сегодня'), findsOneWidget);
    expect(find.byTooltip('Новая задача'), findsOneWidget);
    expect(find.byTooltip('Обновить'), findsOneWidget);
    expect(find.byTooltip('Настройки'), findsOneWidget);
    expect(find.text('пн'), findsOneWidget);
    expect(find.text('вс'), findsOneWidget);

    final iconButtons = find.byType(IconButton);
    await tester.tap(find.byTooltip('Сегодня'));
    await tester.tap(iconButtons.at(1));
    await tester.tap(iconButtons.at(2));
    await tester.tap(find.byTooltip('Новая задача'));
    await tester.tap(find.byTooltip('Обновить'));
    await tester.tap(find.byTooltip('Настройки'));
    await tester.tap(find.text('17'));
    await tester.tap(find.text('Тест 6'));
    await tester.pump();

    expect(today, 1);
    expect(prev, 1);
    expect(next, 1);
    expect(add, 1);
    expect(refresh, 1);
    expect(settings, 1);
    expect(picked, '2026-12-17');
    expect(opened, 't1');
  });
}
