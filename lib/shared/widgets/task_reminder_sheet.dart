import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/push/reminder_snooze_options.dart';
import '../../core/theme/otter_colors.dart';
import '../../data/models/ui/ui_models.dart';

class TaskReminderPayload {
  const TaskReminderPayload({
    required this.taskId,
    required this.title,
    this.dueLabel,
    this.priority = Priority.none,
  });

  final String taskId;
  final String title;
  final String? dueLabel;
  final Priority priority;
}

typedef TaskReminderAction = Future<void> Function(TaskReminderPayload payload);
typedef TaskReminderSnoozeAction = Future<void> Function(
  TaskReminderPayload payload,
  ReminderSnoozeOption option,
);
typedef TaskReminderChangeDateAction = Future<void> Function(
  TaskReminderPayload payload,
);

/// In-app reminder card (web / Windows / Android foreground).
/// Перенести opens an «Отсрочка» panel with quick intervals.
Future<void> showTaskReminderSheet({
  required BuildContext context,
  required TaskReminderPayload payload,
  required TaskReminderSnoozeAction onSnooze,
  required TaskReminderChangeDateAction onChangeDate,
  required TaskReminderAction onComplete,
  required TaskReminderAction onCancel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (ctx) {
      return _TaskReminderSheet(
        payload: payload,
        onSnooze: onSnooze,
        onChangeDate: onChangeDate,
        onComplete: onComplete,
        onCancel: onCancel,
      );
    },
  );
}

class _TaskReminderSheet extends StatefulWidget {
  const _TaskReminderSheet({
    required this.payload,
    required this.onSnooze,
    required this.onChangeDate,
    required this.onComplete,
    required this.onCancel,
  });

  final TaskReminderPayload payload;
  final TaskReminderSnoozeAction onSnooze;
  final TaskReminderChangeDateAction onChangeDate;
  final TaskReminderAction onComplete;
  final TaskReminderAction onCancel;

  @override
  State<_TaskReminderSheet> createState() => _TaskReminderSheetState();
}

class _TaskReminderSheetState extends State<_TaskReminderSheet> {
  bool _busy = false;
  bool _snoozePanel = false;

  Future<void> _run(Future<void> Function() action, {bool pop = true}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (pop && mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  Color _priorityColor(Priority p) => switch (p) {
        Priority.high => OtterColors.priorityHigh,
        Priority.medium => OtterColors.priorityMedium,
        Priority.low => OtterColors.priorityLow,
        Priority.none => OtterColors.sberGray,
      };

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final wide = MediaQuery.sizeOf(context).width >= 720;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 420 : double.infinity),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottom),
          child: Material(
            color: Colors.white,
            elevation: 12,
            shadowColor: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(20),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _snoozePanel ? _buildSnoozePanel() : _buildMainPanel(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMainPanel() {
    final due = (widget.payload.dueLabel ?? '').trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
          child: Row(
            children: [
              Icon(
                LucideIcons.flag,
                size: 16,
                color: _priorityColor(widget.payload.priority),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  due.isEmpty ? 'Напоминание' : due,
                  style: const TextStyle(
                    color: OtterColors.sberBlue,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _busy
                    ? null
                    : () => _run(() => widget.onCancel(widget.payload)),
                icon: const Icon(LucideIcons.x, size: 18),
                color: OtterColors.sberGray,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Text(
            widget.payload.title,
            style: const TextStyle(
              color: OtterColors.sberBlack,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ),
        const Divider(height: 1, color: OtterColors.grayMid),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: _ActionButton(
                  label: 'Перенести',
                  emphasized: false,
                  enabled: !_busy,
                  onTap: () => setState(() => _snoozePanel = true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  label: 'Выполнено',
                  emphasized: true,
                  enabled: !_busy,
                  onTap: () => _run(() => widget.onComplete(widget.payload)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  label: 'Отмена',
                  emphasized: false,
                  enabled: !_busy,
                  onTap: () => _run(() => widget.onCancel(widget.payload)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSnoozePanel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Row(
            children: [
              IconButton(
                onPressed: _busy
                    ? null
                    : () => setState(() => _snoozePanel = false),
                icon: const Icon(LucideIcons.arrowLeft, size: 18),
                color: OtterColors.sberGray,
              ),
              const Expanded(
                child: Text(
                  'Отсрочка',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: OtterColors.sberBlack,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              for (final opt in reminderSnoozeMinuteOptions) ...[
                Expanded(
                  child: _SnoozeChip(
                    label: opt.label,
                    icon: LucideIcons.history,
                    enabled: !_busy,
                    onTap: () => _run(
                      () => widget.onSnooze(widget.payload, opt),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: _SnoozeChip(
                  label: reminderSnoozeTomorrow.label,
                  icon: LucideIcons.sunrise,
                  enabled: !_busy,
                  onTap: () => _run(
                    () => widget.onSnooze(
                      widget.payload,
                      reminderSnoozeTomorrow,
                    ),
                  ),
                ),
              ),
              const Expanded(child: SizedBox.shrink()),
              const Expanded(child: SizedBox.shrink()),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ),
        const Divider(height: 1, color: OtterColors.grayMid),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: TextButton(
            onPressed: _busy
                ? null
                : () => _run(
                      () => widget.onChangeDate(widget.payload),
                    ),
            child: const Text(
              'Изменить дату',
              style: TextStyle(
                color: OtterColors.sberBlue,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SnoozeChip extends StatelessWidget {
  const _SnoozeChip({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: OtterColors.sberBlueLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: OtterColors.sberBlue),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: OtterColors.sberBlack,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.emphasized,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool emphasized;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: emphasized
          ? const Color(0xFFE8F1FF)
          : OtterColors.grayLight,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: emphasized ? FontWeight.w600 : FontWeight.w500,
              color: emphasized ? OtterColors.sberBlue : OtterColors.sberGray,
            ),
          ),
        ),
      ),
    );
  }
}
