import 'package:flutter/material.dart';

import '../data/product_repository.dart';
import '../models/product.dart';
import '../models/product_action.dart';
import '../models/user.dart';

class ProductScanResult {
  final Product? product;
  final String? successMessage;
  final String? errorMessage;

  const ProductScanResult({
    this.product,
    this.successMessage,
    this.errorMessage,
  });

  bool get isSuccess => errorMessage == null && product != null;
}

class ProductProvider extends ChangeNotifier {
  final ProductRepository _repository = ProductRepository();

  List<Product> _products = [];
  final Map<String, List<ProductAction>> _actionsByProductId = {};
  bool _isLoading = false;
  bool _isLoaded = false;

  List<Product> get products => List.unmodifiable(_products);
  bool get isLoading => _isLoading;

  Future<void> loadProducts({bool forceRefresh = false}) async {
    if (_isLoaded && !forceRefresh) {
      return;
    }

    _setLoading(true);

    try {
      _products = await _repository.getProducts();
      _isLoaded = true;
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  Product? getProductById(String id) {
    try {
      return _products.firstWhere((product) => product.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> addProduct(Product product) async {
    await _repository.addProduct(product);
    _products = [product, ..._products]
      ..sort(
        (first, second) =>
            first.title.toLowerCase().compareTo(second.title.toLowerCase()),
      );
    notifyListeners();
  }

  String createProductId() {
    return 'PRD-${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<ProductScanResult> processQrScan({
    required String rawData,
    required User user,
  }) async {
    if (!user.role.canUseScanner) {
      return const ProductScanResult(
        errorMessage: 'У вашей роли нет доступа к взятию и возврату товаров.',
      );
    }

    final normalized = rawData.trim();
    if (normalized.isEmpty) {
      return const ProductScanResult(
        errorMessage: 'QR-код не содержит данных.',
      );
    }

    final productId = _extractProductId(normalized);
    if (productId == null) {
      return const ProductScanResult(
        errorMessage: 'Некорректный QR-код. Не удалось определить товар.',
      );
    }

    Product? updatedProduct;

    try {
      updatedProduct = await _repository.toggleProductStatus(
        productId: productId,
        user: user,
      );
    } on ProductAccessDeniedException catch (error) {
      return ProductScanResult(errorMessage: error.message);
    }

    if (updatedProduct == null) {
      return const ProductScanResult(
        errorMessage: 'Товар по этому QR-коду не найден в локальной базе.',
      );
    }

    _upsertProduct(updatedProduct);
    await loadActionsForProduct(productId, forceRefresh: true);

    final actionText = updatedProduct.status == ProductStatus.occupied
        ? 'Товар отмечен как взятый.'
        : 'Товар возвращён и снова доступен.';

    return ProductScanResult(
      product: updatedProduct,
      successMessage: actionText,
    );
  }

  Future<List<ProductAction>> loadActionsForProduct(
    String productId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _actionsByProductId.containsKey(productId)) {
      return _actionsByProductId[productId]!;
    }

    final actions = await _repository.getActionsForProduct(productId);
    _actionsByProductId[productId] = actions;
    notifyListeners();
    return actions;
  }

  List<ProductAction> getActionsForProduct(String productId) {
    return List.unmodifiable(_actionsByProductId[productId] ?? const []);
  }

  String? _extractProductId(String rawData) {
    final directMatch = getProductById(rawData);
    if (directMatch != null) {
      return directMatch.id;
    }

    final parsedProduct = Product.tryParseQrData(rawData);
    return parsedProduct?.id ?? rawData;
  }

  void _upsertProduct(Product product) {
    final index = _products.indexWhere((current) => current.id == product.id);
    if (index == -1) {
      _products = [product, ..._products];
    } else {
      _products[index] = product;
    }
    _products.sort(
      (first, second) =>
          first.title.toLowerCase().compareTo(second.title.toLowerCase()),
    );
    notifyListeners();
  }

  void _setLoading(bool value) {
    if (_isLoading == value) {
      return;
    }

    _isLoading = value;
    notifyListeners();
  }
}
