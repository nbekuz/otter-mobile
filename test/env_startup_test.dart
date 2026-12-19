import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_mobile/core/config/env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Env getters use defaults when dotenv is not initialized', () {
    dotenv.clean();
    expect(dotenv.isInitialized, isFalse);
    expect(Env.apiBaseUrl, 'https://admin.ottertime.ru/api/v1/');
    expect(Env.rustoreConsoleAppId, '2063737170');
    expect(Env.firebaseAndroidApiKey, isNotEmpty);
    expect(Env.webAppBaseUrl, 'https://ottertime.ru');
    expect(Env.firebaseGoogleDesktopClientSecret, isEmpty);
  });

  test('Env.load initializes dotenv even when asset files are absent', () async {
    dotenv.clean();
    await Env.load();
    expect(dotenv.isInitialized, isTrue);
    expect(Env.apiBaseUrl, startsWith('https://'));
    expect(Env.rustoreConsoleAppId, isNotEmpty);
  });
}
