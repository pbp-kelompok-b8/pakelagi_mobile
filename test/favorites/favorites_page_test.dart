import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/favorites/screens/favorites_page.dart';
import 'package:pakelagi_mobile/favorites/widgets/favorite_button.dart';

import 'fake_favorite_api.dart';

Future<FakeFavoriteApi> _pumpPage(
  WidgetTester tester, {
  FakeFavoriteApi? api,
  bool login = true,
}) async {
  final fake = api ?? FakeFavoriteApi();
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  if (login) await tester.runAsync(fake.login);
  await tester.pumpWidget(
    MaterialApp(home: FavoritesPage(listingService: fake.listingService)),
  );
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets(
    'profil incomplete membuka onboarding lalu memuat favorit sekali',
    (tester) async {
      final api = FakeFavoriteApi()..profileComplete = false;
      await _pumpPage(tester, api: api);
      expect(api.requestsTo('/api/v1/favorites/'), isEmpty);

      await tester.tap(find.text('Lengkapi profil'));
      await tester.pumpAndSettle();
      expect(find.text('Satu langkah lagi'), findsOneWidget);
      api.profileComplete = true;
      api.session.setProfileComplete(true);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Semua · 3'), findsOneWidget);
      expect(api.requestsTo('/api/v1/favorites/'), hasLength(1));
    },
  );

  testWidgets('guest diajak masuk dan tidak memanggil API favorit', (
    tester,
  ) async {
    final api = await _pumpPage(tester, login: false);

    expect(find.text('Masuk untuk melihat favorit'), findsOneWidget);
    expect(api.requestsTo('/api/v1/favorites/'), isEmpty);

    // Masuk dari halaman ini langsung memuat favorit.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Masuk'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'david');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Semua · 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('daftar dari API dengan tab Semua, Tersedia, Terjual', (
    tester,
  ) async {
    final api = await _pumpPage(tester);

    expect(api.requestsTo('/api/v1/favorites/'), hasLength(1));
    expect(find.text('Semua · 3'), findsOneWidget);
    expect(find.text('Tersedia · 2'), findsOneWidget);
    expect(find.text('Terjual · 1'), findsOneWidget);
    expect(find.text('Linen midi dress 100'), findsOneWidget);
    expect(find.text('Linen midi dress 102'), findsOneWidget);
    expect(find.text('S · Good · Bandung'), findsNWidgets(3));

    await tester.tap(find.text('Terjual · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Linen midi dress 102'), findsOneWidget);
    expect(find.text('Linen midi dress 100'), findsNothing);
    expect(find.text('Terjual'), findsOneWidget); // badge

    await tester.tap(find.text('Tersedia · 2'));
    await tester.pumpAndSettle();
    expect(find.text('Linen midi dress 102'), findsNothing);
    expect(find.text('Tersedia'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('daftar kosong menampilkan petunjuk', (tester) async {
    await _pumpPage(tester, api: FakeFavoriteApi(available: 0, sold: 0));
    expect(find.text('Belum ada favorit'), findsOneWidget);
    expect(find.text('Semua · 0'), findsOneWidget);
  });

  testWidgets('error memuat bisa dicoba lagi', (tester) async {
    final api = FakeFavoriteApi()..failList = true;
    await _pumpPage(tester, api: api);
    expect(find.text('Favorit gagal dimuat'), findsOneWidget);

    api.failList = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Semua · 3'), findsOneWidget);
  });

  testWidgets('sheet catatan menyimpan lewat PATCH', (tester) async {
    final api = await _pumpPage(tester);

    await tester.tap(find.byTooltip('Aksi favorit').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah catatan'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan pribadi'), findsOneWidget);
    expect(find.text('0 / 1000'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'Cocok untuk kondangan bulan depan.',
    );
    await tester.pump();
    expect(find.text('34 / 1000'), findsOneWidget);
    await tester.tap(find.text('Simpan catatan'));
    await tester.pumpAndSettle();

    final patch = api.requests.singleWhere((r) => r.method == 'PATCH');
    expect(patch.url.path, '/api/v1/favorites/3/');
    expect(jsonDecode(patch.body), {
      'note': 'Cocok untuk kondangan bulan depan.',
    });
    expect(find.text('Catatan disimpan'), findsOneWidget);
    expect(find.text('Cocok untuk kondangan bulan depan.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hapus dari menu kartu setelah konfirmasi', (tester) async {
    final api = await _pumpPage(tester);

    await tester.tap(find.byTooltip('Aksi favorit').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus dari favorit'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus dari favorit?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(api.requestsTo('/api/v1/favorites/3/', 'DELETE'), hasLength(1));
    expect(find.text('Semua · 2'), findsOneWidget);
    expect(find.text('Dihapus dari favorit.'), findsOneWidget);
  });

  testWidgets('sesi habis di server kembali ke ajakan masuk', (tester) async {
    final api = FakeFavoriteApi()..sessionExpired = true;
    await _pumpPage(tester, api: api);

    expect(api.session.isLoggedIn, isFalse);
    expect(find.text('Masuk untuk melihat favorit'), findsOneWidget);
  });

  testWidgets('kartu membuka detail listing dan hati di detail sinkron', (
    tester,
  ) async {
    final api = await _pumpPage(tester);

    await tester.tap(find.text('Linen midi dress 101'));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/listings/101/'), hasLength(1));
    expect(find.byTooltip('Hapus dari favorit'), findsOneWidget);

    // Hapus favorit dari detail, lalu kembali: daftar ikut berubah.
    await tester.tap(find.byTooltip('Hapus dari favorit'));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/favorites/2/', 'DELETE'), hasLength(1));
    expect(find.byTooltip('Simpan ke favorit'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Linen midi dress 101'), findsNothing);
    expect(find.text('Semua · 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tombol hati: guest diminta masuk, member menyimpan', (
    tester,
  ) async {
    final api = FakeFavoriteApi(available: 0, sold: 0);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FavoriteButton(session: api.session, listingId: 77),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Simpan ke favorit'));
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali.'), findsOneWidget);
    expect(api.requestsTo('/api/v1/favorites/', 'POST'), isEmpty);

    await tester.enterText(find.byType(TextFormField).at(0), 'david');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    // Setelah masuk, aksi simpan dilanjutkan.
    expect(api.requestsTo('/api/v1/favorites/', 'POST'), hasLength(1));
    expect(find.byTooltip('Hapus dari favorit'), findsOneWidget);
    expect(find.text('Disimpan ke favorit.'), findsOneWidget);
  });

  testWidgets('login pada modal tidak menghilangkan konteks aksi favorit', (
    tester,
  ) async {
    final api = FakeFavoriteApi(available: 0, sold: 0);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FavoriteButton(session: api.session, listingId: 77),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Simpan ke favorit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'david');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(api.session.isLoggedIn, isTrue);
    expect(api.requestsTo('/api/v1/favorites/', 'POST'), hasLength(1));
    expect(find.text('Disimpan ke favorit.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
