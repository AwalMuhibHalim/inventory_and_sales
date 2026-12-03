import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/app_user.dart';
import 'db_helper.dart';

class AuthService {
  static const _iterations = 60000;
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
    return Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM users')) ?? 0;
  }

  Future<void> createUser({required String username, required String password, required String role}) async {
    final normalized = username.trim();
    if (normalized.length < 3) throw Exception('Nama pengguna minimal 3 karakter');
    if (password.length < 6) throw Exception('Kata sandi minimal 6 karakter');
    if (role != 'admin' && role != 'cashier') throw Exception('Peran pengguna tidak valid');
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
    final rows = await db.query('users', where: 'LOWER(username) = LOWER(?)', whereArgs: [username.trim()], limit: 1);
    if (rows.isEmpty) return null;
    final row = rows.first;
    final actual = _hash(password, row['password_salt']! as String);
    if (actual != row['password_hash']) return null;
    return AppUser.fromMap(row);
  }

  Future<List<AppUser>> getCashiers() async {
    final db = await DBHelper.instance.database;
    final rows = await db.query('users', where: "role = 'cashier'", orderBy: 'username COLLATE NOCASE');
    return rows.map(AppUser.fromMap).toList();
  }
}
