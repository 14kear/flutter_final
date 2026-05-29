import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/product_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_motion.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _categoryController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');

  Product? _generatedProduct;
  bool _isSaved = false;
  String _imagePath = '';

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _resetGeneratedState() {
    if (_generatedProduct == null && !_isSaved) {
      return;
    }

    setState(() {
      _generatedProduct = null;
      _isSaved = false;
    });
  }

  Future<void> _openCamera() async {
    FocusScope.of(context).unfocus();

    final imagePath = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ProductCameraScreen()),
    );

    if (!mounted || imagePath == null || imagePath.isEmpty) {
      return;
    }

    setState(() {
      _imagePath = imagePath;
      _generatedProduct = null;
      _isSaved = false;
    });
  }

  void _removePhoto() {
    if (_imagePath.isEmpty) {
      return;
    }

    setState(() {
      _imagePath = '';
      _generatedProduct = null;
      _isSaved = false;
    });
  }

  void _generateQrCode() {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final provider = context.read<ProductProvider>();
    final draft = Product(
      id: provider.createProductId(),
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _categoryController.text.trim(),
      quantity: int.parse(_quantityController.text.trim()),
      imageUrl: _imagePath,
      status: ProductStatus.available,
    );

    setState(() {
      _generatedProduct = draft;
      _isSaved = false;
    });
  }

  Future<void> _saveProduct() async {
    final product = _generatedProduct;
    if (product == null || _isSaved) {
      return;
    }

    await context.read<ProductProvider>().addProduct(product);

    if (!mounted) {
      return;
    }

    setState(() {
      _isSaved = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Товар сохранен. QR-код готов к сканированию.'),
      ),
    );
  }

  Widget _buildPhotoPreview() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _imagePath.isEmpty
          ? Container(
              key: const ValueKey('photo-placeholder'),
              height: 180,
              decoration: BoxDecoration(
                color: AppTheme.surfaceMutedColor.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.photo_camera_outlined,
                      size: 42,
                      color: AppTheme.primaryColor,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Фото товара не добавлено',
                      style: TextStyle(color: AppTheme.mutedTextColor),
                    ),
                  ],
                ),
              ),
            )
          : ClipRRect(
              key: ValueKey(_imagePath),
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(_imagePath),
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 180,
                  color: AppTheme.surfaceMutedColor,
                  child: const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      size: 42,
                      color: AppTheme.mutedTextColor,
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final generatedProduct = _generatedProduct;
    final currentUser = context.watch<AuthProvider>().currentUser;
    final canCreateProducts = currentUser?.role.canCreateProducts ?? false;

    if (!canCreateProducts) {
      return Scaffold(
        appBar: AppBar(title: const Text('Добавление товара')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AppFadeSlide(
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 52,
                        color: AppTheme.warningColor,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Недостаточно прав',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Создавать товары может только администратор. Текущая роль: ${currentUser?.role.label ?? 'не определена'}.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.mutedTextColor,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Добавление товара')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppFadeSlide(
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Данные о товаре',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textColor,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Название',
                            prefixIcon: Icon(Icons.inventory_2_outlined),
                          ),
                          onChanged: (_) => _resetGeneratedState(),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Введите название товара';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Описание',
                            prefixIcon: Icon(Icons.description_outlined),
                            alignLabelWithHint: true,
                          ),
                          onChanged: (_) => _resetGeneratedState(),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Введите описание товара';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _categoryController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Категория',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                          onChanged: (_) => _resetGeneratedState(),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Введите категорию';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _quantityController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Количество',
                            prefixIcon: Icon(Icons.numbers_outlined),
                          ),
                          onChanged: (_) => _resetGeneratedState(),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Введите количество';
                            }
                            final quantity = int.tryParse(value.trim());
                            if (quantity == null || quantity <= 0) {
                              return 'Количество должно быть больше 0';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Фото товара',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildPhotoPreview(),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _openCamera,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text(
                            _imagePath.isEmpty
                                ? 'Открыть камеру'
                                : 'Переснять фото',
                          ),
                        ),
                        if (_imagePath.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _removePhoto,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Удалить фото'),
                          ),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: _generateQrCode,
                          icon: const Icon(Icons.qr_code_2_rounded),
                          label: const Text('Сгенерировать QR-код'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (generatedProduct != null) ...[
              const SizedBox(height: 16),
              AppFadeSlide(
                key: ValueKey(generatedProduct.id),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Сгенерированный QR-код',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'ID: ${generatedProduct.id}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.mutedTextColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderColor),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: PrettyQrView.data(
                                data: generatedProduct.toQrData(),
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
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceMutedColor.withValues(
                              alpha: 0.7,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                generatedProduct.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(generatedProduct.description),
                              const SizedBox(height: 10),
                              Text('Категория: ${generatedProduct.category}'),
                              Text('Количество: ${generatedProduct.quantity}'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _isSaved ? null : _saveProduct,
                          icon: Icon(
                            _isSaved
                                ? Icons.check_circle_outline
                                : Icons.save_outlined,
                          ),
                          label: Text(
                            _isSaved
                                ? 'Товар уже сохранен'
                                : 'Сохранить товар',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _CameraPermissionState {
  checking,
  denied,
  permanentlyDenied,
  ready,
  error,
}

class ProductCameraScreen extends StatefulWidget {
  const ProductCameraScreen({super.key});

  @override
  State<ProductCameraScreen> createState() => _ProductCameraScreenState();
}

class _ProductCameraScreenState extends State<ProductCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  _CameraPermissionState _permissionState = _CameraPermissionState.checking;
  String? _cameraError;
  bool _isCapturing = false;
  bool _isInitializingCamera = false;
  int _cameraIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestPermissionAndInitCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeCameraController();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) {
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _disposeCameraController();
      return;
    }

    if (state == AppLifecycleState.resumed &&
        _permissionState == _CameraPermissionState.ready &&
        _controller == null &&
        !_isInitializingCamera) {
      _initializeCamera(selectedIndex: _cameraIndex);
    }
  }

  Future<void> _disposeCameraController() async {
    final controller = _controller;
    _controller = null;

    if (controller != null) {
      try {
        await controller.dispose();
      } catch (_) {}
    }
  }

  Future<void> _requestPermissionAndInitCamera() async {
    if (_isInitializingCamera) {
      return;
    }

    setState(() {
      _permissionState = _CameraPermissionState.checking;
      _cameraError = null;
    });

    var status = await Permission.camera.status;
    if (!status.isGranted) {
      status = await Permission.camera.request();
    }

    if (!mounted) {
      return;
    }

    if (status.isGranted) {
      await _initializeCamera(selectedIndex: _cameraIndex);
      return;
    }

    setState(() {
      _permissionState = status.isPermanentlyDenied || status.isRestricted
          ? _CameraPermissionState.permanentlyDenied
          : _CameraPermissionState.denied;
    });
  }

  Future<void> _initializeCamera({int selectedIndex = 0}) async {
    if (_isInitializingCamera) {
      return;
    }

    _isInitializingCamera = true;

    try {
      await _disposeCameraController();

      final cameras = await availableCameras();
      if (!mounted) {
        return;
      }

      if (cameras.isEmpty) {
        setState(() {
          _permissionState = _CameraPermissionState.error;
          _cameraError = 'Камера не найдена на устройстве.';
        });
        return;
      }

      final safeIndex = selectedIndex.clamp(0, cameras.length - 1);
      final controller = CameraController(
        cameras[safeIndex],
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      _controller = controller;
      _cameras = cameras;
      _cameraIndex = safeIndex;

      setState(() {
        _permissionState = _CameraPermissionState.ready;
        _cameraError = null;
      });
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _permissionState = _CameraPermissionState.error;
        _cameraError = _cameraErrorMessage(error);
      });
    } on Object {
      if (!mounted) {
        return;
      }

      setState(() {
        _permissionState = _CameraPermissionState.error;
        _cameraError = 'Не удалось открыть камеру.';
      });
    } finally {
      _isInitializingCamera = false;
    }
  }

  String _cameraErrorMessage(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
        return 'Доступ к камере запрещен.';
      case 'CameraAccessDeniedWithoutPrompt':
        return 'Доступ к камере отключен. Разрешите его в настройках.';
      case 'CameraAccessRestricted':
        return 'Доступ к камере ограничен.';
      case 'AudioAccessDenied':
        return 'Нет доступа к микрофону.';
      default:
        return 'Не удалось открыть камеру.';
    }
  }

  Future<void> _takePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing ||
        _isInitializingCamera) {
      return;
    }

    setState(() {
      _isCapturing = true;
    });

    try {
      final photo = await controller.takePicture();
      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(photo.path);
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_cameraErrorMessage(error))));
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializingCamera || _isCapturing) {
      return;
    }

    final nextIndex = (_cameraIndex + 1) % _cameras.length;
    await _initializeCamera(selectedIndex: nextIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Фото товара'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Padding(padding: const EdgeInsets.all(16), child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    switch (_permissionState) {
      case _CameraPermissionState.checking:
        return const Center(child: CircularProgressIndicator());

      case _CameraPermissionState.denied:
        return _buildInfoCard(
          title: 'Нет доступа к камере',
          message: 'Разрешите доступ к камере, чтобы сделать фото товара.',
          buttonText: 'Запросить доступ снова',
          onPressed: _requestPermissionAndInitCamera,
        );

      case _CameraPermissionState.permanentlyDenied:
        return _buildInfoCard(
          title: 'Доступ к камере отключен',
          message: 'Откройте настройки приложения и включите доступ к камере.',
          buttonText: 'Открыть настройки',
          onPressed: () async {
            await openAppSettings();
          },
        );

      case _CameraPermissionState.error:
        return _buildInfoCard(
          title: 'Не удалось открыть камеру',
          message: _cameraError ?? 'Произошла ошибка при запуске камеры.',
          buttonText: 'Попробовать снова',
          onPressed: _requestPermissionAndInitCamera,
        );

      case _CameraPermissionState.ready:
        final controller = _controller;
        if (controller == null || !controller.value.isInitialized) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio,
                      child: CameraPreview(controller),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (_cameras.length > 1)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (_isCapturing || _isInitializingCamera)
                          ? null
                          : _switchCamera,
                      icon: const Icon(Icons.cameraswitch_outlined),
                      label: const Text('Сменить камеру'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: (_isCapturing || _isInitializingCamera)
                        ? null
                        : _takePhoto,
                    icon: _isCapturing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.camera_alt_outlined),
                    label: Text(
                      _isCapturing
                          ? 'Сохраняем...'
                          : _isInitializingCamera
                          ? 'Подключаем камеру...'
                          : 'Сделать фото',
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
    }
  }

  Widget _buildInfoCard({
    required String title,
    required String message,
    required String buttonText,
    required Future<void> Function() onPressed,
  }) {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.photo_camera_outlined,
                size: 52,
                color: AppTheme.warningColor,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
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
              ElevatedButton(onPressed: onPressed, child: Text(buttonText)),
            ],
          ),
        ),
      ),
    );
  }
}
