// lib/services/api_client.dart
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../config/app_config.dart';
import 'api_exception.dart';

/// Cliente HTTP simple con helpers para JSON y token opcional.
class ApiClient {
  ApiClient(
      {http.Client? httpClient, Future<String?> Function()? tokenProvider})
      : _http = httpClient ?? http.Client(),
        _tokenProvider = tokenProvider;

  final http.Client _http;
  final Future<String?> Function()? _tokenProvider;

  Uri _buildUri(String path, [Map<String, dynamic>? query]) {
    final base = AppConfig.apiBaseUrl.endsWith('/')
        ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
        : AppConfig.apiBaseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$normalizedPath').replace(
      queryParameters: query?.map((k, v) => MapEntry(k, '$v')),
    );
  }

  Future<Map<String, String>> _buildHeaders(
      {Map<String, String>? extra}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    if (_tokenProvider != null) {
      final token = await _tokenProvider();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    if (extra != null) headers.addAll(extra);
    return headers;
  }

  Future<dynamic> get(String path,
      {Map<String, dynamic>? query, Map<String, String>? headers}) async {
    final uri = _buildUri(path, query);
    final hdrs = await _buildHeaders(extra: headers);
    final res = await _http
        .get(uri, headers: hdrs)
        .timeout(const Duration(milliseconds: AppConfig.requestTimeoutMs));

    if (kDebugMode) {
      // ignore: avoid_print
      print('[ApiClient] GET $uri');
      // ignore: avoid_print
      print('[ApiClient] Headers: $hdrs');
      // ignore: avoid_print
      print('[ApiClient] Response status: ${res.statusCode}');
      // ignore: avoid_print
      print('[ApiClient] Response body: ${res.body}');
    }

    return _handleResponse(res);
  }

  Future<dynamic> post(String path,
      {Object? body,
      Map<String, dynamic>? query,
      Map<String, String>? headers}) async {
    final uri = _buildUri(path, query);
    final hdrs = await _buildHeaders(extra: headers);
    if (kDebugMode) {
      // ignore: avoid_print
      print('[ApiClient] POST $uri');
      // ignore: avoid_print
      print('[ApiClient] Headers: $hdrs');
      // ignore: avoid_print
      print('[ApiClient] Body: ${body == null ? null : jsonEncode(body)}');
    }
    final res = await _http
        .post(uri, headers: hdrs, body: body == null ? null : jsonEncode(body))
        .timeout(const Duration(milliseconds: AppConfig.requestTimeoutMs));
    return _handleResponse(res);
  }

  Future<dynamic> put(String path,
      {Object? body,
      Map<String, dynamic>? query,
      Map<String, String>? headers}) async {
    final uri = _buildUri(path, query);
    final res = await _http
        .put(uri,
            headers: await _buildHeaders(extra: headers),
            body: body == null ? null : jsonEncode(body))
        .timeout(const Duration(milliseconds: AppConfig.requestTimeoutMs));
    return _handleResponse(res);
  }

  /// Send a PATCH request. Some backends expect PATCH for partial updates.
  Future<dynamic> patch(String path,
      {Object? body,
      Map<String, dynamic>? query,
      Map<String, String>? headers}) async {
    final uri = _buildUri(path, query);
    final hdrs = await _buildHeaders(extra: headers);
    if (kDebugMode) {
      // ignore: avoid_print
      print('[ApiClient] PATCH $uri');
      // ignore: avoid_print
      print('[ApiClient] Headers: $hdrs');
      // ignore: avoid_print
      print('[ApiClient] Body: ${body == null ? null : jsonEncode(body)}');
    }
    final res = await _http
        .patch(uri, headers: hdrs, body: body == null ? null : jsonEncode(body))
        .timeout(const Duration(milliseconds: AppConfig.requestTimeoutMs));
    return _handleResponse(res);
  }

  Future<dynamic> delete(String path,
      {Object? body,
      Map<String, dynamic>? query,
      Map<String, String>? headers}) async {
    final uri = _buildUri(path, query);
    final res = await _http
        .delete(uri,
            headers: await _buildHeaders(extra: headers),
            body: body == null ? null : jsonEncode(body))
        .timeout(const Duration(milliseconds: AppConfig.requestTimeoutMs));
    return _handleResponse(res);
  }

  dynamic _handleResponse(http.Response res) {
    final contentType = res.headers['content-type'] ?? '';
    final isJson = contentType.contains('application/json');
    final decoded =
        res.body.isEmpty ? null : (isJson ? jsonDecode(res.body) : res.body);

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded;
    }

    final message =
        _extractErrorMessage(decoded) ?? 'Error HTTP ${res.statusCode}';
    throw ApiException(
        statusCode: res.statusCode, message: message, body: decoded);
  }

  String? _extractErrorMessage(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      for (final key in const ['message', 'error', 'detail']) {
        final val = decoded[key];
        if (val is String && val.isNotEmpty) return val;
      }
    }
    return null;
  }

  /// Sube un archivo usando multipart/form-data.
  /// [path] es la ruta del endpoint.
  /// [fileFieldName] es el nombre del campo (ej: "image").
  /// [fileBytes] son los bytes del archivo.
  /// [fileName] es el nombre del archivo remoto.
  /// [fields] son campos adicionales form-data.
  Future<dynamic> uploadFileBytes(
    String path, {
    required String fileFieldName,
    required List<int> fileBytes,
    required String fileName,
    MediaType? contentType,
    Map<String, String>? fields,
    Map<String, dynamic>? query,
  }) async {
    final uri = _buildUri(path, query);
    final request = http.MultipartRequest('POST', uri);

    // Debug logging
    if (kDebugMode) {
      // ignore: avoid_print
      print('[ApiClient] Upload URL: $uri');
      // ignore: avoid_print
      print(
          '[ApiClient] File: $fileName (${fileBytes.length} bytes = ${(fileBytes.length / 1024).toStringAsFixed(2)} KB)');
    }

    // Headers (sin Content-Type, MultipartRequest lo pone automáticamente)
    final headers = <String, String>{'Accept': 'application/json'};
    if (_tokenProvider != null) {
      final token = await _tokenProvider();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    request.headers.addAll(headers);
    if (kDebugMode) {
      // ignore: avoid_print
      print('[ApiClient] Headers: ${request.headers}');
    }

    // Archivo desde bytes (funciona en web y móvil)
    request.files.add(http.MultipartFile.fromBytes(
      fileFieldName,
      fileBytes,
      filename: fileName,
      contentType: contentType,
    ));

    // Campos adicionales
    if (fields != null) {
      request.fields.addAll(fields);
    }

    if (kDebugMode) {
      // ignore: avoid_print
      print(
          '[ApiClient] Fields: ${request.fields.isEmpty ? '{}' : request.fields}');
      final filesInfo = request.files
          .map((f) => '${f.field}=${f.filename} (${f.length} bytes)')
          .join(', ');
      // ignore: avoid_print
      print('[ApiClient] Files: [${filesInfo.isEmpty ? 'none' : filesInfo}]');
    }

    if (kDebugMode) {
      // ignore: avoid_print
      print('[ApiClient] Sending request...');
    }

    final streamedRes = await request
        .send()
        .timeout(const Duration(milliseconds: AppConfig.requestTimeoutMs));

    if (kDebugMode) {
      // ignore: avoid_print
      print('[ApiClient] Response status: ${streamedRes.statusCode}');
    }

    final res = await http.Response.fromStream(streamedRes);

    return _handleResponse(res);
  }
}
