import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_service.dart';

class FirestoreRepository {
  FirestoreRepository({FirebaseService? firebaseService})
    : _firebaseService = firebaseService ?? FirebaseService.instance;

  final FirebaseService _firebaseService;

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<bool> get isAvailable => _firebaseService.canUseCloud;

  Future<void> saveUser(Map<String, Object?> user) async {
    final email = (user['email'] ?? '').toString().toLowerCase().trim();
    if (email.isEmpty) {
      return;
    }

    await _db.collection('users').doc(email).set(user, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> getUsers() async {
    final snapshot = await _db.collection('users').get();
    return snapshot.docs.map((doc) => doc.data()).toList(growable: false);
  }

  Future<void> saveProduct(Map<String, Object?> product) async {
    final id = (product['id'] ?? '').toString().trim();
    if (id.isEmpty) {
      return;
    }

    await _db
        .collection('products')
        .doc(id)
        .set(product, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    final snapshot = await _db.collection('products').get();
    return snapshot.docs.map((doc) => doc.data()).toList(growable: false);
  }

  Future<void> saveProductAction({
    required String id,
    required Map<String, Object?> action,
  }) async {
    if (id.trim().isEmpty) {
      return;
    }

    await _db
        .collection('product_actions')
        .doc(id)
        .set(action, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> getProductActions({
    String? productId,
  }) async {
    Query<Map<String, dynamic>> query = _db.collection('product_actions');

    if (productId != null && productId.trim().isNotEmpty) {
      query = query.where('product_id', isEqualTo: productId.trim());
    }

    final snapshot = await query.get();
    return snapshot.docs.map((doc) => doc.data()).toList(growable: false);
  }
}
