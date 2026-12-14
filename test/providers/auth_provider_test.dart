import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/app_user.dart';
import 'package:inventory_and_sales/providers/auth_provider.dart';
import 'package:inventory_and_sales/services/auth_service.dart';

class _FakeAuthService extends AuthService {
  int users = 1;
  AppUser? loginResult;
  ({AppUser user, DateTime expiresAt})? restoredSession;
  DateTime? restoredAt;
  DateTime? savedExpiry;
  int clearedSessions = 0;

  @override
  Future<int> userCount() async => users;

  @override
  Future<AppUser?> login(String username, String password) async => loginResult;

  @override
  Future<({AppUser user, DateTime expiresAt})?> restoreSession({
    required DateTime now,
  }) async {
    restoredAt = now;
    return restoredSession;
  }

  @override
  Future<void> saveSession(
    AppUser user, {
    required DateTime expiresAt,
  }) async {
    savedExpiry = expiresAt;
  }

  @override
  Future<void> clearSession() async {
    clearedSessions++;
  }
}

void main() {
  const user = AppUser(id: 'user-1', username: 'admin', role: 'admin');
  final now = DateTime(2026, 12, 15, 0, 0);

  test('login persists an expiry three days from the login time', () async {
    final service = _FakeAuthService()..loginResult = user;
    final provider = AuthProvider(service: service, clock: () => now);
    addTearDown(provider.dispose);

    await provider.login('admin', 'password');

    expect(provider.user, user);
    expect(
      service.savedExpiry,
      now.toUtc().add(const Duration(days: 3)),
    );
  });

  test('initialize restores a valid saved session without logging in again',
      () async {
    final expiresAt = now.toUtc().add(const Duration(days: 1));
    final service = _FakeAuthService()
      ..restoredSession = (user: user, expiresAt: expiresAt);
    final provider = AuthProvider(service: service, clock: () => now);
    addTearDown(provider.dispose);

    await provider.initialize();

    expect(provider.user, user);
    expect(service.restoredAt, now.toUtc());
  });

  test('initialize leaves the user signed out without a saved session',
      () async {
    final service = _FakeAuthService();
    final provider = AuthProvider(service: service, clock: () => now);
    addTearDown(provider.dispose);

    await provider.initialize();

    expect(provider.user, isNull);
    expect(provider.isReady, isTrue);
    expect(service.restoredAt, now.toUtc());
  });

  test('logout clears the saved session', () async {
    final service = _FakeAuthService()..loginResult = user;
    final provider = AuthProvider(service: service, clock: () => now);
    addTearDown(provider.dispose);
    await provider.login('admin', 'password');

    await provider.logout();

    expect(provider.user, isNull);
    expect(service.clearedSessions, 2);
  });
}
