import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/otter_colors.dart';
import '../../core/theme/priority_colors.dart';
import '../../data/models/ui/ui_models.dart';
import 'widget_appearance.dart';
import 'widget_calendar_logic.dart';
import 'widget_snapshot.dart';

/// Resizable calendar+tasks panel (Windows / in-app / design reference).
/// Mirrors the client home-screen widget mockups.
class CalendarHomeWidgetPanel extends StatelessWidget {
  const CalendarHomeWidgetPanel({
    super.key,
    required this.snapshot,
    required this.onToday,
    required this.onPrevWeek,
    required this.onNextWeek,
    required this.onPickDate,
    required this.onAddTask,
    required this.onOpenTask,
    required this.onToggleComplete,
    required this.onRefresh,
    required this.onSettings,
    this.compact = false,
    this.refreshing = false,
    this.appearance,
  });

  final WidgetSnapshot snapshot;
  final VoidCallback onToday;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;
  final void Function(String dateKey) onPickDate;
  final VoidCallback onAddTask;
  final void Function(String taskId) onOpenTask;
  final void Function(String taskId) onToggleComplete;
  final VoidCallback onRefresh;
  final VoidCallback onSettings;
  final bool compact;
  final bool refreshing;
  final WidgetAppearance? appearance;

  @override
  Widget build(BuildContext context) {
    final isDark = appearance?.isDark ?? OtterColors.isDarkOf(context);
    final scale = appearance?.fontScale ?? 1;
    final opacity = ((appearance?.opacity ?? 100) / 100).clamp(0.3, 1.0).toDouble();
    final bg = isDark ? const Color(0xFF2A2D35) : Colors.white;
    final border = isDark ? OtterColors.darkBorder : OtterColors.grayMid;

    return Opacity(
      opacity: opacity,
      child: Material(
      color: bg,
      elevation: 0,
      borderRadius: BorderRadius.circular(20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border.withValues(alpha: 0.55)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              snapshot: snapshot,
              isDark: isDark,
              fontScale: scale,
              refreshing: refreshing,
              onToday: onToday,
              onPrevWeek: onPrevWeek,
              onNextWeek: onNextWeek,
              onAddTask: onAddTask,
              onRefresh: onRefresh,
              onSettings: onSettings,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: _WeekStrip(
                days: snapshot.weekDays,
                isDark: isDark,
                fontScale: scale,
                onPickDate: onPickDate,
              ),
            ),
            Expanded(
              child: snapshot.tasks.isEmpty
                  ? Center(
                      child: Text(
                        'Нет задач',
                        style: TextStyle(
                          color: OtterColors.muted(isDark),
                          fontSize: 14 * scale,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                      itemCount: snapshot.tasks.length,
                      itemBuilder: (context, i) {
                        final task = snapshot.tasks[i];
                        return _TaskRow(
                          task: task,
                          isDark: isDark,
                          fontScale: scale,
                          dense: compact,
                          onOpen: () => onOpenTask(task.id),
                          onToggle: () => onToggleComplete(task.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.snapshot,
    required this.isDark,
    required this.fontScale,
    required this.refreshing,
    required this.onToday,
    required this.onPrevWeek,
    required this.onNextWeek,
    required this.onAddTask,
    required this.onRefresh,
    required this.onSettings,
  });

  final WidgetSnapshot snapshot;
  final bool isDark;
  final double fontScale;
  final bool refreshing;
  final VoidCallback onToday;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;
  final VoidCallback onAddTask;
  final VoidCallback onRefresh;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final iconColor = OtterColors.muted(isDark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 2, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Сегодня',
            onPressed: onToday,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: _TodayBadge(day: snapshot.todayDay, isDark: isDark),
          ),
          IconButton(
            onPressed: onPrevWeek,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(LucideIcons.chevronLeft, size: 20, color: iconColor),
          ),
          Expanded(
            child: Text(
              snapshot.monthTitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16 * fontScale,
                fontWeight: FontWeight.w600,
                color: OtterColors.text(isDark),
              ),
            ),
          ),
          IconButton(
            onPressed: onNextWeek,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(LucideIcons.chevronRight, size: 20, color: iconColor),
          ),
          IconButton(
            tooltip: 'Новая задача',
            onPressed: onAddTask,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(LucideIcons.plus, size: 22, color: iconColor),
          ),
          IconButton(
            tooltip: 'Обновить',
            onPressed: refreshing ? null : onRefresh,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: refreshing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: iconColor,
                    ),
                  )
                : Icon(LucideIcons.refreshCw, size: 18, color: iconColor),
          ),
          IconButton(
            tooltip: 'Настройки',
            onPressed: onSettings,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(LucideIcons.settings, size: 18, color: iconColor),
          ),
        ],
      ),
    );
  }
}

class _TodayBadge extends StatelessWidget {
  const _TodayBadge({required this.day, required this.isDark});

  final int day;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? OtterColors.darkMuted : OtterColors.sberGray,
          width: 1.4,
        ),
      ),
      child: Text(
        '$day',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: OtterColors.text(isDark),
          height: 1,
        ),
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.days,
    required this.isDark,
    required this.fontScale,
    required this.onPickDate,
  });

  final List<WidgetDayCell> days;
  final bool isDark;
  final double fontScale;
  final void Function(String dateKey) onPickDate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final d in days)
          Expanded(
            child: InkWell(
              onTap: () => onPickDate(d.dateKey),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    Text(
                      d.weekdayLabel,
                      style: TextStyle(
                        fontSize: 11 * fontScale,
                        fontWeight: FontWeight.w500,
                        color: OtterColors.muted(isDark),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: d.isSelected
                            ? OtterColors.sberBlue
                            : Colors.transparent,
                      ),
                      child: Text(
                        '${d.day}',
                        style: TextStyle(
                          fontSize: 14 * fontScale,
                          fontWeight: FontWeight.w600,
                          color: d.isSelected
                              ? Colors.white
                              : d.isToday
                                  ? OtterColors.sberBlue
                                  : OtterColors.text(isDark),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.isDark,
    required this.fontScale,
    required this.onOpen,
    required this.onToggle,
    this.dense = false,
  });

  final WidgetTaskItem task;
  final bool isDark;
  final double fontScale;
  final VoidCallback onOpen;
  final VoidCallback onToggle;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final color = priorityColor(task.priority);
    final size = dense ? 16.0 : 18.0;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: dense ? 6 : 8),
        child: Row(
          children: [
            GestureDetector(
              onTap: onToggle,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: color, width: 2),
                  color: task.completed ? color : Colors.transparent,
                ),
                child: task.completed
                    ? const Icon(Icons.check, size: 12, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: (dense ? 13 : 14) * fontScale,
                        fontWeight: FontWeight.w500,
                        decoration: task.completed
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.completed
                            ? OtterColors.muted(isDark)
                            : OtterColors.text(isDark),
                      ),
                    ),
                  ),
                  if (task.hasRepeat) ...[
                    const SizedBox(width: 6),
                    Icon(
                      LucideIcons.repeat,
                      size: 12,
                      color: OtterColors.muted(isDark),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              task.dueLabel ?? '',
              style: TextStyle(
                fontSize: 12 * fontScale,
                color: OtterColors.muted(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Builds a live snapshot from app tasks for the panel.
WidgetSnapshot snapshotFromTasks({
  required DateTime selected,
  required Iterable<Task> tasks,
}) {
  return buildWidgetSnapshot(
    selected: selected,
    allTasks: tasks.toList(),
  );
}
