import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teeth_kids_flutter/app.dart';
import 'package:teeth_kids_flutter/domain.dart';
import 'package:teeth_kids_flutter/screens/request_page.dart';
import 'package:teeth_kids_flutter/screens/feedback_page.dart';

class TestService implements DentalService {
  Completer<void>? login;
  Completer<RequestReceipt>? submission;
  bool failSubmit = false;
  int logins = 0, submits = 0;
  @override
  String newSubmissionId() => 'submission-test-001';
  @override
  Future<void> signIn() async {
    logins++;
    await login?.future;
  }

  @override
  Future<void> signOut() async {}
  @override
  Future<RequestReceipt> submit(RequestDraft draft) async {
    submits++;
    if (failSubmit) {
      throw StateError('Falha de teste');
    }
    return submission == null
        ? const RequestReceipt('local-test', 0)
        : submission!.future;
  }

  @override
  Future<List<Dentist>> listDentists() async => const [
    Dentist(id: 'test', name: 'Profissional de teste', address: 'Rua fictícia'),
  ];
  @override
  Future<void> selectDentist(String requestId, String dentistId) async {}
  @override
  Future<void> review(String requestId, FeedbackDraft feedback) async {}
}

Future<void> fillForm(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Pessoa de teste');
  await tester.enterText(fields.at(1), 'Rua fictícia 100');
  await tester.enterText(fields.at(2), '2025550100');
  await tester.ensureVisible(find.text('Registrar solicitação local'));
}

void main() {
  testWidgets('login waits and prevents duplicate starts', (tester) async {
    final service = TestService()..login = Completer<void>();
    await tester.pumpWidget(MyApp(service: service));
    await tester.tap(find.text('Começar teste'));
    await tester.pump();
    expect(service.logins, 1);
    expect(find.text('Dados fictícios'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    service.login!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Dados fictícios'), findsOneWidget);
  });
  testWidgets('request failure preserves form; success waits for server', (
    tester,
  ) async {
    final service = TestService()..failSubmit = true;
    await tester.pumpWidget(MaterialApp(home: RequestPage(service: service)));
    await fillForm(tester);
    await tester.tap(find.text('Registrar solicitação local'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Falha de teste'), findsOneWidget);
    expect(find.text('Pessoa de teste'), findsOneWidget);
    service.failSubmit = false;
    service.submission = Completer<RequestReceipt>();
    await tester.ensureVisible(find.text('Registrar solicitação local'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar solicitação local'));
    await tester.pump();
    expect(find.text('Solicitação registrada'), findsNothing);
    service.submission!.complete(const RequestReceipt('local-test', 0));
    await tester.pumpAndSettle();
    expect(find.text('Solicitação registrada'), findsOneWidget);
    expect(service.submits, 2);
    expect(tester.takeException(), isNull);
  });
  testWidgets('feedback requires both ratings', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackPage(
          service: TestService(),
          request: const RequestReceipt('test', 0),
        ),
      ),
    );
    final save = find.widgetWithText(FilledButton, 'Salvar avaliação local');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.tap(find.byTooltip('Referência de teste: nota 5'));
    await tester.pump();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.ensureVisible(find.byTooltip('Aplicativo: nota 4'));
    await tester.tap(find.byTooltip('Aplicativo: nota 4'));
    await tester.pump();
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  });
}
