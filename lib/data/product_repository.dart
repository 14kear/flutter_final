import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../models/product.dart';
import '../models/product_action.dart';
import '../models/user.dart';
import 'cloud_sync_service.dart';
import 'firestore_repository.dart';
import 'local_database.dart';
import 'sync_queue_repository.dart';

class ProductAccessDeniedException implements Exception {
  final String message;

  const ProductAccessDeniedException(this.message);
}

class ProductRepository {
  final FirestoreRepository _firestore = FirestoreRepository();
  final SyncQueueRepository _syncQueue = SyncQueueRepository();

  // сортировка без учёта регистра по возрастанию
  Future<List<Product>> getProducts() async {
    await _syncProductsWithCloud();
    return _getLocalProducts();
  }

  Future<List<Product>> _getLocalProducts() async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'products',
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(_mapProduct).toList(growable: false);
  }

  Future<Product?> getProductById(String id) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'products',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return _mapProduct(rows.first);
  }

  Future<void> addProduct(Product product) async {
    final db = await LocalDatabase.instance.database;
    await db.insert('products', _productDbMap(product));
    await _queueProductSync(product);
    await CloudSyncService.instance.pushPendingChanges();
  }

  Future<Product?> toggleProductStatus({
    required String productId,
    required User user,
  }) async {
    final db = await LocalDatabase.instance.database;

    final result = await db.transaction((transaction) async {
      final rows = await transaction.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );

      if (rows.isEmpty) {
        return null;
      }

      final currentProduct = _mapProduct(rows.first);
      final now = DateTime.now();
      final isTaking = currentProduct.status == ProductStatus.available;

      if (!isTaking && currentProduct.takenByUserId != user.id) {
        throw ProductAccessDeniedException(
          'Этот товар взял ${currentProduct.takenByUserName ?? 'другой пользователь'}. Вернуть его может только тот, кто его взял.',
        );
      }

      await transaction.update(
        'products',
        {
          'status': isTaking
              ? ProductStatus.occupied.value
              : ProductStatus.available.value,
          'taken_by_user_id': isTaking ? user.id : null,
          'taken_by_user_name': isTaking ? user.name : null,
          'taken_at': isTaking ? now.toIso8601String() : null,
        },
        where: 'id = ?',
        whereArgs: [productId],
      );

      final actionType = isTaking
          ? ProductActionType.take
          : ProductActionType.returnBack;

      final actionId = await transaction.insert('product_actions', {
        'product_id': productId,
        'user_id': user.id,
        'user_name': user.name,
        'action_type': actionType.name,
        'created_at': now.toIso8601String(),
      });

      final updatedRows = await transaction.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );

      final updatedProduct = _mapProduct(updatedRows.first);
      final action = ProductAction(
        id: actionId,
        productId: productId,
        userId: user.id,
        userName: user.name,
        actionType: actionType,
        createdAt: now,
      );

      return _ProductToggleResult(product: updatedProduct, action: action);
    });

    if (result == null) {
      return null;
    }

    await _queueProductSync(result.product);
    await _queueActionSync(result.action);
    await CloudSyncService.instance.pushPendingChanges();

    return result.product;
  }

  Future<List<ProductAction>> getActionsForProduct(String productId) async {
    await _syncActionsWithCloud(productId: productId);

    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'product_actions',
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'datetime(created_at) DESC',
    );

    return rows.map(ProductAction.fromMap).toList(growable: false);
  }

  Product _mapProduct(Map<String, Object?> row) {
    return Product.fromMap({
      'id': row['id'],
      'title': row['title'],
      'description': row['description'],
      'category': row['category'],
      'quantity': row['quantity'],
      'imageUrl': row['image_url'],
      'status': row['status'],
      'takenByUserId': row['taken_by_user_id'],
      'takenByUserName': row['taken_by_user_name'],
      'takenAt': row['taken_at'],
    });
  }

  Map<String, Object?> _productDbMap(Product product) {
    return {
      'id': product.id,
      'title': product.title,
      'description': product.description,
      'category': product.category,
      'quantity': product.quantity,
      'image_url': product.imageUrl,
      'status': product.status.value,
      'taken_by_user_id': product.takenByUserId,
      'taken_by_user_name': product.takenByUserName,
      'taken_at': product.takenAt?.toIso8601String(),
    };
  }

  Future<void> _syncProductsWithCloud() async {
    try {
      if (!await _firestore.isAvailable) {
        return;
      }

      await CloudSyncService.instance.pushPendingChanges();

      final remoteProducts = await _firestore.getProducts();
      if (remoteProducts.isEmpty) {
        final localProducts = await _getLocalProducts();
        for (final product in localProducts) {
          await _firestore.saveProduct(product.toMap());
        }
        return;
      }

      for (final productMap in remoteProducts) {
        await _upsertLocalProduct(Product.fromMap(productMap));
      }
    } on Object {
      // Если облако недоступно, продолжаем работать с товарами из SQLite.
    }
  }

  Future<void> _syncActionsWithCloud({String? productId}) async {
    try {
      if (!await _firestore.isAvailable) {
        return;
      }

      await CloudSyncService.instance.pushPendingChanges();

      final remoteActions = await _firestore.getProductActions(
        productId: productId,
      );
      if (remoteActions.isEmpty) {
        final localActions = await _getLocalActions(productId: productId);
        for (final action in localActions) {
          await _firestore.saveProductAction(
            id: _actionSyncId(action),
            action: action.toMap(),
          );
        }
        return;
      }

      for (final action in remoteActions) {
        await _upsertLocalAction(action);
      }
    } on Object {
      // Если облако недоступно, продолжаем работать с товарами из SQLite.
    }
  }

  Future<void> _upsertLocalProduct(Product product) async {
    final db = await LocalDatabase.instance.database;
    await db.insert(
      'products',
      _productDbMap(product),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _upsertLocalAction(Map<String, Object?> action) async {
    final db = await LocalDatabase.instance.database;
    final id = _intValue(action['id']);
    final values = <String, Object?>{
      'product_id': action['product_id'],
      'user_id': _intValue(action['user_id']) ?? 0,
      'user_name': action['user_name'],
      'action_type': action['action_type'],
      'created_at': action['created_at'],
    };
    if (id != null) {
      values['id'] = id;
    }

    await db.insert(
      'product_actions',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ProductAction>> _getLocalActions({String? productId}) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'product_actions',
      where: productId == null ? null : 'product_id = ?',
      whereArgs: productId == null ? null : [productId],
      orderBy: 'datetime(created_at) DESC',
    );

    return rows.map(ProductAction.fromMap).toList(growable: false);
  }

  Future<void> _queueProductSync(Product product) {
    return _syncQueue.enqueue(
      entityType: 'product',
      entityId: product.id,
      payload: product.toMap(),
    );
  }

  Future<void> _queueActionSync(ProductAction action) {
    return _syncQueue.enqueue(
      entityType: 'product_action',
      entityId: _actionSyncId(action),
      payload: action.toMap(),
    );
  }

  String _actionSyncId(ProductAction action) {
    return '${action.productId}_${action.userId}_${action.actionType.name}_${action.createdAt.toIso8601String()}';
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

class _ProductToggleResult {
  final Product product;
  final ProductAction action;

  const _ProductToggleResult({required this.product, required this.action});
}
