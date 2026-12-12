import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/otter_colors.dart';
import '../../shared/widgets/app_toast.dart';

/// Widget «Настройки» sheet — theme, notifications, open full settings.
Future<void> showWidgetSettingsSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _WidgetSettingsSheet(),
  );
}

class _WidgetSettingsSheet extends ConsumerWidget {
  const _WidgetSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final isDark = settings.theme == 'dark';
    final bg = OtterColors.surface(isDark);
    final text = OtterColors.text(isDark);
    final muted = OtterColors.muted(isDark);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Text(
                    'Настройки виджета',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: text,
                    ),
                  ),
                ),
                SwitchListTile.adaptive(
                  value: isDark,
                  onChanged: (v) async {
                    await ref.read(appSettingsProvider.notifier).update(
                          settings.copyWith(theme: v ? 'dark' : 'light'),
                        );
                  },
                  title: Text('Тёмная тема', style: TextStyle(color: text)),
                  subtitle: Text(
                    isDark ? 'Включена' : 'Выключена',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  secondary: Icon(LucideIcons.moon, color: muted),
                ),
                SwitchListTile.adaptive(
                  value: settings.notifications,
                  onChanged: (v) async {
                    await ref.read(appSettingsProvider.notifier).update(
                          settings.copyWith(notifications: v),
                        );
                    if (context.mounted) {
                      showAppToast(
                        context,
                        v ? 'Уведомления включены' : 'Уведомления выключены',
                        type: AppToastType.success,
                      );
                    }
                  },
                  title: Text('Уведомления', style: TextStyle(color: text)),
                  subtitle: Text(
                    'Напоминания о задачах',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  secondary: Icon(LucideIcons.bell, color: muted),
                ),
                ListTile(
                  leading: Icon(LucideIcons.settings, color: muted),
                  title: Text(
                    'Настройки приложения',
                    style: TextStyle(color: text),
                  ),
                  trailing: Icon(LucideIcons.chevronRight, color: muted, size: 18),
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/app/settings');
                  },
                ),
                ListTile(
                  leading: Icon(LucideIcons.user, color: muted),
                  title: Text('Профиль', style: TextStyle(color: text)),
                  trailing: Icon(LucideIcons.chevronRight, color: muted, size: 18),
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/app/profile');
                  },
                ),
                ListTile(
                  leading: Icon(LucideIcons.calendar, color: muted),
                  title: Text(
                    'Открыть календарь',
                    style: TextStyle(color: text),
                  ),
                  trailing: Icon(LucideIcons.chevronRight, color: muted, size: 18),
                  onTap: () {
                    Navigator.of(context).pop();
                    context.go('/app/calendar');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
