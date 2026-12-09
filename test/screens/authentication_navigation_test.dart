import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/favorites/widgets/favorite_button.dart';
import 'package:pakelagi_mobile/account/login_page.dart';
import 'package:pakelagi_mobile/account/register_page.dart';

import '../favorites/fake_favorite_api.dart';

void main() {
  testWidgets('Favorit 401 menawarkan masuk kembali tanpa replay POST', (
    tester,
  ) async {
    var writes = 0;
    final session = ApiSession(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/token/')) {
          return http.Response(
            '{"token":"t","account":{"id":7,"username":"nina"},"profile_complete":true}',
            200,
          );
        }
        if (r.method == 'POST') {
          writes++;
          return http.Response('{"error":{"code":"not_authenticated"}}', 401);
        }
        return http.Response('{"count":0,"results":[]}', 200);
      }),
    );
    await session.login('nina', 'sandi');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FavoriteButton(session: session, listingId: 1)),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.text('Masuk kembali'), findsOneWidget);
    await tester.tap(find.text('Masuk kembali'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'nina');
    await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(session.isLoggedIn, isTrue);
    expect(writes, 1);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets('Member lengkap langsung menjalankan Favorit sekali', (
    tester,
  ) async {
    final api = FakeFavoriteApi();
    await api.login();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FavoriteButton(session: api.session, listingId: 1),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/favorites/', 'POST'), hasLength(1));
    expect(find.byType(LoginPage), findsNothing);
    expect(find.text('Satu langkah lagi'), findsNothing);
  });

  testWidgets(
    'daftar dari Favorit menunggu onboarding lalu melanjutkan sekali',
    (tester) async {
      var writes = 0;
      final session = ApiSession(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/register/')) {
            return http.Response(
              '{"token":"test-token","account":{"id":42,"username":"baru"},"profile_complete":false}',
              201,
            );
          }
          if (r.method == 'POST' && r.url.path.endsWith('/favorites/')) {
            writes++;
            return http.Response(
              '{"id":1,"listing":{"id":1,"title":"Kemeja","price":100},"note":""}',
              201,
            );
          }
          return http.Response('{"count":0,"next":null,"results":[]}', 200);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: FavoriteButton(session: session, listingId: 1)),
        ),
      );
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Daftar'));
      await tester.tap(find.text('Daftar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'baru');
      await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
      await tester.enterText(find.byType(TextFormField).at(2), 'sandi');
      await tester.ensureVisible(find.text('Buat akun'));
      await tester.tap(find.text('Buat akun'));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      expect(writes, 0);
      expect(session.isLoggedIn, isTrue);
      session.setProfileComplete(true);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(writes, 1);
    },
  );

  testWidgets('konteks aksi yang dilepas tidak melanjutkan Favorit', (
    tester,
  ) async {
    final api = FakeFavoriteApi();
    final visible = ValueNotifier(true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (_, show, _) => show
                ? FavoriteButton(session: api.session, listingId: 1)
                : const SizedBox(),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    visible.value = false;
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, 'david');
    await tester.enterText(find.byType(TextFormField).last, 'rahasia');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/favorites/', 'POST'), isEmpty);
    expect(tester.takeException(), isNull);
    visible.dispose();
  });

  for (final register in [false, true]) {
    testWidgets(
      'input dapat diakses pada layar kecil dengan keyboard: daftar=$register',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        final semantics = tester.ensureSemantics();

        final api = FakeFavoriteApi();
        await tester.pumpWidget(
          MaterialApp(
            home: register
                ? RegisterPage(
                    session: api.session,
                    onRegistered: () {},
                    onLogin: () {},
                  )
                : LoginPage(
                    session: api.session,
                    onLoggedIn: () {},
                    onRegister: () {},
                  ),
          ),
        );
        expect(find.bySemanticsLabel(RegExp('Username')), findsWidgets);
        expect(find.bySemanticsLabel(RegExp('Kata sandi')), findsWidgets);
        await tester.enterText(find.byType(TextFormField).first, 'david');
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();
        await tester.ensureVisible(find.byTooltip('Tampilkan kata sandi'));
        await tester.tap(find.byTooltip('Tampilkan kata sandi'));
        await tester.pump();
        expect(find.byTooltip('Sembunyikan kata sandi'), findsOneWidget);
        final submit = find.widgetWithText(
          FilledButton,
          register ? 'Buat akun' : 'Masuk',
        );
        await tester.ensureVisible(submit);
        expect(submit.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      },
    );
  }

  testWidgets(
    'onboarding selesai melanjutkan aksi asal sekali, batal tetap login',
    (tester) async {
      final api = FakeFavoriteApi()..profileComplete = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FavoriteButton(session: api.session, listingId: 1),
          ),
        ),
      );
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'david');
      await tester.enterText(find.byType(TextFormField).last, 'rahasia');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      expect(api.requestsTo('/api/v1/favorites/', 'POST'), isEmpty);
      // Seam modul profil yang sudah ada, tanpa membuat form onboarding palsu.
      api.profileComplete = true;
      api.session.setProfileComplete(true);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(api.requestsTo('/api/v1/favorites/', 'POST').length, 1);
    },
  );

  testWidgets(
    'akun berubah saat onboarding login tidak melanjutkan aksi asal',
    (tester) async {
      final api = FakeFavoriteApi()..profileComplete = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FavoriteButton(session: api.session, listingId: 1),
          ),
        ),
      );
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'david');
      await tester.enterText(find.byType(TextFormField).last, 'rahasia');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      await api.login();
      api.session.setProfileComplete(true);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(api.requestsTo('/api/v1/favorites/', 'POST'), isEmpty);
    },
  );

  testWidgets('membatalkan Masuk tidak menjalankan aksi Favorit', (
    tester,
  ) async {
    final api = FakeFavoriteApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FavoriteButton(session: api.session, listingId: 1),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/favorites/', 'POST'), isEmpty);
    expect(api.session.isLoggedIn, isFalse);
  });

  testWidgets(
    'profil belum lengkap ditawari onboarding lagi tanpa aksi spekulatif',
    (tester) async {
      final api = FakeFavoriteApi()..profileComplete = false;
      await api.login();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FavoriteButton(session: api.session, listingId: 1),
          ),
        ),
      );
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(api.session.isLoggedIn, isTrue);
      expect(api.requestsTo('/api/v1/favorites/', 'POST'), isEmpty);
    },
  );

  testWidgets('tujuan Favorit bertahan saat Masuk–Daftar–Masuk', (
    tester,
  ) async {
    final api = FakeFavoriteApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FavoriteButton(session: api.session, listingId: 1),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali.'), findsOneWidget);
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Mulai pakai lagi.'), findsOneWidget);
    await tester.ensureVisible(find.text('Masuk'));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'david');
    await tester.enterText(find.byType(TextFormField).last, 'rahasia');
    final submit = find.widgetWithText(FilledButton, 'Masuk');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/favorites/', 'POST').length, 1);
    expect(find.text('Selamat datang kembali.'), findsNothing);
  });
}
