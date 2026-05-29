import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../models/user.dart';
import 'cloud_sync_service.dart';
import 'firestore_repository.dart';
import 'local_database.dart';
import 'sync_queue_repository.dart';

class AuthRepository {
  final FirestoreRepository _firestore = FirestoreRepository();
  final SyncQueueRepository _syncQueue = SyncQueueRepository();

  Future<User?> login(String email, String password) async {
    await _syncUsersWithCloud();

    final db = await LocalDatabase.instance.database;
    final normalizedEmail = email.toLowerCase().trim();

    final rows = await db.query(
      'users',
      where: 'email = ? AND password = ?',
      whereArgs: [normalizedEmail, password],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return User.fromMap(rows.first);
  }

  Future<bool> userExists(String email) async {
    await _syncUsersWithCloud();

    final db = await LocalDatabase.instance.database;
    final normalizedEmail = email.toLowerCase().trim();

    final result = await db.query(
      'users',
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    if (result.isNotEmpty) {
      return true;
    }

    await _syncUsersWithCloud();
    final repeatedResult = await db.query(
      'users',
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    return repeatedResult.isNotEmpty;
  }

  Future<User> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final db = await LocalDatabase.instance.database;
    final normalizedEmail = email.toLowerCase().trim();

    final values = {
      'name': name.trim(),
      'email': normalizedEmail,
      'password': password,
      'role': role.name,
    };

    final id = await db.insert('users', values);
    final payload = {'id': id, ...values};

    await _syncQueue.enqueue(
      entityType: 'user',
      entityId: normalizedEmail,
      payload: payload,
    );
    await CloudSyncService.instance.pushPendingChanges();

    return User(id: id, name: name.trim(), email: normalizedEmail, role: role);
  }

  Future<void> _syncUsersWithCloud() async {
    try {
      if (!await _firestore.isAvailable) {
        return;
      }

      await CloudSyncService.instance.pushPendingChanges();

      final remoteUsers = await _firestore.getUsers();
      if (remoteUsers.isEmpty) {
        await _pushLocalUsersToCloud();
        return;
      }

      for (final user in remoteUsers) {
        await _upsertLocalUser(user);
      }
    } on Object {
      // локальная авторизация всё равно работает
    }
  }

  Future<void> _pushLocalUsersToCloud() async {
    final db = await LocalDatabase.instance.database;
    final users = await db.query('users');

    for (final user in users) {
      await _firestore.saveUser(user);
    }
  }

  Future<void> _upsertLocalUser(Map<String, Object?> user) async {
    final email = (user['email'] ?? '').toString().toLowerCase().trim();
    if (email.isEmpty) {
      return;
    }

    final id = _intValue(user['id']);
    final db = await LocalDatabase.instance.database;
    final values = <String, Object?>{
      'name': (user['name'] ?? '').toString().trim(),
      'email': email,
      'password': (user['password'] ?? '').toString(),
      'role': (user['role'] ?? UserRole.worker.name).toString(),
    };
    if (id != null) {
      values['id'] = id;
    }

    await db.insert(
      'users',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  int? _intValue(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    return int.tryParse(value.toString());
  }
}
