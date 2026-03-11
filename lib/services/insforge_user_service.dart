import 'package:flutter/foundation.dart';
import '../models/user.dart';
import 'insforge_client.dart';

/// Servicio para manejar datos de usuario en InsForge
class InsForgeUserService extends ChangeNotifier {
  final InsForgeClient _client;
  User? _user;
  bool _isLoading = false;
  String? _error;

  InsForgeUserService(this._client);

  // Getters
  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Obtiene los datos del usuario actual desde la base de datos
  /// Si no existe y se provee [fallbackAuthUser], lo crea automáticamente.
  Future<User?> getCurrentUser(String userId, {User? fallbackAuthUser}) async {
    _setLoading(true);
    _setError(null);

    try {
      // PostgREST: /users?id=eq.<userId>
      final response = await _client.get(
        '/api/rest/v1/users',
        queryParams: {'id': 'eq.$userId', 'select': '*'},
      );

      if (response != null && response is List && response.isNotEmpty) {
        final userData = response.first;
        _user = User(
          id: userData['id'],
          name: userData['name'],
          email: userData['email'],
          phone: userData['phone'],
          photoUrl: userData['photo_url'],
          height: userData['height']?.toDouble(),
          weight: userData['weight']?.toDouble(),
          age: userData['age'],
          gender: userData['gender'],
          location: userData['location'],
          createdAt:
              DateTime.tryParse(userData['created_at'] ?? '') ?? DateTime.now(),
        );
        notifyListeners();
        return _user;
      } else if (fallbackAuthUser != null) {
        // El usuario no existe en public.users, intentamos crearlo
        debugPrint('Usuario no encontrado en bd, creando perfil...');
        await _client.post('/api/rest/v1/users', {
          'id': fallbackAuthUser.id,
          'email': fallbackAuthUser.email,
          'name': fallbackAuthUser.name,
          'created_at': fallbackAuthUser.createdAt.toIso8601String(),
        });

        _user = fallbackAuthUser;
        notifyListeners();
        return _user;
      }
      return null;
    } catch (e) {
      _setError('Error al obtener perfil: $e');
      return null;
    } finally {
      _setLoading(false);
    }
  }

  /// Actualiza el perfil del usuario
  Future<bool> updateProfile(User user) async {
    _setLoading(true);
    _setError(null);

    try {
      final data = {
        'name': user.name,
        'phone': user.phone,
        'height': user.height,
        'weight': user.weight,
        'age': user.age,
        'gender': user.gender,
        'location': user.location,
        'updated_at': DateTime.now().toIso8601String(),
      };

      // PostgREST: PATCH /users?id=eq.<userId>
      await _client.patch(
        '/api/rest/v1/users',
        data,
        queryParams: {'id': 'eq.${user.id}'},
      );

      _user = user;
      notifyListeners();
      return true;
    } catch (e) {
      _setError('Error al actualizar perfil: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Establece el usuario actual manualmente (por ejemplo, tras el login)
  void setUser(User user) {
    _user = user;
    notifyListeners();
  }

  // Métodos auxiliares
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String? error) {
    _error = error;
    if (error != null) {
      debugPrint('❌ InsForgeUser Error: $error');
    }
    notifyListeners();
  }
}
