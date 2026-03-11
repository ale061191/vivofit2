import 'package:flutter/foundation.dart';
import '../models/user.dart';
import 'insforge_client.dart';

/// Servicio de autenticación para InsForge
class InsForgeAuthService extends ChangeNotifier {
  final InsForgeClient _client;
  User? _currentUser;
  bool _isLoading = false;
  String? _error;

  InsForgeAuthService(this._client);

  // Getters
  User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _currentUser != null;

  /// Registra un nuevo usuario
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      debugPrint('Intentando registrar usuario: $email');
      // 1. Crear usuario en InsForge Auth
      final response = await _client.post('/api/auth/users', {
        'email': email,
        'password': password,
        'options': {
          'data': {
            'name': name,
          },
        }
      });

      // Si la respuesta es null o tiene un error de 'User already exists',
      // intentaremos hacer login directamente para ver si podemos entrar.
      if (response == null || response['error'] != null) {
        final String errorMsg =
            response?['error']?.toString().toLowerCase() ?? '';
        debugPrint('Error en registro (Response): $errorMsg');

        if (errorMsg.contains('user already exists') ||
            errorMsg.contains('already exists')) {
          debugPrint(
              'El usuario ya existe según la API, intentando login directo...');
          return await login(email: email, password: password, name: name);
        }

        _setError(response?['error'] ?? 'Error al crear usuario');
        return false;
      }

      debugPrint('Registro exitoso, API no dio error. Iniciando sesión...');
      // 2. Iniciar sesión luego de crear la cuenta
      return await login(email: email, password: password, name: name);
    } catch (e) {
      final errorStr = e.toString().toLowerCase();
      debugPrint('Excepción en registro: $errorStr');
      if (errorStr.contains('user already exists') ||
          errorStr.contains('already exists')) {
        debugPrint(
            'El usuario ya existe según excepción, intentando login directo...');
        return await login(email: email, password: password, name: name);
      }
      _setError('Error al registrar usuario: $e');
      return false;
    } finally {
      if (!_isLoading) {
        _setLoading(false);
      }
    }
  }

  /// Inicia sesión con email y contraseña
  Future<bool> login({
    required String email,
    required String password,
    String? name, // Opcional para cuando venimos de register
  }) async {
    _setLoading(true);
    _setError(null);

    try {
      final response = await _client.post('/api/auth/sessions', {
        'email': email,
        'password': password,
      });

      // InsForge no envuelve la respuesta en 'session', sino que devuelve 'accessToken' y 'user' directamente
      if (response == null ||
          (response['accessToken'] == null && response['session'] == null)) {
        // Si no hay sesión pero tampoco un error explícito de try-catch, puede ser credenciales inválidas
        if (response != null && response['error'] != null) {
          final errorMsg = response['error'].toString();
          if (errorMsg.contains('Email verification required') ||
              errorMsg.contains('Email not confirmed')) {
            _setError('Email verification required');
            return false;
          }
          _setError(errorMsg);
        } else {
          _setError('Credenciales incorrectas o error en sesión');
        }
        return false;
      }

      // Soportar tanto formato InsForge directo (accessToken) como Supabase tradicional (session)
      final String jwt =
          response['accessToken'] ?? response['session']?['access_token'];
      final Map<String, dynamic> userData =
          response['user'] ?? response['session']?['user'] ?? {};

      // Configurar el JWT en el cliente para futuras peticiones
      _client.setJwt(jwt);

      // Crear el objeto User local
      _currentUser = User(
        id: userData['id'] ?? '',
        email: userData['email'] ?? '',
        name: name ??
            userData['metadata']?['name'] ??
            userData['user_metadata']?['name'] ??
            'Usuario',
        createdAt: DateTime.tryParse(
                userData['createdAt'] ?? userData['created_at'] ?? '') ??
            DateTime.now(),
      );

      notifyListeners();
      return true;
    } catch (e) {
      final errorMsg = e.toString();
      if (errorMsg.contains('Email verification required') ||
          errorMsg.contains('Email not confirmed')) {
        _setError('Email verification required');
      } else {
        _setError('Error al iniciar sesión: $errorMsg');
      }
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Cierra la sesión
  Future<void> logout() async {
    _setLoading(true);
    try {
      // En REST API, cerrar sesión suele ser borrar el token localmente
      // Si existe un endpoint específico lo llamaríamos aquí
      _client.setJwt(null);
      _currentUser = null;
      _error = null;
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // Métodos auxiliares
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String? error) {
    _error = error;
    if (error != null) {
      debugPrint('❌ InsForgeAuth Error: $error');
    }
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
