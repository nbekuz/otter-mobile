import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/otter_colors.dart';
import 'calendar_home_widget_panel.dart';
import 'home_widget_sync.dart';
import 'widget_appearance.dart';
import 'widget_calendar_logic.dart';
import 'widget_tasks.dart';

class WidgetSettingsScreen extends ConsumerStatefulWidget {
  const WidgetSettingsScreen({super.key});

  @override
  ConsumerState<WidgetSettingsScreen> createState() =>
      _WidgetSettingsScreenState();
}

class _WidgetSettingsScreenState extends ConsumerState<WidgetSettingsScreen> {
  WidgetAppearance _appearance = const WidgetAppearance();
  DateTime _selected = DateTime.now();
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final appearance = await WidgetAppearanceStore.load();
    final key = await HomeWidgetSync.loadSelectedDateKey();
    if (!mounted) return;
    setState(() {
      _appearance = appearance;
      _selected = parseDateKey(key);
      _ready = true;
    });
  }

  Future<void> _update(WidgetAppearance next) async {
    setState(() => _appearance = next);
    await WidgetAppearanceStore.save(next);
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/app');
    }
  }

  Future<void> _pickTheme() async {
    final picked = await showModalBottomSheet<WidgetThemeMode>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Тёмная'),
              onTap: () => Navigator.pop(ctx, WidgetThemeMode.dark),
            ),
            ListTile(
              title: const Text('Светлая'),
              onTap: () => Navigator.pop(ctx, WidgetThemeMode.light),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await _update(_appearance.copyWith(theme: picked));
  }

  Future<void> _pickFontSize() async {
    final picked = await showModalBottomSheet<WidgetFontSize>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final size in WidgetFontSize.values)
              ListTile(
                title: Text(switch (size) {
                  WidgetFontSize.small => 'Маленький',
                  WidgetFontSize.medium => 'Средний',
                  WidgetFontSize.large => 'Большой',
                }),
                onTap: () => Navigator.pop(ctx, size),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await _update(_appearance.copyWith(fontSize: picked));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = OtterColors.isDarkOf(context);
    final tasks = flattenTasks(ref.watch(tasksStateProvider));
    final snapshot = buildWidgetSnapshot(
      selected: _selected,
      allTasks: tasks,
      maxTasks: 100,
      showCompleted: _appearance.showCompleted,
    );

    return Scaffold(
      backgroundColor: OtterColors.pageBg(isDark),
      appBar: AppBar(
        backgroundColor: OtterColors.pageBg(isDark),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _close,
        ),
        title: const Text('Настройка виджетов'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _close,
          ),
        ],
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Container(
                  height: 300,
                  decoration: BoxDecoration(
                    color: const Color(0xFF8ECAE6),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: CalendarHomeWidgetPanel(
                    snapshot: snapshot,
                    appearance: _appearance,
                    onToday: () {},
                    onPrevWeek: () {},
                    onNextWeek: () {},
                    onPickDate: (_) {},
                    onAddTask: () {},
                    onOpenTask: (_) {},
                    onToggleComplete: (_) {},
                    onRefresh: () {},
                    onSettings: () {},
                  ),
                ),
                const SizedBox(height: 16),
                _SettingsCard(
                  children: [
                    _ValueRow(
                      title: 'Тема',
                      value: _appearance.themeLabel,
                      onTap: _pickTheme,
                    ),
                    _ValueRow(
                      title: 'Размер шрифта',
                      value: _appearance.fontSizeLabel,
                      onTap: _pickFontSize,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          const Expanded(child: Text('Прозрачность')),
                          Expanded(
                            flex: 2,
                            child: Slider(
                              min: 30,
                              max: 100,
                              divisions: 70,
                              value: _appearance.opacity.toDouble(),
                              onChanged: (value) {
                                setState(() {
                                  _appearance = _appearance.copyWith(
                                    opacity: value.round(),
                                  );
                                });
                              },
                              onChangeEnd: (value) {
                                _update(
                                  _appearance.copyWith(opacity: value.round()),
                                );
                              },
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text(
                              '${_appearance.opacity}%',
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _SettingsCard(
                  children: [
                    SwitchListTile.adaptive(
                      title: const Text('Показать выполненные'),
                      value: _appearance.showCompleted,
                      onChanged: (value) {
                        _update(_appearance.copyWith(showCompleted: value));
                      },
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final isDark = OtterColors.isDarkOf(context);
    return Material(
      color: OtterColors.surface(isDark),
      borderRadius: BorderRadius.circular(16),
      child: Column(children: children),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.title,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = OtterColors.muted(OtterColors.isDarkOf(context));
    return ListTile(
      title: Text(title),
      subtitle: Text(value, style: TextStyle(color: muted)),
      onTap: onTap,
    );
  }
}
