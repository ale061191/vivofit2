import 'package:flutter/foundation.dart';
import 'package:vivofit/config/insforge_config.dart';
import 'package:vivofit/models/user.dart' as app_user;
import 'package:vivofit/services/insforge_client.dart';

/// Servicio de gestión de usuarios con InsForge
/// Maneja perfil de usuario, IMC y datos personales
class SupabaseUserService extends ChangeNotifier {
  final InsForgeClient _client = InsForgeClient.instance;

  app_user.User? _currentUser;
  bool _isLoading = false;

  app_user.User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;

  /// Obtener perfil de un usuario específico por ID
  Future<app_user.User?> getUserProfile(String userId) async {
    try {
      final records = await _client.queryRecords(
        InsForgeConfig.usersTable,
        filters: {'id': 'eq.$userId'},
        limit: 1,
      );

      if (records.isEmpty) {
        debugPrint('⚠️ Usuario $userId no encontrado');
        return null;
      }

      return _userFromData(records.first);
    } catch (e) {
      debugPrint('❌ Error al obtener perfil de usuario $userId: $e');
      return null;
    }
  }

  /// Obtener datos del usuario actual
  Future<app_user.User?> getCurrentUser() async {
    try {
      _isLoading = true;
      notifyListeners();

      final userId = _client.currentUserId;
      if (userId == null) {
        debugPrint('❌ No hay usuario autenticado');
        _currentUser = null;
        return null;
      }

      debugPrint('✅ Usuario autenticado: $userId');

      final records = await _client.queryRecords(
        InsForgeConfig.usersTable,
        filters: {'id': 'eq.$userId'},
        limit: 1,
      );

      if (records.isEmpty) {
        debugPrint('⚠️ Usuario no encontrado en tabla users, creando...');
        // Obtener email del token actual
        final authData = await _client.getCurrentAuthUser();
        final email = authData['email'] as String? ?? '';
        final name = authData['name'] as String? ?? email.split('@')[0];

        await _client.createRecords(InsForgeConfig.usersTable, [
          {'id': userId, 'email': email, 'name': name}
        ]);

        final newRecords = await _client.queryRecords(
          InsForgeConfig.usersTable,
          filters: {'id': 'eq.$userId'},
          limit: 1,
        );

        _currentUser =
            newRecords.isNotEmpty ? _userFromData(newRecords.first) : null;
      } else {
        _currentUser = _userFromData(records.first);
      }

      debugPrint(
          '✅ Usuario cargado: ${_currentUser?.name} (${_currentUser?.email})');
      return _currentUser;
    } catch (e) {
      debugPrint('❌ Error al obtener usuario: $e');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Actualizar perfil del usuario
  Future<bool> updateProfile({
    String? name,
    String? phone,
    double? height,
    double? weight,
    int? age,
    String? gender,
    String? location,
  }) async {
    try {
      final userId = _client.currentUserId;
      if (userId == null) {
        debugPrint('❌ No hay usuario autenticado para actualizar');
        return false;
      }

      debugPrint('🔍 Verificando existencia de usuario: $userId');

      final existing = await _client.queryRecords(
        InsForgeConfig.usersTable,
        filters: {'id': 'eq.$userId'},
        limit: 1,
        select: 'id,email,name',
      );

      final Map<String, dynamic> data = {};
      if (name != null) data['name'] = name;
      if (phone != null) data['phone'] = phone;
      if (height != null) data['height'] = height;
      if (weight != null) data['weight'] = weight;
      if (age != null) data['age'] = age;
      if (gender != null) data['gender'] = gender;
      if (location != null) data['location'] = location;

      debugPrint('📝 Datos a guardar: $data');

      if (existing.isEmpty) {
        debugPrint(
            '⚠️ Usuario existe en Auth pero NO en tabla users — creando...');
        final authData = await _client.getCurrentAuthUser();
        final email = authData['email'] as String? ?? '';
        data['id'] = userId;
        data['email'] = email;
        data['name'] ??= email.split('@')[0];
        await _client.createRecords(InsForgeConfig.usersTable, [data]);
        debugPrint('✅ Perfil creado exitosamente (recuperación de error)');
      } else {
        debugPrint('✏️ Usuario existe en tabla users, actualizando...');
        await _client.updateRecords(
          InsForgeConfig.usersTable,
          data,
          filters: {'id': 'eq.$userId'},
        );
        debugPrint('✅ Perfil actualizado exitosamente');
      }

      await getCurrentUser();

      debugPrint(
          '✅ Usuario recargado: ${_currentUser?.name}, edad: ${_currentUser?.age}');
      return true;
    } catch (e, stackTrace) {
      debugPrint('❌ Error al actualizar perfil: $e');
      debugPrint('📍 Stack trace: $stackTrace');
      return false;
    }
  }

  /// Calcular y guardar IMC
  Future<double?> calculateAndSaveBMI() async {
    try {
      if (_currentUser == null) await getCurrentUser();

      if (_currentUser?.height == null || _currentUser?.weight == null) {
        return null;
      }

      final heightInMeters = _currentUser!.height! / 100;
      final bmi = _currentUser!.weight! / (heightInMeters * heightInMeters);

      await _client.createRecords(InsForgeConfig.bmiHistoryTable, [
        {
          'user_id': _client.currentUserId,
          'bmi_value': bmi,
          'weight': _currentUser!.weight,
          'height': _currentUser!.height,
          'total_calories_burned': 0,
        }
      ]);

      return bmi;
    } catch (e) {
      debugPrint('Error al calcular IMC: $e');
      return null;
    }
  }

  /// Obtener historial de IMC
  Future<List<Map<String, dynamic>>> getBMIHistory({int limit = 30}) async {
    try {
      final userId = _client.currentUserId;
      if (userId == null) return [];

      return await _client.queryRecords(
        InsForgeConfig.bmiHistoryTable,
        filters: {'userId': 'eq.$userId'},
        order: 'recordedAt.desc',
        limit: limit,
      );
    } catch (e) {
      debugPrint('Error al obtener historial de IMC: $e');
      return [];
    }
  }

  /// Convertir datos de InsForge a modelo User
  /// InsForge devuelve campos en camelCase
  app_user.User _userFromData(Map<String, dynamic> data) {
    return app_user.User(
      id: (data['id'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      name: (data['name'] as String?) ?? '',
      phone: data['phone'] as String?,
      photoUrl: data['photoUrl'] as String? ?? data['photo_url'] as String?,
      height: (data['height'] as num?)?.toDouble(),
      weight: (data['weight'] as num?)?.toDouble(),
      age: data['age'] as int?,
      gender: data['gender'] as String?,
      location: data['location'] as String?,
      createdAt: data['createdAt'] != null
          ? DateTime.tryParse(data['createdAt'] as String)
          : data['created_at'] != null
              ? DateTime.tryParse(data['created_at'] as String)
              : null,
    );
  }

  /// Limpiar datos del usuario
  void clearUser() {
    _currentUser = null;
    notifyListeners();
  }
}
