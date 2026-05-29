import 'dart:convert';

class Product {
  final String id;
  final String title;
  final String description;
  final String category;
  final int quantity;
  final String imageUrl;
  final ProductStatus status;
  final int? takenByUserId;
  final String? takenByUserName;
  final DateTime? takenAt;

  const Product({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.quantity,
    required this.imageUrl,
    this.status = ProductStatus.available,
    this.takenByUserId,
    this.takenByUserName,
    this.takenAt,
  });

  Product copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    int? quantity,
    String? imageUrl,
    ProductStatus? status,
    int? takenByUserId,
    String? takenByUserName,
    DateTime? takenAt,
    bool clearTakenInfo = false,
  }) {
    return Product(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      imageUrl: imageUrl ?? this.imageUrl,
      status: status ?? this.status,
      takenByUserId: clearTakenInfo
          ? null
          : takenByUserId ?? this.takenByUserId,
      takenByUserName: clearTakenInfo
          ? null
          : takenByUserName ?? this.takenByUserName,
      takenAt: clearTakenInfo ? null : takenAt ?? this.takenAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'quantity': quantity,
      'imageUrl': imageUrl,
      'status': status.value,
      'takenByUserId': takenByUserId,
      'takenByUserName': takenByUserName,
      'takenAt': takenAt?.toIso8601String(),
    };
  }

  String toQrData() => jsonEncode(toMap());

  factory Product.fromMap(Map<String, dynamic> map) {
    final id = _stringValue(map['id']);
    final title = _stringValue(map['title']);
    final description = _stringValue(map['description']);

    if (id.isEmpty || title.isEmpty || description.isEmpty) {
      throw const FormatException('Product payload is incomplete');
    }

    final quantityValue = map['quantity'];
    final quantity = quantityValue is int
        ? quantityValue
        : int.tryParse('$quantityValue') ?? 0;

    final takenAtRaw = _stringValue(map['takenAt']);

    return Product(
      id: id,
      title: title,
      description: description,
      category: _stringValue(map['category'], fallback: 'Без категории'),
      quantity: quantity <= 0 ? 1 : quantity,
      imageUrl: _stringValue(map['imageUrl']),
      status: ProductStatusX.fromValue(_stringValue(map['status'])),
      takenByUserId: _intValue(map['takenByUserId']),
      takenByUserName: _nullableStringValue(map['takenByUserName']),
      takenAt: takenAtRaw.isEmpty ? null : DateTime.tryParse(takenAtRaw),
    );
  }

  static Product? tryParseQrData(String rawData) {
    final normalized = rawData.trim();
    if (normalized.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(normalized);
      if (decoded is Map<String, dynamic>) {
        return Product.fromMap(decoded);
      }
      if (decoded is Map) {
        return Product.fromMap(Map<String, dynamic>.from(decoded));
      }
    } on FormatException {
      return null;
    } on Object {
      return null;
    }

    return null;
  }

  static String _stringValue(Object? value, {String fallback = ''}) {
    final result = value?.toString().trim() ?? '';
    return result.isEmpty ? fallback : result;
  }

  static String? _nullableStringValue(Object? value) {
    final result = value?.toString().trim() ?? '';
    return result.isEmpty ? null : result;
  }

  static int? _intValue(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    return int.tryParse(value.toString());
  }
}

enum ProductStatus {
  available('Доступен', 'available'),
  occupied('Взят', 'occupied');

  final String label;
  final String value;

  const ProductStatus(this.label, this.value);
}

extension ProductStatusX on ProductStatus {
  static ProductStatus fromValue(String value) {
    for (final status in ProductStatus.values) {
      if (status.value == value) {
        return status;
      }
    }
    return ProductStatus.available;
  }
}
