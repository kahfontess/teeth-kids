import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teeth_kids_flutter/local_api.dart';
import 'package:teeth_kids_flutter/domain.dart';

void main() {
  test('cloud endpoints rejected before sending data', () {
    expect(
      () => LocalDentalApi(address: 'https://example.com'),
      throwsA(isA<DentalApiError>()),
    );
    expect(
      () => LocalDentalApi(address: 'http://127.0.0.1:18091/?token=x'),
      throwsA(isA<DentalApiError>()),
    );
  });
  test('session bearer, payload and logout follow API contract', () async {
    var step = 0;
    final api = LocalDentalApi(
      client: MockClient((request) async {
        step++;
        if (step == 1) {
          expect(request.url.path, '/api/sessions');
          return http.Response(
            jsonEncode({'environment': 'local-test', 'token': 'local-token'}),
            201,
          );
        }
        expect(request.headers['Authorization'], 'Bearer local-token');
        if (step == 2) {
          expect(request.url.path, '/api/requests');
          expect(
            jsonDecode(request.body)['submissionId'],
            'submission-test-001',
          );
          return http.Response(
            jsonEncode({
              'request': {'id': 'protocol-test', 'photoCount': 0},
            }),
            201,
          );
        }
        expect(request.method, 'DELETE');
        return http.Response('{}', 200);
      }),
    );
    await api.signIn();
    final receipt = await api.submit(
      RequestDraft(
        submissionId: 'submission-test-001',
        name: 'Teste',
        address: 'Rua fictícia',
        phone: '2025550100',
      ),
    );
    expect(receipt.id, 'protocol-test');
    await api.signOut();
    expect(step, 3);
  });
  test(
    'server rejection and malformed response remain visible errors',
    () async {
      final denied = LocalDentalApi(
        client: MockClient(
          (_) async => http.Response('{"error":"Envio conflitante."}', 409),
        ),
      );
      await expectLater(
        denied.signIn(),
        throwsA(
          isA<DentalApiError>().having(
            (e) => e.message,
            'message',
            'Envio conflitante.',
          ),
        ),
      );
      final broken = LocalDentalApi(
        client: MockClient((_) async => http.Response('not-json', 200)),
      );
      await expectLater(broken.signIn(), throwsA(isA<DentalApiError>()));
      final wrongEnvironment = LocalDentalApi(
        client: MockClient(
          (_) async =>
              http.Response('{"environment":"production","token":"x"}', 201),
        ),
      );
      await expectLater(
        wrongEnvironment.signIn(),
        throwsA(isA<DentalApiError>()),
      );
    },
  );
}
