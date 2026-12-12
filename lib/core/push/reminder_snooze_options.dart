/// Quick snooze options for the reminder «Перенести» panel.
enum ReminderSnoozeKind { minutes, tomorrow, changeDate }

class ReminderSnoozeOption {
  const ReminderSnoozeOption({
    required this.id,
    required this.kind,
    required this.label,
    this.minutes,
  });

  final String id;
  final ReminderSnoozeKind kind;
  final String label;
  final int? minutes;
}

const reminderSnoozeMinuteOptions = <ReminderSnoozeOption>[
  ReminderSnoozeOption(
    id: 'm15',
    kind: ReminderSnoozeKind.minutes,
    label: '15 мин',
    minutes: 15,
  ),
  ReminderSnoozeOption(
    id: 'm30',
    kind: ReminderSnoozeKind.minutes,
    label: '30 мин',
    minutes: 30,
  ),
  ReminderSnoozeOption(
    id: 'h1',
    kind: ReminderSnoozeKind.minutes,
    label: '1 час',
    minutes: 60,
  ),
  ReminderSnoozeOption(
    id: 'h3',
    kind: ReminderSnoozeKind.minutes,
    label: '3 часа',
    minutes: 180,
  ),
];

const reminderSnoozeTomorrow = ReminderSnoozeOption(
  id: 'tomorrow',
  kind: ReminderSnoozeKind.tomorrow,
  label: 'Завтра',
);

const reminderSnoozeChangeDate = ReminderSnoozeOption(
  id: 'change-date',
  kind: ReminderSnoozeKind.changeDate,
  label: 'Изменить дату',
);

int minutesUntilTomorrowSameTime([DateTime? now]) {
  final n = now ?? DateTime.now();
  final target = DateTime(n.year, n.month, n.day + 1, n.hour, n.minute);
  final minutes = target.difference(n).inMinutes;
  if (minutes < 1) return 1;
  if (minutes > 1440) return 1440;
  return minutes;
}

String snoozeSuccessLabel(ReminderSnoozeOption option) {
  switch (option.id) {
    case 'm15':
      return 'Отложено на 15 мин';
    case 'm30':
      return 'Отложено на 30 мин';
    case 'h1':
      return 'Отложено на 1 час';
    case 'h3':
      return 'Отложено на 3 часа';
    case 'tomorrow':
      return 'Отложено на завтра';
    default:
      return 'Отложено';
  }
}
