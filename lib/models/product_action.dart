enum ProductActionType {
  take('Взят'),
  returnBack('Возврат');

  final String label;

  const ProductActionType(this.label);
}

extension ProductActionTypeX on ProductActionType {
  static ProductActionType fromValue(String value) {
    for (final type in ProductActionType.values) {
      if (type.name == value) {
        return type;
      }
    }
    return ProductActionType.take;
  }
}

class ProductAction {
  final int id;
  final String productId;
  final int userId;
  final String userName;
  final ProductActionType actionType;
  final DateTime createdAt;

  const ProductAction({
    required this.id,
    required this.productId,
    required this.userId,
    required this.userName,
    required this.actionType,
    required this.createdAt,
  });

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'product_id': productId,
      'user_id': userId,
      'user_name': userName,
      'action_type': actionType.name,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ProductAction.fromMap(Map<String, Object?> map) {
    return ProductAction(
      id: map['id'] as int,
      productId: map['product_id'] as String,
      userId: map['user_id'] as int,
      userName: map['user_name'] as String,
      actionType: ProductActionTypeX.fromValue(map['action_type'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
