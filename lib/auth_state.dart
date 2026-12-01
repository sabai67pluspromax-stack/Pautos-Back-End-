import 'package:flutter/foundation.dart';

import 'api.dart';

class AppUser {
  AppUser(this.json);

  final Map<String, dynamic> json;

  String get role => (json['role'] ?? '') as String;
  String get fullName => (json['full_name'] ?? '') as String;
  String get email => (json['email'] ?? '') as String;
  bool get isRider => role == 'rider';
  Map<String, dynamic>? get rider => json['rider'] as Map<String, dynamic>?;
}

class AuthState extends ChangeNotifier {
  final ApiClient _api = ApiClient.instance;

  AppUser? user;
  bool starting = true;

  /// Runs once when the app opens: if a saved token still works, we are logged in.
  Future<void> init() async {
    final token = await _api.readToken();
    if (token != null) {
      try {
        final res = await _api.get('/me');
        user = AppUser(Map<String, dynamic>.from(res['user'] as Map));
      } on ApiException catch (e) {
        if (e.status == 401) await _api.clearToken(); // expired or revoked
      }
    }
    starting = false;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await _api.post('/auth/login', data: {
      'email': email,
      'password': password,
      'device': 'android',
    });
    await _accept(res);
  }

  Future<void> register(Map<String, dynamic> data) async {
    final res = await _api.post('/auth/register', data: {
      ...data,
      'device': 'android',
    });
    await _accept(res);
  }

  Future<void> _accept(Map<String, dynamic> res) async {
    await _api.saveToken(res['token'] as String);
    user = AppUser(Map<String, dynamic>.from(res['user'] as Map));
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await _api.post('/auth/logout');
    } on ApiException catch (_) {
      // Even if the server can't be reached, log out on this phone.
    }
    await _api.clearToken();
    user = null;
    notifyListeners();
  }
}
