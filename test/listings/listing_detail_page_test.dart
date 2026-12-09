import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/listing_detail_page.dart';

import 'fake_listing_api.dart';

Future<void> _pumpDetail(
  WidgetTester tester,
  FakeListingApi api, {
  int id = 1,
  void Function(Object?)? onResult,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                final result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) =>
                        ListingDetailPage(listingId: id, service: api.service),
                  ),
                );
                onResult?.call(result);
              },
              child: const Text('buka'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('buka'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('detail membuang kontrol pemilik segera ketika sesi berubah', (
    tester,
  ) async {
    final api = FakeListingApi(owner: true);
    await api.session.login('nina', 'sandi');
    await _pumpDetail(tester, api);
    expect(find.text('Ubah'), findsOneWidget);
    await api.session.login('akun-baru', 'sandi');
    await tester.pumpAndSettle();
    expect(find.text('Ubah'), findsNothing);
    expect(find.text('Hapus'), findsNothing);
    expect(find.text('Tandai terjual'), findsNothing);
  });

  testWidgets('status 401 login ulang hanya memuat ulang detail tanpa replay', (
    tester,
  ) async {
    final api = FakeListingApi(owner: true)..expireMutation = true;
    await api.session.login('nina', 'sandi');
    await _pumpDetail(tester, api);
    await tester.ensureVisible(find.text('Tandai terjual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai terjual'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk kembali'), findsOneWidget);
    await tester.tap(find.text('Masuk kembali'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'nina');
    await tester.enterText(find.byType(TextFormField).at(1), 'sandi');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/listings/1/status/', 'POST'), hasLength(1));
    expect(api.requestsTo('/api/v1/listings/1/'), hasLength(2));
  });

  testWidgets(
    'konfirmasi hapus dari sesi lama tidak dikirim setelah login berubah',
    (tester) async {
      final api = FakeListingApi(owner: true);
      await api.session.login('nina', 'sandi');
      await _pumpDetail(tester, api);
      await tester.ensureVisible(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await api.session.login('akun-baru', 'sandi');
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();
      expect(api.requestsTo('/api/v1/listings/1/', 'DELETE'), isEmpty);
    },
  );

  testWidgets('kartu penjual membuka profil publik tanpa guard login', (
    tester,
  ) async {
    final api = FakeListingApi();
    await _pumpDetail(tester, api);
    await tester.scrollUntilVisible(find.text('Lihat profil penjual'), 200);
    await tester.ensureVisible(find.text('Lihat profil penjual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat profil penjual'));
    await tester.pumpAndSettle();
    expect(find.text('Profil publik'), findsOneWidget);
    expect(find.text('Masuk'), findsNothing);
  });

  testWidgets('detail menampilkan data listing dari API', (tester) async {
    final api = FakeListingApi();
    Object? result = 'belum';
    await _pumpDetail(tester, api, onResult: (r) => result = r);

    expect(find.text('Kemeja flanel 1'), findsOneWidget);
    expect(find.text('Rp85.001'), findsOneWidget);
    expect(find.text('Nina Arum'), findsOneWidget);
    expect(find.text('Listing milikmu'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Flanel tebal, kancing lengkap.'),
      200,
    );
    expect(find.text('Tersedia lokal'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('listing yang tidak ada menampilkan pesan 404', (tester) async {
    await _pumpDetail(tester, FakeListingApi(), id: 404);
    expect(find.text('Listing tidak ditemukan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pemilik bisa menandai terjual lalu menghapus', (tester) async {
    final api = FakeListingApi(owner: true);
    Object? result;
    await _pumpDetail(tester, api, onResult: (r) => result = r);

    await tester.ensureVisible(find.text('Tandai terjual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai terjual'));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/listings/1/status/', 'POST'), hasLength(1));
    expect(find.text('Jual lagi'), findsOneWidget);
    expect(find.text('Terjual'), findsOneWidget);

    await tester.ensureVisible(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus listing?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(api.requestsTo('/api/v1/listings/1/', 'DELETE'), hasLength(1));
    expect(result, isTrue);
    expect(find.text('buka'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pemilik bisa mengubah listing lewat form', (tester) async {
    final api = FakeListingApi(owner: true);
    Object? result;
    await _pumpDetail(tester, api, onResult: (r) => result = r);

    await tester.ensureVisible(find.text('Ubah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah Listing'), findsOneWidget);

    // Form terisi dari detail; cukup ganti judul lalu simpan.
    final title = find.widgetWithText(TextFormField, 'Judul');
    expect(
      tester.widget<TextFormField>(title).controller?.text,
      'Kemeja flanel 1',
    );
    await tester.enterText(title, 'Kemeja flanel merah hitam');
    // Fixture tidak punya foto; isi URL supaya lolos validasi.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'URL gambar'),
      'https://img.test/flanel.jpg',
    );
    final save = find.text('Simpan perubahan');
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();

    final patch = api.requestsTo('/api/v1/listings/1/', 'PATCH').single;
    expect(jsonDecode(patch.body)['title'], 'Kemeja flanel merah hitam');
    expect(jsonDecode(patch.body)['condition'], 'Good');
    expect(jsonDecode(patch.body)['city'], 'Kota Bandung, Jawa Barat');
    expect(find.text('Kemeja flanel merah hitam'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(tester.takeException(), isNull);
  });
}
