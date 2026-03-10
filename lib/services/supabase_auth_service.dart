import 'package:flutter/foundation.dart';
import 'package:vivofit/config/insforge_config.dart';
import 'package:vivofit/services/insforge_client.dart';

/// Servicio de autenticación con InsForge
/// Gestiona login, registro, sesión y cierre de sesión
class SupabaseAuthService extends ChangeNotifier {
  final InsForgeClient _client = InsForgeClient.instance;

  /// ID del usuario actual
  String? get currentUserId => _client.currentUserId;

  /// Verifica si hay un usuario autenticado
  bool get isAuthenticated => _client.isAuthenticated;

  /// Registrar nuevo usuario
  /// Retorna el ID del usuario si tiene éxito
  Future<String?> register({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final data = await _client.register(
        email: email,
        password: password,
        name: name,
      );

      // Guardar sesión si la respuesta incluye tokens
      await _client.saveRegistrationSession(data);

      final userId = (data['user']?['id'] ?? data['id']) as String?;
      if (userId == null) throw Exception('Error al crear usuario');

      debugPrint('🔐 Usuario registrado: $userId');

      // Crear perfil en tabla users
      try {
        await _client.createRecords(InsForgeConfig.usersTable, [
          {
            'id': userId,
            'email': email,
            'name': name,
          }
        ]);
        debugPrint('✅ Perfil de usuario creado en tabla users');
      } catch (insertError) {
        debugPrint('❌ Error al crear perfil: $insertError');
        await _client.signOut();
        throw Exception(
            'Error al crear perfil. Intenta nuevamente.');
      }

      notifyListeners();
      return userId;
    } on InsForgeException catch (e) {
      debugPrint('Error InsForge en registro: ${e.message}');
      throw Exception('Error al registrar: ${e.message}');
    } catch (e) {
      debugPrint('Error en registro: $e');
      rethrow;
    }
  }

  /// Iniciar sesión
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    try {
      await _client.signIn(email: email, password: password);
      notifyListeners();
      return true;
    } on InsForgeException catch (e) {
      debugPrint('Error InsForge en login: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('Error en login: $e');
      return false;
    }
  }

  /// Cerrar sesión
  Future<void> logout() async {
    try {
      await _client.signOut();
      notifyListeners();
    } catch (e) {
      debugPrint('Error al cerrar sesión: $e');
      throw Exception('Error al cerrar sesión');
    }
  }

  /// Recuperar contraseña
  Future<bool> resetPassword(String email) async {
    try {
      await _client.sendPasswordReset(email);
      return true;
    } catch (e) {
      debugPrint('Error al recuperar contraseña: $e');
      return false;
    }
  }

  /// Verificar si el email ya está registrado
  Future<bool> emailExists(String email) async {
    try {
      final records = await _client.queryRecords(
        InsForgeConfig.usersTable,
        filters: {'email': 'eq.$email'},
        limit: 1,
        select: 'id',
      );
      return records.isNotEmpty;
    } catch (e) {
      debugPrint('Error al verificar email: $e');
      return false;
    }
  }
}
