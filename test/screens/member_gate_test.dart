import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pakelagi_mobile/screens/member_gate.dart';
import 'package:pakelagi_mobile/core/api_session.dart';

import '../core/authentication_fixture.dart';

void main() {
  testWidgets('403 session_expired menawarkan login, bukan onboarding', (
    tester,
  ) async {
    final session = authenticatedSession(
      (_) async => http.Response('{"error":{"code":"session_expired"}}', 403),
    );
    await session.login('nina', 'sandi');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                try {
                  await session.getJson('profiles/me/');
                } on ApiException catch (error) {
                  if (context.mounted) {
                    showMemberAccessRecovery(context, session, error);
                  }
                }
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(session.isLoggedIn, isFalse);
    expect(find.text('Masuk kembali'), findsOneWidget);
    expect(find.text('Lengkapi profil'), findsNothing);
  });

  testWidgets('403 izin biasa tidak menawarkan autentikasi atau onboarding', (
    tester,
  ) async {
    final session = authenticatedSession((_) async => http.Response('{}', 200));
    await session.login('nina', 'sandi');
    bool? offered;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => offered = showMemberAccessRecovery(
                context,
                session,
                const ApiException(
                  'Ditolak',
                  statusCode: 403,
                  code: 'permission_denied',
                ),
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(offered, isFalse);
    expect(session.isLoggedIn, isTrue);
    expect(session.profileComplete, isTrue);
  });

  testWidgets('membatalkan login pemulihan tidak melanjutkan tujuan', (
    tester,
  ) async {
    final session = authenticatedSession((_) async => http.Response('{}', 200));
    await session.login('nina', 'sandi');
    session.markSessionExpired();
    var resumed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showMemberAccessRecovery(
                context,
                session,
                const ApiException('Sesi habis', statusCode: 401),
                onReady: () async {
                  resumed = true;
                },
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk kembali'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(resumed, isFalse);
    expect(session.isLoggedIn, isFalse);
  });

  testWidgets('403 incomplete menawarkan onboarding, batal tidak melanjutkan', (
    tester,
  ) async {
    final session = authenticatedSession(
      (_) async =>
          http.Response('{"error":{"code":"profile_incomplete"}}', 403),
    );
    await session.login('nina', 'sandi');
    var resumed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                try {
                  await session.getJson('profiles/me/');
                } on ApiException catch (error) {
                  if (context.mounted) {
                    showMemberAccessRecovery(
                      context,
                      session,
                      error,
                      onReady: () async {
                        resumed = true;
                      },
                    );
                  }
                }
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(session.isLoggedIn, isTrue);
    expect(session.profileComplete, isFalse);
    expect(find.text('Lengkapi profil'), findsOneWidget);
    await tester.tap(find.text('Lengkapi profil'));
    await tester.pumpAndSettle();
    expect(find.text('Satu langkah lagi'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(resumed, isFalse);
    expect(session.profileComplete, isFalse);
  });

  testWidgets('401 menawarkan login ulang tanpa mengulang aksi tulis', (
    tester,
  ) async {
    var writes = 0;
    final session = authenticatedSession((_) async {
      writes++;
      return http.Response('{"error":{"code":"not_authenticated"}}', 401);
    });
    await session.login('nina', 'sandi');
    var resumed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                try {
                  await session.sendJson('POST', 'listings/', body: {});
                } on ApiException catch (error) {
                  if (context.mounted) {
                    showMemberAccessRecovery(
                      context,
                      session,
                      error,
                      onReady: () async {
                        resumed++;
                      },
                    );
                  }
                }
              },
              child: const Text('Simpan'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(session.isLoggedIn, isFalse);
    expect(find.text('Masuk kembali'), findsOneWidget);
    await tester.tap(find.text('Masuk kembali'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'nina');
    await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(session.isLoggedIn, isTrue);
    expect(resumed, 1);
    expect(writes, 1);
  });

  testWidgets(
    'aksi akun lama tidak dilanjutkan setelah akun berubah saat onboarding',
    (tester) async {
      final session = authenticatedSession(
        (_) async => http.Response('{}', 200),
      );
      await session.login('nina', 'sandi');
      session.setProfileComplete(false);
      bool? allowed;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    allowed = await ensureMemberAccess(context, session),
                child: const Text('Aksi Member'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Aksi Member'));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      await session.login('akun-baru', 'sandi');
      session.setProfileComplete(true);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(allowed, isFalse);
    },
  );
}
