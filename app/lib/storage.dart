import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Key/value storage. Secrets (token, remembered credentials) go to the
/// platform keystore on mobile; on the web they live in localStorage, the same
/// place the previous React client kept them.
class Store {
  Store._(this._prefs);
  final SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  static Future<Store> open() async =>
      Store._(await SharedPreferences.getInstance());

  String? get(String key) => _prefs.getString(key);
  Future<void> set(String key, String? value) async {
    if (value == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, value);
    }
  }

  Future<String?> getSecret(String key) async =>
      kIsWeb ? _prefs.getString(key) : _secure.read(key: key);

  Future<void> setSecret(String key, String? value) async {
    if (kIsWeb) return set(key, value);
    if (value == null) {
      await _secure.delete(key: key);
    } else {
      await _secure.write(key: key, value: value);
    }
  }
}
