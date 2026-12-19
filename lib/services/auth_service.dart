import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/app_user.dart';
import 'db_helper.dart';

class AuthService {
  static const _iterations = 60000;
  static const sessionDuration = Duration(days: 3);
  static const _sessionFileName = 'auth_session.json';
  static const _legacySessionSettingKey = 'auth_session';
  final _uuid = const Uuid();

  String _hash(String password, String salt) {
    final hmac = Hmac(sha256, utf8.encode(salt));
    var digest = Uint8List.fromList(utf8.encode('$salt:$password'));
    for (var i = 0; i < _iterations; i++) {
      digest = Uint8List.fromList(hmac.convert(digest).bytes);
    }
    return base64Encode(digest);
  }

  Future<int> userCount() async {
    final db = await DBHelper.instance.database;
    return Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM users')) ??
        0;
  }

  Future<void> createUser(
      {required String username,
      required String password,
      required String role}) async {
    final normalized = username.trim();
    if (normalized.length < 3) {
      throw Exception('Nama pengguna minimal 3 karakter');
    }
    if (password.length < 6) throw Exception('Kata sandi minimal 6 karakter');
    if (role != 'admin' && role != 'cashier') {
      throw Exception('Peran pengguna tidak valid');
    }
    final salt = _uuid.v4();
    final db = await DBHelper.instance.database;
    await db.insert('users', {
      'id': _uuid.v4(),
      'username': normalized,
      'password_salt': salt,
      'password_hash': _hash(password, salt),
      'role': role,
    });
  }

  Future<AppUser?> login(String username, String password) async {
    final db = await DBHelper.instance.database;
    final rows = await db.query('users',
        where: 'LOWER(username) = LOWER(?)',
        whereArgs: [username.trim()],
        limit: 1);
    if (rows.isEmpty) return null;
    final row = rows.first;
    final actual = _hash(password, row['password_salt']! as String);
    if (actual != row['password_hash']) return null;
    return AppUser.fromMap(row);
  }

  Future<({AppUser user, DateTime expiresAt})?> restoreSession({
    required DateTime now,
  }) async {
    final file = await _sessionFile();
    final hasFileSession = await file.exists();
    final stored = hasFileSession
        ? await file.readAsString(encoding: utf8)
        : await DBHelper.instance.getAppSetting(_legacySessionSettingKey);
    if (stored == null) {
      await DBHelper.instance.deleteAppSetting(_legacySessionSettingKey);
      return null;
    }

    Map<String, dynamic>? session;
    try {
      final decoded = jsonDecode(stored);
      if (decoded is Map<String, dynamic>) session = decoded;
    } on FormatException {
      await clearSession();
      return null;
    }

    final userId = session?['userId'];
    final expiryValue = session?['expiresAt'];
    final expiresAt =
        expiryValue is String ? DateTime.tryParse(expiryValue) : null;
    if (userId is! String ||
        userId.isEmpty ||
        expiresAt == null ||
        !expiresAt.isAfter(now.toUtc())) {
      await clearSession();
      return null;
    }

    final user = await _userById(userId);
    if (user == null) {
      await clearSession();
      return null;
    }
    if (!hasFileSession) {
      await saveSession(user, expiresAt: expiresAt);
    } else {
      await DBHelper.instance.deleteAppSetting(_legacySessionSettingKey);
    }
    return (user: user, expiresAt: expiresAt);
  }

  Future<void> saveSession(
    AppUser user, {
    required DateTime expiresAt,
  }) async {
    final file = await _sessionFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode({
        'userId': user.id,
        'expiresAt': expiresAt.toUtc().toIso8601String(),
      }),
      encoding: utf8,
      flush: true,
    );
    await DBHelper.instance.deleteAppSetting(_legacySessionSettingKey);
  }

  Future<void> clearSession() async {
    final file = await _sessionFile();
    if (await file.exists()) await file.delete();
    await DBHelper.instance.deleteAppSetting(_legacySessionSettingKey);
  }

  Future<File> _sessionFile() async {
    final directory = await getApplicationSupportDirectory();
    return File(path.join(directory.path, _sessionFileName));
  }

  Future<AppUser?> _userById(String id) async {
    final db = await DBHelper.instance.database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  Future<List<AppUser>> getCashiers() async {
    final db = await DBHelper.instance.database;
    final rows = await db.query('users',
        where: "role = 'cashier'", orderBy: 'username COLLATE NOCASE');
    return rows.map(AppUser.fromMap).toList();
  }
}
