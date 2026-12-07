import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/screens/register_page.dart';
import 'package:pakelagi_mobile/screens/akun_guest_view.dart';

void main() {
  testWidgets('akun yang sudah login tidak ditawari form Daftar', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            '',
            200,
            headers: {'set-cookie': 'csrftoken=awal'},
          );
        }
        return http.Response(
          '{"account":{"id":7,"username":"nina"},"profile_complete":false}',
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterPage(
          session: session,
          onRegistered: () {},
          onLogin: () {},
        ),
      ),
    );
    await session.login('nina', 'sandi');
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Kamu sudah masuk.'), findsOneWidget);
  });

  testWidgets(
    'offline menampilkan pesan aman dan bisa dicoba lagi di layar kecil',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var posts = 0;
      final session = ApiSession(
        client: MockClient((request) async {
          if (request.method == 'GET') {
            return http.Response(
              '',
              200,
              headers: {'set-cookie': 'csrftoken=awal'},
            );
          }
          posts++;
          throw http.ClientException('internal credentials');
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: RegisterPage(
            session: session,
            onRegistered: () {},
            onLogin: () {},
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField).at(0), 'nina');
      await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
      await tester.enterText(find.byType(TextFormField).at(2), 'sandi');
      await tester.ensureVisible(find.text('Buat akun'));
      await tester.tap(find.text('Buat akun'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Tidak bisa terhubung ke server. Periksa koneksi internetmu.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('internal credentials'), findsNothing);
      await tester.ensureVisible(find.text('Buat akun'));
      await tester.tap(find.text('Buat akun'));
      await tester.pumpAndSettle();
      expect(posts, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'form Daftar dapat digunakan saat keyboard terbuka di layar kecil',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(
        MaterialApp(
          home: RegisterPage(
            session: ApiSession(),
            onRegistered: () {},
            onLogin: () {},
          ),
        ),
      );

      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(fields, hasLength(3));
      expect(fields.first.autofillHints, contains(AutofillHints.newUsername));
      expect(fields[1].autofillHints, contains(AutofillHints.newPassword));
      expect(fields[2].autofillHints, contains(AutofillHints.newPassword));
      expect(find.byTooltip('Tampilkan kata sandi'), findsOneWidget);
      final submit = find.widgetWithText(FilledButton, 'Buat akun');
      await tester.ensureVisible(submit);
      expect(tester.getSize(submit).height, greaterThanOrEqualTo(52));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Guest membuka Daftar dari Akun', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AkunGuestView(onOpenJournal: () {})),
      ),
    );
    await tester.tap(find.text('Daftar akun baru'));
    await tester.pumpAndSettle();
    expect(find.text('Mulai pakai lagi.'), findsOneWidget);
  });

  testWidgets('tautan Masuk memanggil tujuan lokal', (tester) async {
    var logins = 0;
    final session = ApiSession();
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterPage(
          session: session,
          onRegistered: () {},
          onLogin: () => logins++,
        ),
      ),
    );
    await tester.ensureVisible(find.text('Masuk'));
    await tester.tap(find.text('Masuk'));
    expect(logins, 1);
  });

  testWidgets('error server dekat field dan input aman dapat diperbaiki', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            '',
            200,
            headers: {'set-cookie': 'csrftoken=awal'},
          );
        }
        return http.Response(
          jsonEncode({
            'error': {
              'code': 'validation_error',
              'message': 'Periksa data.',
              'fields': {
                'username': ['Username sudah dipakai.'],
                'password': ['Kata sandi terlalu umum.'],
              },
            },
          }),
          400,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterPage(
          session: session,
          onRegistered: () {},
          onLogin: () {},
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'nina');
    await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
    await tester.enterText(find.byType(TextFormField).at(2), 'sandi');
    await tester.ensureVisible(find.text('Buat akun'));
    await tester.tap(find.text('Buat akun'));
    await tester.pumpAndSettle();
    expect(find.text('Username sudah dipakai.'), findsOneWidget);
    expect(find.text('Kata sandi terlalu umum.'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      'nina',
    );
    expect(session.isLoggedIn, isFalse);
    await tester.enterText(find.byType(TextFormField).first, 'nina.baru');
    await tester.pump();
    expect(find.text('Username sudah dipakai.'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('daftar mengirim input utuh sekali dan menawarkan onboarding', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    var posts = 0;
    var onboardings = 0;
    final session = ApiSession(
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            '',
            200,
            headers: {'set-cookie': 'csrftoken=awal'},
          );
        }
        posts++;
        expect(jsonDecode(request.body), {
          'username': 'nina',
          'password': ' sandi ',
          'password_confirmation': ' sandi ',
        });
        return response.future;
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterPage(
          session: session,
          onRegistered: () => onboardings++,
          onLogin: () {},
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), ' nina ');
    await tester.enterText(find.byType(TextFormField).at(1), ' sandi ');
    await tester.enterText(find.byType(TextFormField).at(2), ' sandi ');
    await tester.ensureVisible(find.text('Buat akun'));
    await tester.tap(find.text('Buat akun'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(posts, 1);
    response.complete(
      http.Response(
        jsonEncode({
          'account': {'id': 42, 'username': 'nina'},
          'profile_complete': false,
          'next': '/api/v1/profiles/',
        }),
        201,
      ),
    );
    await tester.pumpAndSettle();
    expect(onboardings, 1);
    expect(session.isLoggedIn, isTrue);
    expect(session.canManageListings, isFalse);
  });

  testWidgets('field wajib dan konfirmasi divalidasi sebelum request', (
    tester,
  ) async {
    var requests = 0;
    final session = ApiSession(
      client: MockClient((_) async {
        requests++;
        return http.Response('{}', 500);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterPage(
          session: session,
          onRegistered: () {},
          onLogin: () {},
        ),
      ),
    );
    await tester.ensureVisible(find.text('Buat akun'));
    await tester.tap(find.text('Buat akun'));
    await tester.pump();
    expect(find.text('Username wajib diisi.'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);
    expect(find.text('Ulangi kata sandi.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), ' nina ');
    await tester.enterText(find.byType(TextFormField).at(1), ' sandi ');
    await tester.enterText(find.byType(TextFormField).at(2), 'sandi');
    await tester.ensureVisible(find.text('Buat akun'));
    await tester.tap(find.text('Buat akun'));
    await tester.pump();
    expect(find.text('Konfirmasi kata sandi belum cocok.'), findsOneWidget);
    expect(requests, 0);
    expect(find.text('Mulai pakai lagi.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));
  });
}
