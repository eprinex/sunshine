import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:sunshine_life_hub/core/config/api_config.dart';
import 'auth_models.dart';

class AuthService {
  final String base;
  AuthService({String? baseUrl}) : base = baseUrl ?? ApiConfig.baseUrl;

  Uri _u(String p) => Uri.parse('$base$p');

  Future<AuthResult> register(String email, String password, {String? name}) async {
    try {
      final res = await http
          .post(
            _u('/auth/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password, 'name': name}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final m = jsonDecode(res.body) as Map<String, dynamic>;
        return AuthResult(AppUser.fromJson(m['user']), m['token'] as String);
      }
      throw Exception('register_failed:${res.statusCode}');
    } on TimeoutException {
      throw Exception('network_timeout');
    } catch (e) {
      throw Exception('network_error');
    }
  }

  Future<AuthResult> login(String email, String password) async {
    try {
      final res = await http
          .post(
            _u('/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final m = jsonDecode(res.body) as Map<String, dynamic>;
        return AuthResult(AppUser.fromJson(m['user']), m['token'] as String);
      }
      throw Exception('login_failed:${res.statusCode}');
    } on TimeoutException {
      throw Exception('network_timeout');
    } catch (e) {
      throw Exception('network_error');
    }
  }

  Future<AppUser> me(String token) async {
    try {
      final res = await http
          .get(_u('/auth/me'), headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final m = jsonDecode(res.body) as Map<String, dynamic>;
        return AppUser.fromJson(m['user']);
      }
      throw Exception('me_failed:${res.statusCode}');
    } on TimeoutException {
      throw Exception('network_timeout');
    } catch (e) {
      throw Exception('network_error');
    }
  }
}
