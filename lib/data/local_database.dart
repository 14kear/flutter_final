import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class LocalDatabase {
  LocalDatabase._(); // приватный конструктор

  static final LocalDatabase instance = LocalDatabase._();

  Database? _database;


  // ленивое открытие бд
  Future<Database> get database async {
    final database = _database;
    if (database != null) {
      return database;
    }

    _database = await _openDatabase();
    return _database!;
  }

  Future<Database> _openDatabase() async {
    if (kIsWeb) {
      throw UnsupportedError('SQLite is not supported');
    }

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      final factory = databaseFactoryFfi;
      final dbPath = await factory.getDatabasesPath();
      final fullPath = path.join(dbPath, 'warehouse_lab.db');
      return factory.openDatabase(
        fullPath,
        options: OpenDatabaseOptions(
          version: 2,
          onConfigure: _onConfigure,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );
    }

    final dbPath = await sqflite.getDatabasesPath();
    final fullPath = path.join(dbPath, 'warehouse_lab.db');
    return sqflite.openDatabase(
      fullPath,
      version: 2,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // включаем foreign keys
  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL,
        role TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE products(
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        category TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        image_url TEXT NOT NULL,
        status TEXT NOT NULL,
        taken_by_user_id INTEGER,
        taken_by_user_name TEXT,
        taken_at TEXT,
        FOREIGN KEY (taken_by_user_id) REFERENCES users(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE product_actions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id TEXT NOT NULL,
        user_id INTEGER NOT NULL,
        user_name TEXT NOT NULL,
        action_type TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE,
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    ''');

    await _createSyncQueueTable(db);
    await _seedData(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createSyncQueueTable(db);
    }
  }

  Future<void> _createSyncQueueTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        payload TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _seedData(Database db) async {
    final now = DateTime.now();
    final workerTakeTime = now.subtract(const Duration(hours: 5));
    final adminTakeTime = now.subtract(const Duration(days: 1, hours: 2));

    final batch = db.batch();

    batch.insert('users', {
      'id': 1,
      'name': 'Администратор',
      'email': 'admin@lab.local',
      'password': 'admin123',
      'role': 'admin',
    });
    batch.insert('users', {
      'id': 2,
      'name': 'Сотрудник склада',
      'email': 'worker@lab.local',
      'password': 'worker123',
      'role': 'worker',
    });
    batch.insert('users', {
      'id': 3,
      'name': 'Гость',
      'email': 'viewer@lab.local',
      'password': 'viewer123',
      'role': 'viewer',
    });

    batch.insert('products', {
      'id': '1',
      'title': 'Ноутбук ASUS VivoBook 15',
      'description':
          'Ноутбук с 15.6" экраном, процессором Intel Core i5, 8 ГБ ОЗУ и SSD 512 ГБ.',
      'category': 'Ноутбуки',
      'quantity': 3,
      'image_url':
          'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcR2b_NgH7yW-AtPQXxLgweUKC4zeien2WjZVA&s',
      'status': 'available',
      'taken_by_user_id': null,
      'taken_by_user_name': null,
      'taken_at': null,
    });
    batch.insert('products', {
      'id': '2',
      'title': 'Монитор Dell 27"',
      'description':
          'IPS-монитор с разрешением 2560x1440, частотой 75 Гц и точной цветопередачей.',
      'category': 'Мониторы',
      'quantity': 5,
      'image_url':
          'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcR8IoeA9JUCPLnSLsGJ_V5IeVDCkadY1PnCzg&s',
      'status': 'occupied',
      'taken_by_user_id': 2,
      'taken_by_user_name': 'Сотрудник склада',
      'taken_at': workerTakeTime.toIso8601String(),
    });
    batch.insert('products', {
      'id': '3',
      'title': 'Клавиатура Logitech MX Keys',
      'description':
          'Беспроводная клавиатура с подсветкой клавиш и подключением к нескольким устройствам.',
      'category': 'Периферия',
      'quantity': 6,
      'image_url':
          'https://m.media-amazon.com/images/I/71gOLg2-kqL._AC_UF894,1000_QL80_.jpg',
      'status': 'available',
      'taken_by_user_id': null,
      'taken_by_user_name': null,
      'taken_at': null,
    });
    batch.insert('products', {
      'id': '4',
      'title': 'Мышь Razer DeathAdder',
      'description':
          'Игровая мышь с оптическим сенсором 20000 DPI и эргономичной формой.',
      'category': 'Периферия',
      'quantity': 8,
      'image_url':
          'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcTyCz6t4WodMdK6g7E3hMZvF-_4yHSfAvNrqA&s',
      'status': 'available',
      'taken_by_user_id': null,
      'taken_by_user_name': null,
      'taken_at': null,
    });
    batch.insert('products', {
      'id': '5',
      'title': 'Принтер HP LaserJet Pro',
      'description':
          'Лазерный принтер для офиса со скоростью печати до 30 стр/мин и поддержкой Wi‑Fi.',
      'category': 'Принтеры',
      'quantity': 2,
      'image_url':
          'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQYOnU4HoW-4jPZWuVURV5MVn6b_DYTlaCzsQ&s',
      'status': 'occupied',
      'taken_by_user_id': 1,
      'taken_by_user_name': 'Администратор',
      'taken_at': adminTakeTime.toIso8601String(),
    });
    batch.insert('products', {
      'id': '6',
      'title': 'Веб-камера Logitech C920',
      'description':
          'Full HD 1080p веб-камера с автофокусом и двумя встроенными микрофонами.',
      'category': 'Камеры',
      'quantity': 4,
      'image_url': 'https://m.media-amazon.com/images/I/71eGb1FcyiL.jpg',
      'status': 'available',
      'taken_by_user_id': null,
      'taken_by_user_name': null,
      'taken_at': null,
    });
    batch.insert('products', {
      'id': '7',
      'title': 'Наушники Sony WH-1000XM5',
      'description':
          'Беспроводные наушники с активным шумоподавлением и временем работы до 30 часов.',
      'category': 'Аудио',
      'quantity': 3,
      'image_url':
          'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcTENvxNmZTIjG8e_sxO8a-9s3wODXfcRIhC0w&s',
      'status': 'available',
      'taken_by_user_id': null,
      'taken_by_user_name': null,
      'taken_at': null,
    });

    batch.insert('product_actions', {
      'product_id': '2',
      'user_id': 2,
      'user_name': 'Сотрудник склада',
      'action_type': 'take',
      'created_at': workerTakeTime.toIso8601String(),
    });
    batch.insert('product_actions', {
      'product_id': '5',
      'user_id': 1,
      'user_name': 'Администратор',
      'action_type': 'take',
      'created_at': adminTakeTime.toIso8601String(),
    });

    await batch.commit(noResult: true);
  }
}
