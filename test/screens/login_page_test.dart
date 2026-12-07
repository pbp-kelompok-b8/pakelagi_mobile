import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/screens/login_page.dart';

void main() {
  testWidgets('submit ganda dicegah dan tujuan sukses membaca state server', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    var posts = 0;
    bool? complete;
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.method == 'GET') {
          return http.Response(
            '',
            200,
            headers: {'set-cookie': 'csrftoken=awal'},
          );
        }
        posts++;
        return response.future;
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LoginPage(
          session: session,
          onLoggedIn: () => complete = session.profileComplete,
          onRegister: () {},
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'nina');
    await tester.enterText(find.byType(TextFormField).last, 'sandi');
    final submit = find.widgetWithText(FilledButton, 'Masuk');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.close_rounded)).onPressed,
      isNull,
    );
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    await tester.tap(find.byType(FilledButton));
    expect(posts, 1);
    response.complete(
      http.Response(
        '{"account":{"id":7,"username":"nina"},"profile_complete":false,"next":"https://evil.test/"}',
        200,
      ),
    );
    await tester.pumpAndSettle();
    expect(complete, isFalse);
    expect(session.next, isNull);
  });

  testWidgets('validasi lokal dan login gagal generik mengosongkan password', (
    tester,
  ) async {
    var posts = 0;
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.method == 'GET') {
          return http.Response(
            '',
            200,
            headers: {'set-cookie': 'csrftoken=awal'},
          );
        }
        posts++;
        expect(jsonDecode(r.body), {'username': 'nina', 'password': ' sandi '});
        return http.Response(
          '{"error":{"code":"invalid_credentials","message":"akun nonaktif"}}',
          401,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LoginPage(session: session, onLoggedIn: () {}, onRegister: () {}),
      ),
    );
    final submit = find.widgetWithText(FilledButton, 'Masuk');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(posts, 0);
    expect(find.text('Username wajib diisi.'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, ' nina ');
    await tester.enterText(find.byType(TextFormField).last, ' sandi ');
    expect(
      tester.widget<TextField>(find.byType(TextField).last).obscureText,
      isTrue,
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('Username atau kata sandi belum cocok. Coba lagi.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).last)
          .controller!
          .text,
      isEmpty,
    );
    expect(session.isLoggedIn, isFalse);
  });
}
