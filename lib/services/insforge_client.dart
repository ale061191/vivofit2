import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vivofit/config/insforge_config.dart';

/// Cliente HTTP base para InsForge REST API
/// Gestiona tokens, headers y métodos CRUD reutilizables
class InsForgeClient {
  static InsForgeClient? _instance;
  static InsForgeClient get instance => _instance ??= InsForgeClient._();

  InsForgeClient._();

  // Claves para SharedPreferences
  static const String _accessTokenKey = 'insforge_access_token';
  static const String _refreshTokenKey = 'insforge_refresh_token';
  static const String _userIdKey = 'insforge_user_id';

  String? _accessToken;
  String? _refreshToken;
  String? _currentUserId;

  String? get accessToken => _accessToken;
  String? get currentUserId => _currentUserId;
  bool get isAuthenticated => _accessToken != null;

  /// Inicializar cliente y restaurar sesión guardada
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(_accessTokenKey);
    _refreshToken = prefs.getString(_refreshTokenKey);
    _currentUserId = prefs.getString(_userIdKey);
    debugPrint(
        '🔑 InsForgeClient inicializado. Autenticado: $isAuthenticated');
  }

  /// Guardar tokens en SharedPreferences
  Future<void> _saveSession({
    required String accessToken,
    required String? refreshToken,
    required String userId,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _currentUserId = userId;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessTokenKey, accessToken);
    if (refreshToken != null) {
      await prefs.setString(_refreshTokenKey, refreshToken);
    }
    await prefs.setString(_userIdKey, userId);
  }

  /// Limpiar sesión
  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    _currentUserId = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessTokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_userIdKey);
  }

  /// Headers base para requests autenticados
  Map<String, String> get _authHeaders => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_accessToken ?? InsForgeConfig.anonKey}',
      };

  /// Headers con anon key (sin autenticación)
  Map<String, String> get _anonHeaders => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${InsForgeConfig.anonKey}',
      };

  // ─── AUTH ────────────────────────────────────────────────────────────────

  /// Registrar nuevo usuario
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
  }) async {
    final response = await http.post(
      Uri.parse(
          '${InsForgeConfig.baseUrl}/api/auth/users?client_type=mobile'),
      headers: _anonHeaders,
      body: jsonEncode({'email': email, 'password': password, 'name': name}),
    );
    return _handleResponse(response);
  }

  /// Iniciar sesión
  Future<Map<String, dynamic>> signIn({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse(
          '${InsForgeConfig.baseUrl}/api/auth/sessions?client_type=mobile'),
      headers: _anonHeaders,
      body: jsonEncode({'email': email, 'password': password}),
    );
    final data = _handleResponse(response);

    // Guardar tokens automáticamente al hacer login
    if (data['accessToken'] != null && data['user'] != null) {
      await _saveSession(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String?,
        userId: data['user']['id'] as String,
      );
    }
    return data;
  }

  /// Cerrar sesión
  Future<void> signOut() async {
    try {
      await http.post(
        Uri.parse('${InsForgeConfig.baseUrl}/api/auth/logout'),
        headers: _authHeaders,
      );
    } catch (e) {
      debugPrint('Error al cerrar sesión en servidor: $e');
    }
    await clearSession();
  }

  /// Obtener usuario actual desde token
  Future<Map<String, dynamic>> getCurrentAuthUser() async {
    final response = await http.get(
      Uri.parse('${InsForgeConfig.baseUrl}/api/auth/sessions/current'),
      headers: _authHeaders,
    );
    return _handleResponse(response);
  }

  /// Enviar email de recuperación de contraseña
  Future<void> sendPasswordReset(String email) async {
    final response = await http.post(
      Uri.parse(
          '${InsForgeConfig.baseUrl}/api/auth/email/send-reset-password'),
      headers: _anonHeaders,
      body: jsonEncode({'email': email}),
    );
    _handleResponse(response);
  }

  /// Guardar sesión tras registro exitoso
  Future<void> saveRegistrationSession(Map<String, dynamic> data) async {
    if (data['accessToken'] != null && data['user'] != null) {
      await _saveSession(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String?,
        userId: data['user']['id'] as String,
      );
    }
  }

  // ─── DATABASE ────────────────────────────────────────────────────────────

  /// Consultar registros de una tabla
  Future<List<Map<String, dynamic>>> queryRecords(
    String tableName, {
    Map<String, String>? filters,
    String? order,
    int? limit,
    int? offset,
    String? select,
  }) async {
    final uri = Uri.parse(
        '${InsForgeConfig.baseUrl}/api/database/records/$tableName');
    final queryParams = <String, String>{};

    if (filters != null) queryParams.addAll(filters);
    if (order != null) queryParams['order'] = order;
    if (limit != null) queryParams['limit'] = limit.toString();
    if (offset != null) queryParams['offset'] = offset.toString();
    if (select != null) queryParams['select'] = select;

    final finalUri = uri.replace(queryParameters: queryParams);

    final response = await http.get(finalUri, headers: _authHeaders);
    final data = _handleResponse(response);

    if (data is List) {
      return List<Map<String, dynamic>>.from(data);
    }
    return [];
  }

  /// Crear uno o más registros
  Future<List<Map<String, dynamic>>> createRecords(
    String tableName,
    List<Map<String, dynamic>> records,
  ) async {
    final response = await http.post(
      Uri.parse(
          '${InsForgeConfig.baseUrl}/api/database/records/$tableName'),
      headers: {
        ..._authHeaders,
        'Prefer': 'return=representation',
      },
      body: jsonEncode(records),
    );
    final data = _handleResponse(response);
    if (data is List) {
      return List<Map<String, dynamic>>.from(data);
    }
    return [];
  }

  /// Actualizar registros que cumplan los filtros
  Future<List<Map<String, dynamic>>> updateRecords(
    String tableName,
    Map<String, dynamic> updates, {
    required Map<String, String> filters,
  }) async {
    final uri =
        Uri.parse('${InsForgeConfig.baseUrl}/api/database/records/$tableName')
            .replace(queryParameters: filters);

    final response = await http.patch(
      uri,
      headers: {
        ..._authHeaders,
        'Prefer': 'return=representation',
      },
      body: jsonEncode(updates),
    );
    final data = _handleResponse(response);
    if (data is List) {
      return List<Map<String, dynamic>>.from(data);
    }
    return [];
  }

  /// Eliminar registros que cumplan los filtros
  Future<void> deleteRecords(
    String tableName, {
    required Map<String, String> filters,
  }) async {
    final uri =
        Uri.parse('${InsForgeConfig.baseUrl}/api/database/records/$tableName')
            .replace(queryParameters: filters);

    final response = await http.delete(uri, headers: _authHeaders);

    if (response.statusCode != 204 &&
        response.statusCode != 200 &&
        response.statusCode != 201) {
      throw Exception(
          'Error al eliminar registros: ${response.statusCode} ${response.body}');
    }
  }

  // ─── STORAGE ─────────────────────────────────────────────────────────────

  /// Subir archivo a un bucket (método directo/local)
  Future<Map<String, dynamic>> uploadFile(
    String bucketName,
    String objectKey,
    List<int> fileBytes,
    String contentType,
  ) async {
    final request = http.MultipartRequest(
      'PUT',
      Uri.parse(
          '${InsForgeConfig.baseUrl}/api/storage/buckets/$bucketName/objects/$objectKey'),
    )
      ..headers['Authorization'] =
          'Bearer ${_accessToken ?? InsForgeConfig.anonKey}'
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        fileBytes,
        filename: objectKey,
      ));

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    return _handleResponse(response);
  }

  /// Obtener URL de descarga de un objeto
  Future<String> getDownloadUrl(
      String bucketName, String objectKey) async {
    final response = await http.post(
      Uri.parse(
          '${InsForgeConfig.baseUrl}/api/storage/buckets/$bucketName/objects/$objectKey/download-strategy'),
      headers: _authHeaders,
      body: jsonEncode({'expiresIn': 3600}),
    );
    final data = _handleResponse(response);
    return data['url'] as String;
  }

  // ─── FUNCTIONS ───────────────────────────────────────────────────────────

  /// Invocar una función serverless de InsForge
  Future<Map<String, dynamic>> invokeFunction(
    String functionName, {
    Map<String, dynamic>? body,
  }) async {
    final response = await http.post(
      Uri.parse('${InsForgeConfig.baseUrl}/api/functions/$functionName'),
      headers: _authHeaders,
      body: body != null ? jsonEncode(body) : null,
    );
    return _handleResponse(response);
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────

  /// Manejar respuesta HTTP y lanzar excepción en caso de error
  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return {};
      return jsonDecode(response.body);
    }

    String errorMessage = 'Error ${response.statusCode}';
    try {
      final errorBody = jsonDecode(response.body);
      errorMessage = errorBody['message'] as String? ?? errorMessage;
    } catch (_) {}

    debugPrint('❌ InsForge API error: $errorMessage (${response.statusCode})');
    throw InsForgeException(errorMessage, response.statusCode);
  }
}

/// Excepción personalizada para errores de InsForge
class InsForgeException implements Exception {
  final String message;
  final int statusCode;

  InsForgeException(this.message, this.statusCode);

  @override
  String toString() => 'InsForgeException($statusCode): $message';
}
