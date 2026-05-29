import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';

class FirebaseService {
  FirebaseService._();

  static final FirebaseService instance = FirebaseService._();

  final Connectivity _connectivity = Connectivity();
  bool _initializationTried = false;
  bool _initialized = false;

  Future<bool> initialize() async {
    if (_initialized || Firebase.apps.isNotEmpty) {
      _initialized = true;
      return true;
    }

    if (_initializationTried) {
      return _initialized;
    }

    _initializationTried = true;

    try {
      await Firebase.initializeApp();
      _initialized = true;
    } on Object {
      _initialized = false;
    }

    return _initialized;
  }

  Future<bool> get canUseCloud async {
    if (!await initialize()) {
      return false;
    }

    final results = await _connectivity.checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }
}
