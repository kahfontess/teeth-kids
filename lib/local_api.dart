import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'domain.dart';

class DentalApiError implements Exception {
  final String message;
  const DentalApiError(this.message);
  @override
  String toString() => message;
}

class LocalDentalApi implements DentalService {
  final http.Client _client;
  final Uri base;
  String? _token;
  LocalDentalApi({http.Client? client, String? address})
    : _client = client ?? http.Client(),
      base = _address(address);
  static Uri _address(String? address) {
    const configured = String.fromEnvironment('TEETH_API_URL');
    final fallback = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:18091'
        : 'http://127.0.0.1:18091';
    final uri = Uri.parse(
      address ?? (configured.isNotEmpty ? configured : fallback),
    );
    if (uri.scheme != 'http' ||
        !['localhost', '127.0.0.1', '10.0.2.2', '::1'].contains(uri.host) ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw const DentalApiError(
        'Configure o endereço da API local de testes.',
      );
    }
    return uri;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, [
    Map<String, Object>? body,
  ]) async {
    try {
      final request = http.Request(method, base.resolve(endpoint));
      request.headers['Content-Type'] = 'application/json';
      if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
      if (body != null) request.body = jsonEncode(body);
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
      if (response.body.length > 1024 * 1024) {
        throw const DentalApiError('Resposta inválida da API local.');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        throw DentalApiError(
          data['error'] is String
              ? data['error'] as String
              : 'Não foi possível concluir.',
        );
      }
      return data;
    } on DentalApiError {
      rethrow;
    } catch (_) {
      throw const DentalApiError(
        'Não foi possível conectar à API local. Confira se o servidor está aberto e tente novamente.',
      );
    }
  }

  @override
  String newSubmissionId() =>
      base64UrlEncode(List.generate(18, (_) => Random.secure().nextInt(256)))
          .replaceAll('=', '');
  @override
  Future<void> signIn() async {
    final data = await _request('POST', '/api/sessions', {});
    if (data['environment'] != 'local-test' || data['token'] is! String) {
      throw const DentalApiError('A API deve ser a versão local de testes.');
    }
    _token = data['token'] as String;
  }

  @override
  Future<void> signOut() async {
    try {
      if (_token != null) await _request('DELETE', '/api/session');
    } finally {
      _token = null;
    }
  }

  @override
  Future<RequestReceipt> submit(RequestDraft draft) async =>
      RequestReceipt.fromJson(
        (await _request('POST', '/api/requests', draft.toJson()))['request']
            as Map<String, dynamic>,
      );
  @override
  Future<List<Dentist>> listDentists() async =>
      ((await _request('GET', '/api/dentists'))['dentists'] as List)
          .map((item) => Dentist.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
  @override
  Future<void> selectDentist(String requestId, String dentistId) async {
    await _request('POST', '/api/requests/$requestId/selection', {
      'dentistId': dentistId,
    });
  }

  @override
  Future<void> review(String requestId, FeedbackDraft feedback) async {
    await _request(
      'POST',
      '/api/requests/$requestId/review',
      feedback.toJson(),
    );
  }
}
