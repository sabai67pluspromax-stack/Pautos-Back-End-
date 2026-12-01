import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status, this.fields = const {}});

  final String message;
  final int? status;

  /// Field name -> first error message, for form errors (422).
  final Map<String, String> fields;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._() {
    _dio = Dio(
      BaseOptions(
        baseUrl: '$apiBase/api/v1',
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'Accept': 'application/json'},
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: _tokenKey);
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._();
  static const _tokenKey = 'auth_token';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  late final Dio _dio;

  Future<String?> readToken() => _storage.read(key: _tokenKey);
  Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);
  Future<void> clearToken() => _storage.delete(key: _tokenKey);

  Future<Map<String, dynamic>> get(String path) =>
      _send(() => _dio.get<dynamic>(path));

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? data}) =>
      _send(() => _dio.post<dynamic>(path, data: data));

  Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() call,
  ) async {
    try {
      final res = await call();
      final data = res.data;
      return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  ApiException _toApiException(DioException e) {
    final status = e.response?.statusCode;
    final body = e.response?.data;
    if (body is Map) {
      final fields = <String, String>{};
      final raw = body['fields'];
      if (raw is Map) {
        raw.forEach((key, value) {
          if (value is List && value.isNotEmpty) {
            fields[key.toString()] = value.first.toString();
          }
        });
      }
      return ApiException(
        (body['error'] ?? 'Something went wrong.').toString(),
        status: status,
        fields: fields,
      );
    }
    if (status == null) {
      return ApiException(
        "Can't reach the server. Is it running, and is the phone connected?",
      );
    }
    return ApiException('Something went wrong ($status).', status: status);
  }
}
