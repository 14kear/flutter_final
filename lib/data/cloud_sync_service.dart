import 'firestore_repository.dart';
import 'sync_queue_repository.dart';

class CloudSyncService {
  CloudSyncService._();

  static final CloudSyncService instance = CloudSyncService._();

  final FirestoreRepository _firestore = FirestoreRepository();
  final SyncQueueRepository _queue = SyncQueueRepository();

  Future<void> pushPendingChanges() async {
    if (!await _firestore.isAvailable) {
      return;
    }

    final items = await _queue.getAll();

    for (final item in items) {
      try {
        switch (item.entityType) {
          case 'user':
            await _firestore.saveUser(item.payload);
            break;
          case 'product':
            await _firestore.saveProduct(item.payload);
            break;
          case 'product_action':
            await _firestore.saveProductAction(
              id: item.entityId,
              action: item.payload,
            );
            break;
          default:
            break;
        }

        await _queue.delete(item.id);
      } on Object {
        return;
      }
    }
  }
}
