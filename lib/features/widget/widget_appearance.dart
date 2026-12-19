import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum WidgetThemeMode { dark, light }

enum WidgetFontSize { small, medium, large }

class WidgetAppearance {
  const WidgetAppearance({
    this.theme = WidgetThemeMode.dark,
    this.fontSize = WidgetFontSize.medium,
    this.opacity = 90,
    this.showCompleted = true,
  });

  final WidgetThemeMode theme;
  final WidgetFontSize fontSize;
  final int opacity;
  final bool showCompleted;

  bool get isDark => theme == WidgetThemeMode.dark;

  String get themeLabel => isDark ? 'Тёмная' : 'Светлая';

  String get fontSizeLabel => switch (fontSize) {
        WidgetFontSize.small => 'Маленький',
        WidgetFontSize.medium => 'Средний',
        WidgetFontSize.large => 'Большой',
      };

  double get fontScale => switch (fontSize) {
        WidgetFontSize.small => 0.88,
        WidgetFontSize.medium => 1,
        WidgetFontSize.large => 1.18,
      };

  WidgetAppearance copyWith({
    WidgetThemeMode? theme,
    WidgetFontSize? fontSize,
    int? opacity,
    bool? showCompleted,
  }) {
    return WidgetAppearance(
      theme: theme ?? this.theme,
      fontSize: fontSize ?? this.fontSize,
      opacity: opacity ?? this.opacity,
      showCompleted: showCompleted ?? this.showCompleted,
    );
  }
}

class WidgetAppearanceStore {
  WidgetAppearanceStore._();

  static const _themeKey = 'otter.widget.theme';
  static const _fontKey = 'otter.widget.fontSize';
  static const _opacityKey = 'otter.widget.opacity';
  static const _completedKey = 'otter.widget.showCompleted';

  static Future<WidgetAppearance> load() async {
    final prefs = await SharedPreferences.getInstance();
    return WidgetAppearance(
      theme: prefs.getString(_themeKey) == 'light'
          ? WidgetThemeMode.light
          : WidgetThemeMode.dark,
      fontSize: switch (prefs.getString(_fontKey)) {
        'small' => WidgetFontSize.small,
        'large' => WidgetFontSize.large,
        _ => WidgetFontSize.medium,
      },
      opacity: (prefs.getInt(_opacityKey) ?? 90).clamp(30, 100),
      showCompleted: prefs.getBool(_completedKey) ?? true,
    );
  }

  static Future<void> save(WidgetAppearance appearance) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _themeKey,
      appearance.isDark ? 'dark' : 'light',
    );
    await prefs.setString(_fontKey, appearance.fontSize.name);
    await prefs.setInt(_opacityKey, appearance.opacity.clamp(30, 100));
    await prefs.setBool(_completedKey, appearance.showCompleted);
    await publish(appearance);
  }

  static Future<void> publish([WidgetAppearance? appearance]) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final value = appearance ?? await load();
    try {
      await HomeWidget.saveWidgetData<String>(
        'widgetTheme',
        value.isDark ? 'dark' : 'light',
      );
      await HomeWidget.saveWidgetData<String>(
        'widgetFontSize',
        value.fontSize.name,
      );
      await HomeWidget.saveWidgetData<int>('widgetOpacity', value.opacity);
      await HomeWidget.saveWidgetData<bool>(
        'widgetShowCompleted',
        value.showCompleted,
      );
      await HomeWidget.updateWidget(
        name: 'OtterCalendarWidgetProvider',
        androidName: 'OtterCalendarWidgetProvider',
        qualifiedAndroidName: 'com.nbekdev.otter.OtterCalendarWidgetProvider',
      );
    } catch (_) {}
  }
}
