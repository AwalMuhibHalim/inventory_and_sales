import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthService? service, DateTime Function()? clock})
      : _service = service ?? AuthService(),
        _clock = clock ?? DateTime.now;

  final AuthService _service;
  final DateTime Function() _clock;
  Timer? _sessionTimer;
  AppUser? user;
  bool isReady = false;
  bool needsSetup = false;

  Future<void> initialize() async {
    needsSetup = await _service.userCount() == 0;
    if (needsSetup) {
      await _service.clearSession();
    } else {
      final session = await _service.restoreSession(now: _clock().toUtc());
      if (session != null) {
        user = session.user;
        _scheduleSessionExpiry(session.expiresAt);
      }
    }
    isReady = true;
    notifyListeners();
  }

  Future<void> login(String username, String password) async {
    final result = await _service.login(username, password);
    if (result == null) throw Exception('Nama pengguna atau kata sandi salah');
    final expiresAt = _clock().toUtc().add(AuthService.sessionDuration);
    await _service.clearSession();
    await _service.saveSession(
      result,
      expiresAt: expiresAt,
    );
    user = result;
    _scheduleSessionExpiry(expiresAt);
    notifyListeners();
  }

  Future<void> createFirstAdmin(String username, String password) async {
    if (!needsSetup || await _service.userCount() > 0) {
      throw Exception('Akun admin awal sudah dibuat');
    }
    await _service.createUser(
        username: username, password: password, role: 'admin');
    needsSetup = false;
    await login(username, password);
  }

  Future<void> createCashier(String username, String password) => _service
      .createUser(username: username, password: password, role: 'cashier');

  Future<List<AppUser>> get cashiers => _service.getCashiers();

  Future<void> logout() async {
    await _service.clearSession();
    _sessionTimer?.cancel();
    _sessionTimer = null;
    user = null;
    notifyListeners();
  }

  void _scheduleSessionExpiry(DateTime expiresAt) {
    _sessionTimer?.cancel();
    final remaining = expiresAt.difference(_clock().toUtc());
    _sessionTimer = Timer(remaining, () {
      _sessionTimer = null;
      user = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    super.dispose();
  }
}
