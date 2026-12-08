import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/profiles/screens/profile_form_page.dart';

Map<String, dynamic> own({String name = 'Nina'}) => {
  'profile': {'user_id': 7, 'display_name': name, 'bio': 'Bio lama'},
  'account': {'username': 'nina', 'email': 'privat@example.com'},
};
Future<void> save(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Simpan profil');
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'respons form sesi lama tidak mengisi ulang data setelah objek sesi diganti',
    (tester) async {
      final pending = Completer<http.Response>();
      final first = ApiSession(client: MockClient((_) => pending.future));
      final second = ApiSession(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'profile': {'user_id': 8, 'display_name': 'Akun baru'},
              'account': {'username': 'baru', 'email': 'baru@example.com'},
            }),
            200,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: first, edit: true)),
      );
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: second, edit: true)),
      );
      await tester.pumpAndSettle();
      pending.complete(http.Response(jsonEncode(own()), 200));
      await tester.pumpAndSettle();
      expect(find.text('Akun baru'), findsOneWidget);
      expect(find.text('baru@example.com'), findsOneWidget);
      expect(find.text('privat@example.com'), findsNothing);
    },
  );

  testWidgets(
    'penggantian objek sesi membersihkan email dan kontak form lama',
    (tester) async {
      final first = ApiSession(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final second = ApiSession(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: first)),
      );
      await tester.ensureVisible(find.byKey(const Key('contact_value')));
      await tester.enterText(
        find.byKey(const Key('contact_value')),
        'kontak-rahasia',
      );
      await tester.ensureVisible(find.byKey(const Key('email')));
      await tester.enterText(
        find.byKey(const Key('email')),
        'privat-lama@example.com',
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: second)),
      );
      await tester.pumpAndSettle();
      expect(find.text('kontak-rahasia'), findsNothing);
      expect(find.text('privat-lama@example.com'), findsNothing);
      // Notifikasi sesi lama tidak boleh memengaruhi form sesi baru.
      await tester.ensureVisible(find.byKey(const Key('display_name')));
      await tester.enterText(
        find.byKey(const Key('display_name')),
        'Akun baru',
      );
      first.markSessionExpired();
      await tester.pumpAndSettle();
      expect(find.text('Akun baru'), findsOneWidget);
      second.markSessionExpired();
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
    },
  );

  for (final edit in [false, true]) {
    testWidgets(
      'hapus profil tidak ditawarkan pada form edit=$edit dan tidak menghapus akun',
      (tester) async {
        final requests = <http.Request>[];
        final session = ApiSession(
          client: MockClient((request) async {
            requests.add(request);
            if (request.url.path.endsWith('/token/')) {
              return http.Response(
                '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":$edit}',
                200,
              );
            }
            return http.Response(jsonEncode(own()), 200);
          }),
        );
        await session.login('nina', 'sandi');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ProfileFormPage(session: session, edit: edit),
                    ),
                  ),
                  child: const Text('Buka profil'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Buka profil'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Simpan profil'));
        expect(find.text('Hapus data profil'), findsNothing);
        expect(find.text('Hapus akun'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(session.isLoggedIn, isTrue);
        expect(session.profileComplete, edit);
        expect(
          requests.where(
            (r) =>
                r.url.path.contains('/accounts/delete') || r.method == 'DELETE',
          ),
          isEmpty,
        );
        expect(
          requests
              .where((r) => r.url.path.contains('/profiles/'))
              .map((r) => r.method),
          edit ? ['GET'] : isEmpty,
        );
      },
    );
  }

  testWidgets(
    'hapus gambar tetap dapat disimpan meski URL pengganti tidak valid',
    (tester) async {
      Map<String, dynamic>? payload;
      final session = ApiSession(
        client: MockClient((request) async {
          if (request.method == 'GET') {
            return http.Response(jsonEncode(own()), 200);
          }
          payload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(own()), 200);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: session, edit: true)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('avatar_url')));
      await tester.enterText(
        find.byKey(const Key('avatar_url')),
        'http://invalid',
      );
      await tester.ensureVisible(find.text('Hapus foto profil'));
      await tester.tap(find.text('Hapus foto profil'));
      await save(tester);
      expect(payload, {'remove_avatar': true});
    },
  );

  testWidgets('error metode kontak dari server tampil dan dapat diperbaiki', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient(
        (_) async => http.Response(
          '{"error":{"code":"validation_error","fields":{"contact_type":["Pilih metode kontak yang sesuai."]}}}',
          400,
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: ProfileFormPage(session: session)),
    );
    await tester.enterText(find.byKey(const Key('display_name')), 'Nina');
    await save(tester);
    expect(find.text('Pilih metode kontak yang sesuai.'), findsOneWidget);
    await tester.ensureVisible(find.text('Instagram'));
    await tester.tap(find.text('Instagram'));
    await tester.pump();
    expect(find.text('Pilih metode kontak yang sesuai.'), findsNothing);
  });

  testWidgets('sesi berubah sebelum simpan pertama membersihkan input privat', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    await tester.pumpWidget(
      MaterialApp(home: ProfileFormPage(session: session)),
    );
    await tester.enterText(find.byKey(const Key('display_name')), 'Privat');
    session.markSessionExpired();
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Privat'), findsNothing);
  });

  testWidgets(
    'jenis kontak, HTTPS dan nomor dinormalisasi; email privat terpisah',
    (tester) async {
      late Map<String, dynamic> payload;
      final session = ApiSession(
        client: MockClient((r) async {
          payload = jsonDecode(r.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(own()), 201);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: session)),
      );
      await tester.enterText(find.byKey(const Key('display_name')), 'Nina');
      await tester.ensureVisible(find.text('Instagram'));
      await tester.tap(find.text('Instagram'));
      await tester.pump();
      expect(find.text('Akun Instagram'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('contact_value')),
        '@Nina.Arum',
      );
      await tester.ensureVisible(find.byKey(const Key('phone_number')));
      await tester.enterText(
        find.byKey(const Key('phone_number')),
        '08123456789',
      );
      await tester.enterText(
        find.byKey(const Key('email')),
        'privat@example.com',
      );
      await save(tester);
      expect(payload['contact_value'], 'nina.arum');
      expect(payload['phone_number'], '+628123456789');
      expect(payload['email'], 'privat@example.com');
    },
  );
  testWidgets(
    'submit ganda diblokir dan respons tertunda tidak memulihkan sesi',
    (tester) async {
      final pending = Completer<http.Response>();
      var writes = 0;
      final session = ApiSession(
        client: MockClient((_) {
          writes++;
          return pending.future;
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: session)),
      );
      await tester.enterText(find.byKey(const Key('display_name')), 'Nina');
      await tester.ensureVisible(find.text('Simpan profil'));
      await tester.tap(find.text('Simpan profil'));
      await tester.pump();
      expect(find.widgetWithText(FilledButton, 'Menyimpan…'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      session.markSessionExpired();
      pending.complete(http.Response(jsonEncode(own()), 201));
      await tester.pumpAndSettle();
      expect(writes, 1);
      expect(session.profileComplete, isFalse);
      expect(find.byType(TextFormField), findsNothing);
    },
  );

  testWidgets(
    'edit memuat privat lalu PATCH field berubah, remove gagal mempertahankan input',
    (tester) async {
      final writes = <http.Request>[];
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.method == 'GET') return http.Response(jsonEncode(own()), 200);
          writes.add(r);
          return http.Response(
            '{"error":{"code":"validation_error","fields":{"bio":["Bio ditolak server."]}}}',
            400,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: session, edit: true)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsNothing);
      expect(find.text('privat@example.com'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('bio')));
      await tester.enterText(find.byKey(const Key('bio')), 'Bio baru');
      await tester.ensureVisible(find.text('Hapus foto profil'));
      await tester.tap(find.text('Hapus foto profil'));
      await save(tester);
      expect(writes.single.method, 'PATCH');
      expect(jsonDecode(writes.single.body), {
        'bio': 'Bio baru',
        'remove_avatar': true,
      });
      expect(find.text('Bio baru'), findsOneWidget);
      expect(find.text('Bio ditolak server.'), findsOneWidget);
    },
  );

  testWidgets(
    'onboarding wajib nama, sukses hanya setelah server mengonfirmasi',
    (tester) async {
      final writes = <http.Request>[];
      final session = ApiSession(
        client: MockClient((r) async {
          writes.add(r);
          return http.Response(jsonEncode(own()), 201);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: ProfileFormPage(session: session)),
      );
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      await save(tester);
      expect(writes, isEmpty);
      expect(find.text('Nama tampilan wajib diisi.'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('display_name')));
      await tester.enterText(find.byKey(const Key('display_name')), ' Nina ');
      await save(tester);
      expect(writes.single.method, 'POST');
      expect(jsonDecode(writes.single.body)['display_name'], 'Nina');
      expect(session.profileComplete, isTrue);
    },
  );
}
