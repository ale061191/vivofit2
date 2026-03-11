import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_keys.dart';

/// Cliente base para interactuar con la REST API de InsForge (PostgREST)
class InsForgeClient {
  static final String _baseUrl = ApiKeys.insforgeBaseUrl;
  static final String _apiKey = ApiKeys.insforgeApiKey;

  String? _jwt;

  void setJwt(String? jwt) {
    _jwt = jwt;
  }

  Map<String, String> _getHeaders() {
    final headers = {'Content-Type': 'application/json', 'apikey': _apiKey};

    if (_jwt != null) {
      headers['Authorization'] = 'Bearer $_jwt';
    } else {
      // Si no hay JWT de usuario, usamos la API KEY como Authorization para operaciones anon
      headers['Authorization'] = 'Bearer $_apiKey';
    }

    return headers;
  }

  /// Realiza una petición GET a una tabla o endpoint
  Future<dynamic> get(String path, {Map<String, String>? queryParams}) async {
    final uri = Uri.parse(
      '$_baseUrl$path',
    ).replace(queryParameters: queryParams);

    final response = await http.get(uri, headers: _getHeaders());

    return _handleResponse(response);
  }

  /// Realiza una petición POST
  Future<dynamic> post(
    String path,
    dynamic body, {
    Map<String, String>? headers,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final combinedHeaders = _getHeaders()..addAll(headers ?? {});

    final response = await http.post(
      uri,
      headers: combinedHeaders,
      body: jsonEncode(body),
    );

    return _handleResponse(response);
  }

  /// Realiza una petición PATCH (Update)
  Future<dynamic> patch(
    String path,
    dynamic body, {
    Map<String, String>? queryParams,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl$path',
    ).replace(queryParameters: queryParams);

    final response = await http.patch(
      uri,
      headers: _getHeaders(),
      body: jsonEncode(body),
    );

    return _handleResponse(response);
  }

  dynamic _handleResponse(http.Response response) {
    final statusCode = response.statusCode;

    if (statusCode >= 200 && statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }

    // Si hay error, intentar extraer el mensaje
    try {
      final errorData = jsonDecode(response.body);
      throw InsForgeException(
        message:
            errorData['message'] ?? errorData['error'] ?? 'Error desconocido',
        statusCode: statusCode,
      );
    } catch (e) {
      if (e is InsForgeException) rethrow;
      throw InsForgeException(
        message: 'Error servidor: ${response.statusCode}',
        statusCode: statusCode,
      );
    }
  }
}

class InsForgeException implements Exception {
  final String message;
  final int statusCode;

  InsForgeException({required this.message, required this.statusCode});

  @override
  String toString() => message;
}
