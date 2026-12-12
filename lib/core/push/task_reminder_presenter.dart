import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/models/ui/ui_models.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/task_reminder_sheet.dart';
import '../providers/providers.dart';
import '../routing/app_router.dart';
import 'reminder_snooze_options.dart';

bool _reminderSheetOpen = false;

String formatTaskReminderDueLabel(Task? task) {
  final dueDate = task?.dueDate;
  if (dueDate == null || dueDate.isEmpty) return 'Напоминание';

  DateTime? parsed;
  try {
    parsed = DateTime.parse(dueDate);
  } catch (_) {
    return task?.dueTime?.isNotEmpty == true
        ? dueDate
        : 'Напоминание';
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(parsed.year, parsed.month, parsed.day);
  final diff = day.difference(today).inDays;

  String dayPart;
  if (diff == 0) {
    dayPart = 'Сегодня';
  } else if (diff == 1) {
    dayPart = 'Завтра';
  } else if (diff == -1) {
    dayPart = 'Вчера';
  } else {
    dayPart = DateFormat('d MMM', 'ru').format(parsed);
  }

  final time = task?.dueTime?.trim();
  if (time != null && time.isNotEmpty) return '$dayPart, $time';
  return dayPart;
}

void _goEditTask(String taskId) {
  final ctx = appRootNavigatorKey.currentContext;
  if (ctx == null || !ctx.mounted) return;
  GoRouter.of(ctx).go(
    '/app/new-task?taskId=${Uri.encodeComponent(taskId)}&returnTo=/app',
  );
}

/// Shows the in-app reminder card (Перенести / Выполнено / Отмена).
void presentTaskReminderCard(
  WidgetRef ref, {
  required String taskId,
  required String title,
  String? body,
}) {
  if (taskId.isEmpty || _reminderSheetOpen) return;

  final nav = appRootNavigatorKey.currentState;
  final context = nav?.context;
  if (context == null || !context.mounted) return;

  final task = ref.read(tasksStateProvider.notifier).findTaskById(taskId);

  final dueFromTask = formatTaskReminderDueLabel(task);
  final payload = TaskReminderPayload(
    taskId: taskId,
    title: (task?.title.isNotEmpty == true ? task!.title : title).trim(),
    dueLabel: dueFromTask == 'Напоминание' && (body?.trim().isNotEmpty ?? false)
        ? body!.trim()
        : dueFromTask,
    priority: task?.priority ?? Priority.none,
  );

  final reminders = ref.read(remindersServiceProvider);
  final parsedId = int.tryParse(taskId);

  _reminderSheetOpen = true;
  // ignore: discarded_futures
  showTaskReminderSheet(
    context: context,
    payload: payload,
    onSnooze: (_, option) async {
      if (parsedId == null) return;
      try {
        final minutes = option.kind == ReminderSnoozeKind.minutes
            ? (option.minutes ?? 15)
            : minutesUntilTomorrowSameTime();
        await reminders.snooze(parsedId, minutes: minutes);
        if (context.mounted) {
          showAppToast(
            context,
            snoozeSuccessLabel(option),
            type: AppToastType.success,
          );
        }
      } catch (_) {
        if (context.mounted) {
          showAppToast(context, 'Не удалось перенести');
        }
        rethrow;
      }
    },
    onChangeDate: (_) async {
      Future.microtask(() => _goEditTask(taskId));
    },
    onComplete: (_) async {
      try {
        if (parsedId != null) {
          try {
            await reminders.complete(parsedId);
          } catch (_) {
            final existing = task;
            if (existing != null && !existing.completed) {
              await ref
                  .read(tasksStateProvider.notifier)
                  .completeTask(existing);
            }
          }
        }
        await ref.read(tasksStateProvider.notifier).loadGrouped();
        if (context.mounted) {
          showAppToast(
            context,
            'Задача выполнена',
            type: AppToastType.success,
          );
        }
      } catch (_) {
        if (context.mounted) {
          showAppToast(context, 'Не удалось завершить');
        }
        rethrow;
      }
    },
    onCancel: (_) async {
      if (parsedId != null) {
        try {
          await reminders.ack(parsedId);
        } catch (_) {}
      }
    },
  ).whenComplete(() {
    _reminderSheetOpen = false;
  });
}
