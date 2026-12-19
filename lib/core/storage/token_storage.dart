import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _accessKey = 'otter.access';
const _refreshKey = 'otter.refresh';
const _profileFirstNameKey = 'otter.auth.first-name';
const _profileLastNameKey = 'otter.auth.last-name';

class TokenStorage {
  TokenStorage({FlutterSecureStorage? secure})
    : _secure =
          secure ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  final FlutterSecureStorage _secure;

  Future<String?> getAccessToken() => _readToken(_accessKey);
  Future<String?> getRefreshToken() => _readToken(_refreshKey);

  Future<void> setTokens({
    required String access,
    required String refresh,
  }) async {
    await _secure.write(key: _accessKey, value: access);
    await _secure.write(key: _refreshKey, value: refresh);
    // Home-widget background isolates can stall on encrypted prefs, so keep a
    // private fallback copy for widget actions that must not open the app.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessKey, access);
    await prefs.setString(_refreshKey, refresh);
  }

  Future<void> clear() async {
    await _secure.delete(key: _accessKey);
    await _secure.delete(key: _refreshKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessKey);
    await prefs.remove(_refreshKey);
  }

  /// Copies the current session into private prefs so the home widget can act
  /// while the encrypted store is unavailable in a background isolate.
  Future<void> mirrorTokensForWidget() async {
    try {
      final access = await _secure
          .read(key: _accessKey)
          .timeout(const Duration(seconds: 2));
      final refresh = await _secure
          .read(key: _refreshKey)
          .timeout(const Duration(seconds: 2));
      final prefs = await SharedPreferences.getInstance();
      if (access != null && access.isNotEmpty) {
        await prefs.setString(_accessKey, access);
      }
      if (refresh != null && refresh.isNotEmpty) {
        await prefs.setString(_refreshKey, refresh);
      }
    } catch (_) {}
  }

  Future<String?> _readToken(String key) async {
    try {
      final secure = await _secure
          .read(key: key)
          .timeout(const Duration(seconds: 2));
      if (secure != null && secure.isNotEmpty) return secure;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  Future<void> saveProfileNames(String first, String last) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileFirstNameKey, first);
    await prefs.setString(_profileLastNameKey, last);
  }

  Future<({String first, String last})> getProfileNames() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      first: prefs.getString(_profileFirstNameKey) ?? '',
      last: prefs.getString(_profileLastNameKey) ?? '',
    );
  }

  Future<void> clearProfileNames() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileFirstNameKey);
    await prefs.remove(_profileLastNameKey);
  }
}
