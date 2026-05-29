import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../models/user.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repository = AuthRepository();

  User? _currentUser;
  bool _isLoading = false;

  User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _currentUser != null;

  Future<String?> login(String email, String password) async {
    final error = _validateLogin(email, password);
    if (error != null) {
      return error;
    }

    _setLoading(true);

    try {
      final user = await _repository.login(email, password);
      if (user == null) {
        return 'Пользователь с такими данными не найден';
      }

      _currentUser = user;
      notifyListeners();
      return null;
    } finally {
      _setLoading(false);
    }
  }

  Future<String?> register(
    String name,
    String email,
    String password,
    String confirmPassword,
  ) async {
    final error = _validateRegistration(name, email, password, confirmPassword);
    if (error != null) {
      return error;
    }

    _setLoading(true);

    try {
      if (await _repository.userExists(email)) {
        return 'Пользователь с таким email уже существует';
      }

      _currentUser = await _repository.register(
        name: name,
        email: email,
        password: password,
        role: UserRole.worker,
      );
      notifyListeners();
      return null;
    } finally {
      _setLoading(false);
    }
  }

  void logout() {
    _currentUser = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    if (_isLoading == value) {
      return;
    }

    _isLoading = value;
    notifyListeners();
  }

  String? _validateLogin(String email, String password) {
    if (email.trim().isEmpty) return 'Введите email';
    if (!_isValidEmail(email)) return 'Некорректный формат email';
    if (password.isEmpty) return 'Введите пароль';
    if (password.length < 6) {
      return 'Пароль должен содержать минимум 6 символов';
    }
    return null;
  }

  String? _validateRegistration(
    String name,
    String email,
    String password,
    String confirmPassword,
  ) {
    if (name.trim().isEmpty) return 'Введите имя';
    if (name.trim().length < 2) return 'Имя должно содержать минимум 2 символа';
    if (email.trim().isEmpty) return 'Введите email';
    if (!_isValidEmail(email)) return 'Некорректный формат email';
    if (password.isEmpty) return 'Введите пароль';
    if (password.length < 6) {
      return 'Пароль должен содержать минимум 6 символов';
    }
    if (password != confirmPassword) return 'Пароли не совпадают';
    return null;
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
  }
}
