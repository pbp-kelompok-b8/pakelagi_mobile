import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/screens/account_deletion_page.dart';

void main() {
  testWidgets('Guest tidak dapat membuka form konfirmasi', (tester) async {
    final session = ApiSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(home: AccountDeletionPage(session: session)),
    );
    expect(find.text('Silakan masuk terlebih dahulu.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Hapus akun secara permanen'), findsNothing);
  });

  testWidgets(
    'konfirmasi menjelaskan cakupan, merahasiakan input dan tidak mengirim data',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requests = <http.Request>[];
      final session = ApiSession(
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":false}',
            200,
          );
        }),
      );
      addTearDown(session.dispose);
      await session.login('nina', 'sandi');
      await tester.pumpWidget(
        MaterialApp(home: AccountDeletionPage(session: session)),
      );
      expect(
        find.textContaining('permanen dan tidak dapat dibatalkan'),
        findsOneWidget,
      );
      expect(
        find.textContaining('berbeda dari hapus data profil'),
        findsOneWidget,
      );
      expect(find.textContaining('belum terintegrasi'), findsOneWidget);
      expect(
        find.textContaining('media eksternal tidak dijamin'),
        findsOneWidget,
      );
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));
      final password = tester.widget<TextFormField>(fields.last);
      final passwordInput = tester.widget<EditableText>(
        find.byType(EditableText).last,
      );
      expect(passwordInput.obscureText, isTrue);
      expect(passwordInput.enableSuggestions, isFalse);
      expect(passwordInput.autocorrect, isFalse);
      expect(password.restorationId, isNull);
      expect(
        password.validator!(''),
        'Username dan kata sandi saat ini wajib diisi.',
      );
      expect(
        tester.widget<TextFormField>(fields.first).validator!('  '),
        'Username dan kata sandi saat ini wajib diisi.',
      );
      await tester.enterText(fields.first, 'nina');
      await tester.enterText(fields.last, 'rahasia');
      final submit = find.widgetWithText(
        FilledButton,
        'Hapus akun secara permanen',
      );
      await tester.ensureVisible(submit);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(requests, hasLength(1));
      expect(session.isLoggedIn, isTrue);
      await session.login('nina', 'sandi');
      await tester.pumpAndSettle();
      for (final field in tester.widgetList<EditableText>(
        find.byType(EditableText),
      )) {
        expect(field.controller.text, isEmpty);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
