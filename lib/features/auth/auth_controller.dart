import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_models.dart';
import 'auth_service.dart';

class AuthState {
  final AppUser? user;
  final String? token;
  final bool loading;
  final String? error;
  const AuthState({this.user, this.token, this.loading = false, this.error});
  bool get isAuthenticated => user != null && token != null;
  AuthState copyWith({AppUser? user, Object? token = _u, bool? loading, Object? error = _u}) => AuthState(
        user: user ?? this.user,
        token: token == _u ? this.token : token as String?,
        loading: loading ?? this.loading,
        error: error == _u ? this.error : error as String?,
      );
}

const _u = Object();

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  static const _kTokenKey = 'auth_token';
  late final AuthService _api;

  @override
  AuthState build() {
    _api = AuthService();
    // initial state
    state = const AuthState(loading: true);
    // async load
    unawaited(_restore());
    return state;
  }

  Future<void> _restore() async {
    final sp = await SharedPreferences.getInstance();
    final token = sp.getString(_kTokenKey);
    if (token == null) {
      state = state.copyWith(loading: false, token: null, user: null);
      return;
    }
    try {
      final user = await _api.me(token);
      state = state.copyWith(loading: false, token: token, user: user, error: null);
    } catch (e) {
      state = state.copyWith(loading: false, token: null, user: null, error: 'session_expired');
      await sp.remove(_kTokenKey);
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await _api.login(email, password);
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_kTokenKey, res.token);
      state = state.copyWith(user: res.user, token: res.token, loading: false, error: null);
      return true;
    } catch (e) {
      final msg = e.toString().contains('network_timeout')
          ? 'network_timeout'
          : e.toString().contains('network_error')
              ? 'network_error'
              : 'login_failed';
      state = state.copyWith(loading: false, error: msg);
      return false;
    }
  }

  Future<bool> register(String email, String password, {String? name}) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final res = await _api.register(email, password, name: name);
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_kTokenKey, res.token);
      state = state.copyWith(user: res.user, token: res.token, loading: false, error: null);
      return true;
    } catch (e) {
      final msg = e.toString().contains('network_timeout')
          ? 'network_timeout'
          : e.toString().contains('network_error')
              ? 'network_error'
              : 'register_failed';
      state = state.copyWith(loading: false, error: msg);
      return false;
    }
  }

  Future<void> logout() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kTokenKey);
    state = state.copyWith(user: null, token: null);
  }
}
