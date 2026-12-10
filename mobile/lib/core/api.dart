import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class ApiException implements Exception {
  ApiException(this.message, {this.code, this.status = 0, this.data});
  final String message;
  final String? code;
  final int status;
  final Json? data;
  @override
  String toString() => message;
}

class Api {
  Api(this.baseUrl);
  final String baseUrl;
  String? token;
  void Function()? onUnauthorized;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body ?? {});
  Future<dynamic> patch(String path, [Object? body]) => _send('PATCH', path, body: body ?? {});
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    var uri = Uri.parse('$baseUrl$path');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: {for (final e in query.entries) if (e.value != null) e.key: '${e.value}'});
    }
    final headers = <String, String>{
      'content-type': 'application/json',
      if (token != null) 'authorization': 'Bearer $token',
    };
    http.Response res;
    try {
      final enc = body == null ? null : jsonEncode(body);
      final f = switch (method) {
        'GET' => http.get(uri, headers: headers),
        'POST' => http.post(uri, headers: headers, body: enc),
        'PATCH' => http.patch(uri, headers: headers, body: enc),
        _ => http.delete(uri, headers: headers),
      };
      res = await f.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException('Server tidak merespons. Coba lagi.', code: 'NETWORK');
    } catch (_) {
      throw ApiException('Tidak dapat terhubung ke server. Periksa koneksi Anda.', code: 'NETWORK');
    }
    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    if (res.statusCode == 401 && token != null && map['code'] == 'UNAUTHORIZED') onUnauthorized?.call();
    throw ApiException(map['error']?.toString() ?? 'Terjadi kesalahan (${res.statusCode})', code: map['code']?.toString(), status: res.statusCode, data: map);
  }
}
