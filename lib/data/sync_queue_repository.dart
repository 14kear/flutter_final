import 'dart:convert';

import 'local_database.dart';

class SyncQueueItem {
  final int id;
  final String entityType;
  final String entityId;
  final Map<String, dynamic> payload;

  const SyncQueueItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.payload,
  });

  factory SyncQueueItem.fromMap(Map<String, Object?> map) {
    return SyncQueueItem(
      id: map['id'] as int,
      entityType: map['entity_type'] as String,
      entityId: map['entity_id'] as String,
      payload: Map<String, dynamic>.from(
        jsonDecode(map['payload'] as String) as Map,
      ),
    );
  }
}

class SyncQueueRepository {
  Future<void> enqueue({
    required String entityType,
    required String entityId,
    required Map<String, Object?> payload,
  }) async {
    final db = await LocalDatabase.instance.database;

    await db.insert('sync_queue', {
      'entity_type': entityType,
      'entity_id': entityId,
      'payload': jsonEncode(payload),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<SyncQueueItem>> getAll() async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query('sync_queue', orderBy: 'id ASC');
    return rows.map(SyncQueueItem.fromMap).toList(growable: false);
  }

  Future<void> delete(int id) async {
    final db = await LocalDatabase.instance.database;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }
}
