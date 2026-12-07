import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/screens/account_page.dart';

void main() {
  testWidgets(
    'Masuk dan Daftar berganti lokal, login belum lengkap menuju onboarding',
    (tester) async {
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return http.Response(
              '',
              200,
              headers: {'set-cookie': 'csrftoken=awal'},
            );
          }
          return http.Response(
            '{"account":{"id":7,"username":"nina"},"profile_complete":false,"next":"https://evil.test/"}',
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountPage(session: session, onOpenJournal: () {}),
          ),
        ),
      );
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Daftar'));
      await tester.tap(find.text('Daftar'));
      await tester.pumpAndSettle();
      expect(find.text('Mulai pakai lagi.'), findsOneWidget);
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'nina');
      await tester.enterText(find.byType(TextFormField).last, 'sandi');
      final submit = find.widgetWithText(FilledButton, 'Masuk');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Lengkapi profil'), findsOneWidget);
      expect(session.isLoggedIn, isTrue);
      expect(session.canManageListings, isFalse);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Keluar'), findsOneWidget);
      expect(find.text('Lengkapi profil'), findsOneWidget);
    },
  );

  testWidgets('registrasi dari Akun menuju onboarding dengan sesi yang sama', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final session = ApiSession(
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            '',
            200,
            headers: {'set-cookie': 'csrftoken=awal'},
          );
        }
        return http.Response(
          '{"account":{"id":42,"username":"nina"},"profile_complete":false,"next":"/api/v1/profiles/"}',
          201,
          headers: {'set-cookie': 'sessionid=baru'},
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(session: session, onOpenJournal: () {}),
        ),
      ),
    );

    await tester.tap(find.text('Daftar akun baru'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'nina');
    await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
    await tester.enterText(find.byType(TextFormField).at(2), 'sandi');
    final submit = find.widgetWithText(FilledButton, 'Buat akun');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('Lengkapi profil'), findsOneWidget);
    expect(find.textContaining('Kamu sudah masuk.'), findsOneWidget);
    expect(session.isLoggedIn, isTrue);
    expect(session.profileComplete, isFalse);
    expect(session.canManageListings, isFalse);
    expect(
      requests.where(
        (request) => request.url.path == '/api/v1/accounts/register/',
      ),
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sesi habis meminta masuk ulang, profile_incomplete tetap login',
    (tester) async {
      var status = 403;
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/login/')) {
            if (r.method == 'GET') {
              return http.Response(
                '',
                200,
                headers: {'set-cookie': 'csrftoken=awal'},
              );
            }
            return http.Response(
              '{"account":{"id":7,"username":"nina"},"profile_complete":true}',
              200,
            );
          }
          return http.Response(
            status == 403
                ? '{"error":{"code":"profile_incomplete","message":"Lengkapi profil."}}'
                : '{"error":{"code":"not_authenticated"}}',
            status,
          );
        }),
      );
      await session.login('nina', 'sandi');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountPage(session: session, onOpenJournal: () {}),
          ),
        ),
      );
      await expectLater(
        session.getJson('private/'),
        throwsA(isA<ApiException>()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lengkapi profil'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
      status = 401;
      await expectLater(
        session.getJson('private/'),
        throwsA(isA<ApiException>()),
      );
      await tester.pumpAndSettle();
      await expectLater(
        session.getJson('private/'),
        throwsA(isA<ApiException>()),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Sesi berakhir. Silakan masuk kembali.'),
        findsOneWidget,
      );
      expect(find.text('Masuk'), findsOneWidget);
      expect(session.cookies, isEmpty);
    },
  );

  testWidgets('login lengkap kembali ke Akun dan logout offline tetap Guest', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.method == 'GET') {
          return http.Response(
            '',
            200,
            headers: {'set-cookie': 'csrftoken=awal'},
          );
        }
        if (r.url.path.endsWith('/logout/')) {
          throw http.ClientException('offline');
        }
        return http.Response(
          '{"account":{"id":7,"username":"nina"},"profile_complete":true}',
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(session: session, onOpenJournal: () {}),
        ),
      ),
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'nina');
    await tester.enterText(find.byType(TextFormField).last, 'sandi');
    final submit = find.widgetWithText(FilledButton, 'Masuk');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Keluar'), findsOneWidget);
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(session.isLoggedIn, isFalse);
    expect(session.cookies, isEmpty);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.textContaining('Sesi lokal sudah dihapus'), findsOneWidget);
  });
}
