import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../models/product_action.dart';
import '../providers/product_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_motion.dart';

class ProductDetailScreen extends StatefulWidget {
  final String productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().loadActionsForProduct(widget.productId);
    });
  }

  Widget _buildProductImage(String imagePath) {
    final normalizedPath = imagePath.trim();
    final placeholder = Container(
      width: double.infinity,
      height: 260,
      color: AppTheme.surfaceMutedColor,
      child: const Icon(
        Icons.image_not_supported_outlined,
        size: 64,
        color: AppTheme.mutedTextColor,
      ),
    );

    if (normalizedPath.isEmpty) {
      return placeholder;
    }

    if (normalizedPath.startsWith('http://') ||
        normalizedPath.startsWith('https://')) {
      return Image.network(
        normalizedPath,
        width: double.infinity,
        height: 260,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    return Image.file(
      File(normalizedPath),
      width: double.infinity,
      height: 260,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year.toString().padLeft(4, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day.$month.$year $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final product = provider.getProductById(widget.productId);

    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Товар')),
        body: const Center(
          child: Text(
            'Товар не найден',
            style: TextStyle(fontSize: 18, color: AppTheme.mutedTextColor),
          ),
        ),
      );
    }

    final isAvailable = product.status == ProductStatus.available;
    final actions = provider.getActionsForProduct(widget.productId);

    return Scaffold(
      appBar: AppBar(title: const Text('Карточка товара')),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFadeSlide(
              child: Stack(
                children: [
                  _buildProductImage(product.imageUrl),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isAvailable
                            ? AppTheme.availableColor
                            : AppTheme.occupiedColor,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isAvailable
                                ? Icons.check_circle
                                : Icons.inventory_2,
                            size: 18,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            product.status.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AppFadeSlide(
              delay: const Duration(milliseconds: 90),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      color: AppTheme.textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Артикул: ${product.id}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.mutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${product.category} • ${product.quantity} шт.',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.mutedTextColor,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 20),
                  const Text(
                    'Описание',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    product.description,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: AppTheme.textColor,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color:
                          (isAvailable
                                  ? AppTheme.availableColor
                                  : AppTheme.occupiedColor)
                              .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            (isAvailable
                                    ? AppTheme.availableColor
                                    : AppTheme.occupiedColor)
                                .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Статус: ${product.status.label}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isAvailable
                                ? AppTheme.availableColor
                                : AppTheme.occupiedColor,
                          ),
                        ),
                        if (product.takenByUserName != null &&
                            product.takenAt != null) ...[
                          const SizedBox(height: 8),
                          Text('Кем взят: ${product.takenByUserName}'),
                          const SizedBox(height: 4),
                          Text(
                            'Когда взят: ${_formatStaticDate(product.takenAt!)}',
                          ),
                        ] else ...[
                          const SizedBox(height: 8),
                          const Text('Сейчас товар свободен на складе.'),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'QR-код товара',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: PrettyQrView.data(
                          data: product.toQrData(),
                          decoration: const PrettyQrDecoration(
                            shape: PrettyQrSmoothSymbol(
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          errorCorrectLevel: QrErrorCorrectLevel.M,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'История действий',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (actions.isEmpty)
                    const Text(
                      'По товару пока нет действий.',
                      style: TextStyle(color: AppTheme.mutedTextColor),
                    )
                  else
                    Column(
                      children: actions
                          .map(
                            (action) => _ActionTile(
                              action: action,
                              formattedDate: _formatDateTime(action.createdAt),
                            ),
                          )
                          .toList(growable: false),
                    ),
                ],
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatStaticDate(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year.toString().padLeft(4, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day.$month.$year $hour:$minute';
  }
}

class _ActionTile extends StatelessWidget {
  final ProductAction action;
  final String formattedDate;

  const _ActionTile({required this.action, required this.formattedDate});

  @override
  Widget build(BuildContext context) {
    final isTake = action.actionType == ProductActionType.take;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceMutedColor.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor:
                (isTake ? AppTheme.occupiedColor : AppTheme.availableColor)
                    .withValues(alpha: 0.12),
            child: Icon(
              isTake
                  ? Icons.call_made_rounded
                  : Icons.assignment_return_rounded,
              color: isTake ? AppTheme.occupiedColor : AppTheme.availableColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  action.actionType.label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${action.userName} • $formattedDate',
                  style: const TextStyle(color: AppTheme.mutedTextColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
