import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _service = AuthService();
  AppUser? user;
  bool isReady = false;
  bool needsSetup = false;

  Future<void> initialize() async {
    needsSetup = await _service.userCount() == 0;
    isReady = true;
    notifyListeners();
  }

  Future<void> login(String username, String password) async {
    final result = await _service.login(username, password);
    if (result == null) throw Exception('Nama pengguna atau kata sandi salah');
    user = result;
    notifyListeners();
  }

  Future<void> createFirstAdmin(String username, String password) async {
    if (!needsSetup || await _service.userCount() > 0) {
      throw Exception('Akun admin awal sudah dibuat');
    }
    await _service.createUser(username: username, password: password, role: 'admin');
    needsSetup = false;
    await login(username, password);
  }

  Future<void> createCashier(String username, String password) =>
      _service.createUser(username: username, password: password, role: 'cashier');

  Future<List<AppUser>> get cashiers => _service.getCashiers();

  void logout() {
    user = null;
    notifyListeners();
  }
}
