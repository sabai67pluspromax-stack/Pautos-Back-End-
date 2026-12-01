import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Remembers light/dark between app launches. Dark is the default.
class ThemeController extends ChangeNotifier {
  static const _key = 'theme_mode';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  ThemeMode mode = ThemeMode.dark;

  Future<void> load() async {
    try {
      if (await _storage.read(key: _key) == 'light') mode = ThemeMode.light;
    } catch (_) {
      // Storage unavailable: just stay on dark.
    }
    notifyListeners();
  }

  Future<void> toggle(Brightness current) async {
    mode = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    try {
      await _storage.write(
        key: _key,
        value: mode == ThemeMode.light ? 'light' : 'dark',
      );
    } catch (_) {}
  }
}
