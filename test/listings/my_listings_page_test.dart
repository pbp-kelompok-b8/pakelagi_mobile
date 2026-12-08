import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/my_listings_page.dart';

import 'fake_listing_api.dart';

Future<void> _pumpSell(WidgetTester tester, FakeListingApi api) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: MyListingsPage(service: api.service)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _login(WidgetTester tester) async {
  await tester.tap(find.text('Masuk'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, 'nugraha');
  await tester.enterText(find.byType(TextFormField).last, 'rahasia');
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
  await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tamu diminta masuk, lalu melihat listing miliknya', (
    tester,
  ) async {
    final api = FakeListingApi();
    await _pumpSell(tester, api);

    expect(find.text('Pasang Listing'), findsOneWidget);
    expect(find.text('Masuk untuk mulai berjualan'), findsOneWidget);
    expect(api.requests, isEmpty);

    await _login(tester);

    expect(api.session.isLoggedIn, isTrue);
    expect(find.text('Kelola listing milikmu, nugraha.'), findsOneWidget);
    expect(find.text('Kemeja flanel 21'), findsOneWidget);
    expect(find.text('Semua (2)'), findsOneWidget);

    await tester.ensureVisible(find.text('Terjual (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terjual (1)'));
    await tester.pumpAndSettle();
    expect(api.requests.last.url.queryParameters['status'], 'terjual');

    await tester.tap(find.byTooltip('Menu akun'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk untuk mulai berjualan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profil belum lengkap menampilkan gerbang profil', (
    tester,
  ) async {
    final api = FakeListingApi()..profileComplete = false;
    await _pumpSell(tester, api);
    await _login(tester);
    expect(find.text('Satu langkah lagi'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Lengkapi profil dulu'), findsOneWidget);
    expect(api.requestsTo('/api/v1/listings/mine/'), isEmpty);
    await tester.tap(find.text('Lengkapi profil'));
    await tester.pumpAndSettle();
    expect(find.text('Satu langkah lagi'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(api.session.isLoggedIn, isTrue);
    expect(find.text('Lengkapi profil dulu'), findsOneWidget);

    await tester.tap(find.text('Lengkapi profil'));
    await tester.pumpAndSettle();
    api.profileComplete = true;
    api.session.setProfileComplete(true);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Kemeja flanel 21'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('form memvalidasi isian lalu menerbitkan listing', (
    tester,
  ) async {
    final api = FakeListingApi();
    await _pumpSell(tester, api);
    await _login(tester);

    await tester.tap(find.text('Pasang listing baru'));
    await tester.pumpAndSettle();
    expect(find.text('Pasang Listing Baru'), findsOneWidget);

    final list = find
        .descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    final submit = find.text('Terbitkan listing');
    await tester.scrollUntilVisible(submit, 300, scrollable: list);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/listings/', 'POST'), isEmpty);
    expect(find.text('Pilih kategori.'), findsOneWidget);
    expect(find.text('Judul minimal 5 karakter.'), findsOneWidget);
    // Tunggu SnackBar peringatan hilang supaya tidak menutupi tombol submit.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Deskripsi wajib diisi.'), findsOneWidget);

    Future<void> fill(String label, String text) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.scrollUntilVisible(field, -300, scrollable: list);
      await tester.enterText(field, text);
    }

    Future<void> pick(String label) async {
      final chip = find.text(label);
      await tester.scrollUntilVisible(chip, 300, scrollable: list);
      await tester.tap(chip);
      await tester.pump();
    }

    await fill('URL gambar', 'https://img.test/kemeja.jpg');
    await fill('Judul', 'Kemeja linen putih');
    await fill('Harga', '120000');
    await pick('Outerwear');
    await pick('XL');
    await pick('Like New');

    final city = find.widgetWithText(TextFormField, 'Kota atau area umum');
    await tester.scrollUntilVisible(city, 300, scrollable: list);
    await tester.enterText(city, 'Depok');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Depok').last);
    await tester.pumpAndSettle();

    final description = find.widgetWithText(
      TextFormField,
      'Ceritakan kondisi, bahan, dan ukuran detail',
    );
    await tester.scrollUntilVisible(description, 300, scrollable: list);
    await tester.enterText(description, 'Linen adem, tidak ada noda.');

    await tester.scrollUntilVisible(submit, 300, scrollable: list);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    final post = api.requestsTo('/api/v1/listings/', 'POST').single;
    final body = jsonDecode(post.body) as Map<String, dynamic>;
    expect(post.headers['Authorization'], 'Token test-token');
    expect(body['title'], 'Kemeja linen putih');
    expect(body['category'], 'Outerwear');
    expect(body['size'], 'XL');
    expect(body['condition'], 'Like New');
    expect(body['price'], 120000);
    expect(body['city'], 'Kota Depok, Jawa Barat');
    expect(body['latitude'], '-6.402484');

    // Kembali ke "Listing saya" dengan notifikasi sukses.
    expect(find.text('Pasang listing baru'), findsOneWidget);
    expect(find.textContaining('sudah terbit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('error validasi server tampil di field', (tester) async {
    final api = FakeListingApi();
    await _pumpSell(tester, api);
    await _login(tester);
    await tester.tap(find.text('Pasang listing baru'));
    await tester.pumpAndSettle();

    final list = find
        .descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.enterText(
      find.widgetWithText(TextFormField, 'URL gambar'),
      'https://img.test/a.jpg',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Judul'),
      'Barang tolak server',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Harga'), '5000');
    for (final label in ['Top', 'M', 'Good']) {
      await tester.scrollUntilVisible(find.text(label), 300, scrollable: list);
      await tester.tap(find.text(label));
      await tester.pump();
    }
    final city = find.widgetWithText(TextFormField, 'Kota atau area umum');
    await tester.scrollUntilVisible(city, 300, scrollable: list);
    await tester.enterText(city, 'Bogor');
    final description = find.widgetWithText(
      TextFormField,
      'Ceritakan kondisi, bahan, dan ukuran detail',
    );
    await tester.scrollUntilVisible(description, 300, scrollable: list);
    await tester.enterText(description, 'Masih bagus.');
    await tester.scrollUntilVisible(
      find.text('Terbitkan listing'),
      300,
      scrollable: list,
    );
    await tester.tap(find.text('Terbitkan listing'));
    await tester.pumpAndSettle();

    expect(find.text('Pasang Listing Baru'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('URL gambar tidak bisa dipakai.'),
      -300,
      scrollable: list,
    );
    expect(find.text('URL gambar tidak bisa dipakai.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
