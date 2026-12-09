import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/screens/account_page.dart';

void main() {
  testWidgets('hapus profil kembali ke akun belum Member tanpa logout', (
    tester,
  ) async {
    var deletes = 0;
    var logouts = 0;
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/token/')) {
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
            200,
          );
        }
        if (r.url.path.endsWith('/logout/')) {
          logouts++;
          return http.Response('', 204);
        }
        if (r.method == 'DELETE') {
          deletes++;
          return http.Response('', 204);
        }
        if (r.url.path.endsWith('/me/')) {
          return http.Response(
            '{"profile":{"user_id":7,"display_name":"Nina"},"account":{"username":"nina"}}',
            200,
          );
        }
        return http.Response('{"count":0}', 200);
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
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hapus profil'));
    await tester.tap(find.text('Hapus profil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Hapus profil'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus profil'));
    await tester.pumpAndSettle();
    expect(deletes, 1);
    expect(logouts, 0);
    expect(session.isLoggedIn, isTrue);
    expect(session.account?.id, 7);
    expect(session.profileComplete, isFalse);
    expect(session.displayName, isEmpty);
    expect(find.text('Lengkapi profil'), findsOneWidget);
  });

  testWidgets('akun membuka konfirmasi hapus profil dan batal tanpa DELETE', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final session = ApiSession(
      client: MockClient((r) async {
        requests.add(r);
        if (r.url.path.endsWith('/token/')) {
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
            200,
          );
        }
        if (r.url.path.endsWith('/me/')) {
          return http.Response(
            '{"profile":{"user_id":7,"display_name":"Nina"},"account":{"username":"nina"}}',
            200,
          );
        }
        return http.Response('{"count":0}', 200);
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
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hapus profil'));
    await tester.tap(find.text('Hapus profil'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Hapus profil'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
    expect(session.profileComplete, isTrue);
  });

  testWidgets('superuser non-staff tidak ditawarkan hapus akun', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/token/')) {
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
            200,
          );
        }
        if (r.url.path.endsWith('/me/')) {
          return http.Response(
            '{"profile":{"user_id":7,"display_name":"Nina"},"account":{"username":"nina","is_staff":false,"is_superuser":true}}',
            200,
          );
        }
        return http.Response('{"count":0}', 200);
      }),
    );
    addTearDown(session.dispose);
    await session.login('nina', 'sandi');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(session: session, onOpenJournal: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hapus akun'), findsNothing);
    expect(find.text('Keluar'), findsOneWidget);
    expect(session.isLoggedIn, isTrue);
  });

  for (final complete in [false, true]) {
    testWidgets(
      'Member profile_complete=$complete membuka dan membatalkan hapus akun',
      (tester) async {
        final requests = <http.Request>[];
        final session = ApiSession(
          client: MockClient((r) async {
            requests.add(r);
            if (r.url.path.endsWith('/token/')) {
              return http.Response(
                '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":$complete}',
                200,
              );
            }
            if (r.url.path.endsWith('/me/')) {
              return http.Response(
                '{"profile":{"user_id":7,"display_name":"Nina"},"account":{"username":"nina"}}',
                200,
              );
            }
            return http.Response('{"count":0}', 200);
          }),
        );
        addTearDown(session.dispose);
        await session.login('nina', 'sandi');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AccountPage(session: session, onOpenJournal: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final before = requests.length;
        await tester.ensureVisible(find.text('Hapus akun'));
        await tester.tap(find.text('Hapus akun'));
        await tester.pumpAndSettle();
        expect(find.text('Hapus akun secara permanen'), findsOneWidget);
        await tester.ensureVisible(find.text('Batal'));
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(find.text('Hapus akun secara permanen'), findsNothing);
        expect(session.isLoggedIn, isTrue);
        expect(session.account?.username, 'nina');
        expect(requests.length, before);
      },
    );
  }

  testWidgets('kartu akun Member mengikuti layar sempit tanpa overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = ApiSession(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/token/')) {
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
            200,
          );
        }
        if (request.url.path.endsWith('/me/')) {
          return http.Response(
            '{"profile":{"user_id":7,"display_name":"Nina Arum","city":"Depok"},"account":{"username":"nina","is_superuser":true}}',
            200,
          );
        }
        return http.Response('{"count":12}', 200);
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
    await tester.pumpAndSettle();
    expect(find.text('Nina Arum'), findsOneWidget);
    expect(find.text('NA'), findsOneWidget);
    expect(find.text('Hapus akun'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Kontak penjual'));
    await tester.tap(find.text('Kontak penjual'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('email')));
    expect(find.text('Simpan profil'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hitungan gagal dapat dicoba lagi tanpa mengulang profil', (
    tester,
  ) async {
    var favoriteReads = 0;
    var profileReads = 0;
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/token/')) {
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
            200,
          );
        }
        if (r.url.path.endsWith('/favorites/')) {
          favoriteReads++;
          return favoriteReads == 1
              ? http.Response('{}', 500)
              : http.Response('{"count":8}', 200);
        }
        if (r.url.path.endsWith('/me/')) {
          profileReads++;
          return http.Response(
            '{"profile":{"user_id":7,"display_name":"Nina"},"account":{"username":"nina"}}',
            200,
          );
        }
        return http.Response('{"count":0}', 200);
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
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Coba lagi Favorit'));
    await tester.tap(find.byTooltip('Coba lagi Favorit'));
    await tester.pumpAndSettle();
    expect(find.text('8'), findsOneWidget);
    expect(profileReads, 1);
  });

  testWidgets('Guest membuka informasi Tentang tanpa autentikasi', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient((_) async => http.Response('{}', 500)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(session: session, onOpenJournal: () {}),
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('Tentang Pakelagi'), 300);
    await tester.tap(find.text('Tentang Pakelagi'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutDialog), findsOneWidget);
    expect(
      find.textContaining('Transaksi berlangsung di luar Pakelagi.'),
      findsOneWidget,
    );
    expect(session.isLoggedIn, isFalse);
  });

  testWidgets('respons profil tertunda tidak memulihkan identitas akun lama', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    var login = 0;
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/token/')) {
          login++;
          return http.Response(
            '{"token":"t$login","account":{"id":$login,"username":"user$login"},"profile_complete":true}',
            200,
          );
        }
        if (r.url.path.endsWith('/me/')) {
          if (login == 1) return pending.future;
          return http.Response(
            '{"profile":{"user_id":2,"display_name":"Akun Baru"},"account":{"username":"user2"}}',
            200,
          );
        }
        return http.Response('{"count":0}', 200);
      }),
    );
    await session.login('user1', 'sandi');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountPage(session: session, onOpenJournal: () {}),
        ),
      ),
    );
    await tester.pump();
    await session.login('user2', 'sandi');
    await tester.pumpAndSettle();
    pending.complete(
      http.Response(
        '{"profile":{"user_id":1,"display_name":"Akun Lama"},"account":{"username":"user1"}}',
        200,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Akun Baru'), findsOneWidget);
    expect(find.text('Akun Lama'), findsNothing);
  });

  for (final superuser in [false, true]) {
    testWidgets(
      'menu moderator mengikuti is_superuser=$superuser bukan is_staff',
      (tester) async {
        final session = ApiSession(
          client: MockClient((r) async {
            if (r.url.path.endsWith('/token/')) {
              return http.Response(
                '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
                200,
              );
            }
            if (!r.url.path.endsWith('/me/')) {
              return http.Response('{"count":0,"results":[]}', 200);
            }
            return http.Response(
              '{"profile":{"user_id":7,"display_name":"Nina"},"account":{"username":"nina","is_staff":true,"is_superuser":$superuser}}',
              200,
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
        await tester.pumpAndSettle();
        expect(find.text('Hapus akun'), findsNothing);
        expect(
          find.text('Moderasi'),
          superuser ? findsOneWidget : findsNothing,
        );
      },
    );
  }

  testWidgets(
    'hitungan aktivitas independen dan data privat hilang saat logout',
    (tester) async {
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
              200,
            );
          }
          if (r.url.path.endsWith('/logout/')) return http.Response('', 204);
          if (r.url.path.endsWith('/mine/')) {
            return http.Response(
              '{"count":12,"results":[],"counts":{"all":12}}',
              200,
            );
          }
          if (r.url.path.endsWith('/favorites/')) {
            return http.Response('{}', 500);
          }
          return http.Response(
            '{"profile":{"user_id":7,"display_name":"Nina Arum"},"account":{"username":"nina"}}',
            200,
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
      await tester.pumpAndSettle();
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Tidak tersedia'), findsWidgets);
      expect(find.text('Nina Arum'), findsOneWidget);
      await tester.ensureVisible(find.text('Keluar'));
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      expect(find.text('Nina Arum'), findsNothing);
      expect(find.text('12'), findsNothing);
      expect(find.text('Masuk'), findsOneWidget);
    },
  );

  testWidgets(
    'Member melihat identitas server dan pintasan edit tanpa email privat',
    (tester) async {
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"test-token","account":{"id":7,"username":"nina"},"profile_complete":true}',
              200,
            );
          }
          return http.Response(
            '{"profile":{"user_id":7,"display_name":"Nina Arum","city":"Depok"},"account":{"username":"nina","email":"privat@example.com"}}',
            200,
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
      await tester.pumpAndSettle();
      expect(find.text('Nina Arum'), findsOneWidget);
      expect(find.text('Depok'), findsOneWidget);
      expect(find.text('privat@example.com'), findsNothing);
      await tester.ensureVisible(find.text('Kontak penjual'));
      await tester.tap(find.text('Kontak penjual'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('contact_value')), findsOneWidget);
    },
  );

  testWidgets(
    'Masuk dan Daftar berganti lokal, login belum lengkap menuju onboarding',
    (tester) async {
      final session = ApiSession(
        client: MockClient((r) async {
          return http.Response(
            '{"token":"test-token","account":{"id":7,"username":"nina"},"profile_complete":false,"next":"https://evil.test/"}',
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
      expect(find.text('Satu langkah lagi'), findsOneWidget);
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
        return http.Response(
          '{"token":"test-token","account":{"id":42,"username":"nina"},"profile_complete":false,"next":"/api/v1/profiles/"}',
          201,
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

    expect(find.text('Satu langkah lagi'), findsOneWidget);
    expect(find.byKey(const Key('display_name')), findsOneWidget);
    expect(session.isLoggedIn, isTrue);
    expect(session.profileComplete, isFalse);
    expect(session.canManageListings, isFalse);
    expect(
      requests.where((request) => request.url.path == '/api/v1/auth/register/'),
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
          if (r.url.path.endsWith('/token/')) {
            return http.Response(
              '{"token":"test-token","account":{"id":7,"username":"nina"},"profile_complete":true}',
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
      expect(session.token, isNull);
    },
  );

  testWidgets('login lengkap kembali ke Akun dan logout offline tetap Guest', (
    tester,
  ) async {
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/logout/')) {
          throw http.ClientException('offline');
        }
        return http.Response(
          '{"token":"test-token","account":{"id":7,"username":"nina"},"profile_complete":true}',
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
    await tester.ensureVisible(find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(session.isLoggedIn, isFalse);
    expect(session.token, isNull);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.textContaining('Sesi lokal sudah dihapus'), findsOneWidget);
  });
}
