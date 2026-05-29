import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/product_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_motion.dart';

enum _ScannerPermissionState { checking, granted, denied, permanentlyDenied }

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final _manualQrController = TextEditingController();

  MobileScannerController? _controller;
  _ScannerPermissionState _permissionState = _ScannerPermissionState.checking;
  Product? _scannedProduct;
  String? _scanError;
  String? _successMessage;
  String? _rawValue;
  bool _isHandlingScan = false;
  bool _hasScanned = false;

  @override
  void initState() {
    super.initState();
    if (_usesDesktopScannerFallback) {
      _permissionState = _ScannerPermissionState.granted;
    } else {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
      _requestCameraPermission();
    }
  }

  @override
  void dispose() {
    _manualQrController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  bool get _usesDesktopScannerFallback => Platform.isWindows;

  Future<void> _requestCameraPermission() async {
    setState(() {
      _permissionState = _ScannerPermissionState.checking;
    });

    var status = await Permission.camera.status;
    if (!status.isGranted) {
      status = await Permission.camera.request();
    }

    if (!mounted) {
      return;
    }

    setState(() {
      if (status.isGranted) {
        _permissionState = _ScannerPermissionState.granted;
      } else if (status.isPermanentlyDenied || status.isRestricted) {
        _permissionState = _ScannerPermissionState.permanentlyDenied;
      } else {
        _permissionState = _ScannerPermissionState.denied;
      }
    });
  }

  Future<void> _handleDetection(BarcodeCapture capture) async {
    if (_isHandlingScan || _hasScanned) {
      return;
    }

    final rawValue = capture.barcodes
        .map((barcode) => barcode.rawValue?.trim() ?? '')
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');

    await _processRawQrData(rawValue);
  }

  Future<void> _handleManualQrSubmit() async {
    if (_isHandlingScan || _hasScanned) {
      return;
    }

    FocusScope.of(context).unfocus();
    await _processRawQrData(_manualQrController.text.trim());
  }

  Future<void> _processRawQrData(String rawValue) async {
    if (_isHandlingScan || _hasScanned) {
      return;
    }

    if (rawValue.isEmpty) {
      setState(() {
        _scanError = 'QR-код не содержит данных.';
        _successMessage = null;
        _rawValue = null;
        _scannedProduct = null;
        _hasScanned = true;
      });
      return;
    }

    final currentUser = context.read<AuthProvider>().currentUser;
    if (currentUser == null) {
      setState(() {
        _scanError = 'Сначала выполните вход в систему.';
        _successMessage = null;
        _rawValue = rawValue;
        _scannedProduct = null;
        _hasScanned = true;
      });
      return;
    }

    setState(() {
      _isHandlingScan = true;
    });

    final result = await context.read<ProductProvider>().processQrScan(
      rawData: rawValue,
      user: currentUser,
    );

    if (!mounted) {
      _isHandlingScan = false;
      return;
    }

    setState(() {
      _rawValue = rawValue;
      _scannedProduct = result.product;
      _scanError = result.errorMessage;
      _successMessage = result.successMessage;
      _hasScanned = true;
      _isHandlingScan = false;
    });
  }

  Future<void> _scanAgain() async {
    if (!mounted) {
      return;
    }

    setState(() {
      _hasScanned = false;
      _scannedProduct = null;
      _scanError = null;
      _successMessage = null;
      _rawValue = null;
      _isHandlingScan = false;
    });

    if (_usesDesktopScannerFallback) {
      _manualQrController.clear();
    }
  }

  String _scannerErrorMessage(MobileScannerException error) {
    if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
      return 'Доступ к камере запрещён.';
    }

    final details = [
      error.errorDetails?.message,
      error.errorDetails?.details?.toString(),
    ].whereType<String>().join(' ').toLowerCase();

    if (details.contains('no camera') ||
        details.contains('camera not found') ||
        details.contains('back camera')) {
      return 'Камера не найдена на устройстве.';
    }

    return 'Не удалось запустить камеру. Попробуйте открыть экран снова.';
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
    final currentUser = context.watch<AuthProvider>().currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Сканирование QR-кода')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFadeSlide(
              child: Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    currentUser == null
                        ? 'Пользователь не найден.'
                        : 'Текущий пользователь: ${currentUser.name} • ${currentUser.role.label}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textColor,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: AppFadeSlide(
                delay: const Duration(milliseconds: 70),
                child: _buildScannerArea(),
              ),
            ),
            const SizedBox(height: 16),
            _buildResultCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerArea() {
    final product = _scannedProduct;

    if (product != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildProductImage(product),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.inventory_2, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        product.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_usesDesktopScannerFallback) {
      return _buildDesktopScannerArea();
    }

    switch (_permissionState) {
      case _ScannerPermissionState.checking:
        return const Center(child: CircularProgressIndicator());
      case _ScannerPermissionState.denied:
        return _PermissionCard(
          title: 'Нет доступа к камере',
          message:
              'Разрешите доступ к камере, чтобы считывать QR-коды товаров.',
          primaryLabel: 'Запросить доступ снова',
          onPrimaryPressed: _requestCameraPermission,
        );
      case _ScannerPermissionState.permanentlyDenied:
        return _PermissionCard(
          title: 'Доступ к камере отключён',
          message: 'Откройте настройки приложения и включите доступ к камере.',
          primaryLabel: 'Открыть настройки',
          onPrimaryPressed: () async {
            await openAppSettings();
          },
        );
      case _ScannerPermissionState.granted:
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _controller!,
                onDetect: _handleDetection,
                placeholderBuilder: (_) => const ColoredBox(
                  color: Colors.black,
                  child: Center(child: CircularProgressIndicator()),
                ),
                errorBuilder: (context, error) {
                  return ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _scannerErrorMessage(error),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const IgnorePointer(child: _ScannerFrame()),
            ],
          ),
        );
    }
  }

  Widget _buildDesktopScannerArea() {
    final products = context.watch<ProductProvider>().products;
    final visibleProductCount = products.length > 5 ? 5 : products.length;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.desktop_windows_outlined, color: AppTheme.primaryColor),
                SizedBox(width: 10),
                Text(
                  'QR-код товара',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _manualQrController,
              minLines: 3,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Данные QR-кода',
                hintText: 'Вставьте содержимое QR-кода',
                prefixIcon: Icon(Icons.qr_code_2_rounded),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isHandlingScan ? null : _handleManualQrSubmit,
              icon: _isHandlingScan
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    )
                  : const Icon(Icons.play_arrow_rounded),
              label: Text(_isHandlingScan ? 'Обрабатываем...' : 'Обработать'),
            ),
            if (visibleProductCount > 0) ...[
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              const Text(
                'Товары из списка',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textColor,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  itemCount: visibleProductCount,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final product = products[index];

                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _isHandlingScan
                          ? null
                          : () => _processRawQrData(product.toQrData()),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceMutedColor.withValues(
                            alpha: 0.62,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: AppTheme.primaryColor
                                  .withValues(alpha: 0.12),
                              child: const Icon(
                                Icons.inventory_2_outlined,
                                color: AppTheme.primaryColor,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    product.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${product.category} • ${product.quantity} шт.',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppTheme.mutedTextColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.qr_code_2_rounded,
                              color: AppTheme.primaryColor,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ] else
              const Expanded(
                child: Center(
                  child: Text(
                    'После добавления товаров они появятся здесь.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.mutedTextColor),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImage(Product product) {
    final imageUrl = product.imageUrl.trim();

    if (imageUrl.isEmpty) {
      return Container(
        color: AppTheme.surfaceMutedColor,
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            size: 64,
            color: AppTheme.mutedTextColor,
          ),
        ),
      );
    }

    if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://')) {
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          color: AppTheme.surfaceMutedColor,
          child: const Center(
            child: Icon(
              Icons.broken_image_outlined,
              size: 64,
              color: AppTheme.mutedTextColor,
            ),
          ),
        ),
      );
    }

    return Image.file(
      File(imageUrl),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        color: AppTheme.surfaceMutedColor,
        child: const Center(
          child: Icon(
            Icons.broken_image_outlined,
            size: 64,
            color: AppTheme.mutedTextColor,
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard() {
    final product = _scannedProduct;

    if (product == null && _scanError == null && _successMessage == null) {
      return AppFadeSlide(
        delay: const Duration(milliseconds: 120),
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 46,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(height: 10),
                Text(
                  _usesDesktopScannerFallback
                      ? 'Выберите товар или вставьте QR-данные'
                      : 'Наведите камеру на QR-код товара',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _usesDesktopScannerFallback
                      ? 'Сценарий взятия и возврата работает так же, как при сканировании.'
                      : 'Первое сканирование отмечает товар как взятый, повторное — возвращает его.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.mutedTextColor),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isSuccess = _scanError == null;

    return AppFadeSlide(
      key: ValueKey('${_rawValue ?? ''}${_scanError ?? ''}'),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    isSuccess
                        ? Icons.check_circle_outline
                        : Icons.error_outline,
                    color: isSuccess
                        ? AppTheme.successColor
                        : AppTheme.errorColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isSuccess ? 'Действие выполнено' : 'Ошибка сканирования',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_successMessage != null)
                Text(
                  _successMessage!,
                  style: const TextStyle(
                    color: AppTheme.successColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (_scanError != null)
                Text(
                  _scanError!,
                  style: const TextStyle(color: AppTheme.errorColor),
                ),
              if (product != null) ...[
                const SizedBox(height: 12),
                Text(
                  product.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(product.description),
                const SizedBox(height: 12),
                Text('ID: ${product.id}'),
                Text('Категория: ${product.category}'),
                Text('Количество: ${product.quantity}'),
                Text('Статус: ${product.status.label}'),
                if (product.takenByUserName != null && product.takenAt != null)
                  Text(
                    'Кем и когда взят: ${product.takenByUserName}, ${_formatDateTime(product.takenAt!)}',
                  ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _permissionState == _ScannerPermissionState.granted
                    ? _scanAgain
                    : null,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Сканировать снова'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannerFrame extends StatefulWidget {
  const _ScannerFrame();

  @override
  State<_ScannerFrame> createState() => _ScannerFrameState();
}

class _ScannerFrameState extends State<_ScannerFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return _buildFrame(0.5);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => _buildFrame(_controller.value),
    );
  }

  Widget _buildFrame(double value) {
    final lineTop = 18 + (184 * value);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white.withValues(alpha: 0.44)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 2.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const SizedBox.expand(),
              ),
              Positioned(
                left: 20,
                right: 20,
                top: lineTop,
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accentColor.withValues(alpha: 0.45),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final String title;
  final String message;
  final String primaryLabel;
  final Future<void> Function() onPrimaryPressed;

  const _PermissionCard({
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimaryPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.camera_alt_outlined,
              size: 52,
              color: AppTheme.warningColor,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.mutedTextColor,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onPrimaryPressed,
              child: Text(primaryLabel),
            ),
          ],
        ),
      ),
    );
  }
}
