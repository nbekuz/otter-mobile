import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/billing/billing_logger.dart';
import 'core/billing/premium_billing.dart';
import 'core/config/env.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/platform/windows_title_bar.dart';
import 'core/providers/providers.dart';
import 'core/storage/token_storage.dart';
import 'core/push/push_notifications.dart';
import 'data/services/rustore_billing_service.dart';
import 'features/widget/widget_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Env.load();
  await initializeDateFormatting('ru', null);
  await registerOtterWidgetInteractivity();
  await TokenStorage().mirrorTokensForWidget();

  // Apply saved theme before first frame so Windows title bar + auth
  // scaffolds don't flash light when dark mode is on.
  var initialTheme = 'light';
  try {
    final prefs = await SharedPreferences.getInstance();
    initialTheme = prefs.getString('otter.settings.theme') ?? 'light';
  } catch (_) {}
  await syncWindowsTitleBarTheme(initialTheme == 'dark');

  try {
    // Never block the first frame forever on slow/VPN networks.
    await FirebaseBootstrap.init().timeout(const Duration(seconds: 8));
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e, st) {
    // Keep booting so email/password login still works. Google Sign-In uses
    // [FirebaseBootstrap.windowsConfigError] when env is incomplete.
    debugPrint('[FirebaseBootstrap] init failed: $e\n$st');
  }

  // RuStore SDK can hang before runApp on devices without RuStore / with VPN.
  // Warm it up after the first frame; purchase path still lazy-inits via
  // [RuStoreBillingService._ensureReady].
  if (defaultTargetPlatform == TargetPlatform.android &&
      kAndroidBillingProvider == PremiumBillingProvider.rustore) {
    // ignore: discarded_futures
    Future<void>(() async {
      try {
        await RuStoreBillingService()
            .initialize()
            .timeout(const Duration(seconds: 12));
      } catch (e, st) {
        BillingLogger.error('Startup billing init failed', e, st);
      }
    });
  }

  runApp(
    ProviderScope(
      overrides: [
        themeModeProvider.overrideWith((ref) => initialTheme),
      ],
      child: const OtterApp(),
    ),
  );
}
