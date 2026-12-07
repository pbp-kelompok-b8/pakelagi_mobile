import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/main.dart';

import '../listings/fake_listing_api.dart';

Future<FakeListingApi> _pumpApp(
  WidgetTester tester, {
  FakeListingApi? api,
}) async {
  final fake = api ?? FakeListingApi(total: 6);
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MyApp(listingService: fake.service));
  await tester.pumpAndSettle();
  return fake;
}

Finder get _berandaScroll => find.byType(Scrollable).first;

void main() {
  testWidgets('Beranda memuat listing, banner, dan jumlah kategori dari API', (
    tester,
  ) async {
    final api = await _pumpApp(tester);

    // Listing terbaru dari GET /api/v1/listings/.
    await tester.scrollUntilVisible(
      find.text('Kemeja flanel 1'),
      300,
      scrollable: _berandaScroll,
    );
    expect(find.text('Rp85.001'), findsWidgets);
    expect(find.text('Listing terbaru dari penjual Pakelagi'), findsOneWidget);

    // Harga banner = Outerwear termurah (fake: harga 85000 + id).
    final outerwear = api.requests.where(
      (r) =>
          r.url.queryParameters['category'] == 'Outerwear' &&
          r.url.queryParameters['sort'] == 'harga_terendah',
    );
    expect(outerwear, hasLength(1));

    // Jumlah kategori dari GET /api/v1/categories/.
    expect(api.requestsTo('/api/v1/categories/'), hasLength(1));
    await tester.scrollUntilVisible(
      find.text('12 item'),
      300,
      scrollable: _berandaScroll,
    );

    // Bagian kota memakai filter kota yang persis.
    expect(
      api.requests.where(
        (r) => r.url.queryParameters['city'] == 'Kota Bandung, Jawa Barat',
      ),
      hasLength(1),
    );
    expect(find.text('Pilihan di Bandung'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('banner menampilkan harga Outerwear termurah', (tester) async {
    await _pumpApp(tester);
    expect(find.text('Outerwear hangat, mulai Rp85.001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chip kategori menyaring "Baru masuk" lewat API', (tester) async {
    final api = await _pumpApp(tester);

    await tester.tap(find.text('Dress').first);
    await tester.pumpAndSettle();

    final last = api.requestsTo('/api/v1/listings/').last;
    expect(last.url.queryParameters['category'], 'Dress');
    expect(find.text('Listing Dress terbaru'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Dress pilihan 1'),
      300,
      scrollable: _berandaScroll,
    );
    expect(find.text('Kemeja flanel 1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pencarian Beranda membuka Katalog dengan kata kunci', (
    tester,
  ) async {
    final api = await _pumpApp(tester);

    await tester.enterText(find.byType(TextField).first, 'flanel');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Katalog Pakaian'), findsOneWidget);
    expect(api.requestsTo('/api/v1/listings/').last.url.queryParameters, {
      'q': 'flanel',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Lihat koleksi" membuka Katalog berkategori Outerwear', (
    tester,
  ) async {
    final api = await _pumpApp(tester);

    await tester.tap(find.text('Lihat koleksi'));
    await tester.pumpAndSettle();

    expect(find.text('Katalog Pakaian'), findsOneWidget);
    final last = api.requestsTo('/api/v1/listings/').last;
    expect(last.url.queryParameters, {'category': 'Outerwear'});
    expect(find.text('Outerwear pilihan 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kartu Beranda membuka detail listing', (tester) async {
    final api = await _pumpApp(tester);

    final card = find.text('Kemeja flanel 2');
    await tester.scrollUntilVisible(card, 300, scrollable: _berandaScroll);
    await tester.ensureVisible(card.first);
    await tester.pumpAndSettle();
    await tester.tap(card.first);
    await tester.pumpAndSettle();

    expect(api.requestsTo('/api/v1/listings/2/'), hasLength(1));
    expect(find.text('Nina Arum'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Nina Arum'), findsNothing);
    expect(card, findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Beranda menampilkan error dan bisa dicoba lagi', (tester) async {
    final api = FakeListingApi()..failCatalog = true;
    await _pumpApp(tester, api: api);

    await tester.scrollUntilVisible(
      find.text('Listing gagal dimuat'),
      300,
      scrollable: _berandaScroll,
    );
    // Banner jatuh ke kalimat tanpa harga.
    await tester.scrollUntilVisible(
      find.text('Outerwear hangat untuk musim hujan'),
      -300,
      scrollable: _berandaScroll,
    );

    api.failCatalog = false;
    await tester.scrollUntilVisible(
      find.text('Coba lagi'),
      300,
      scrollable: _berandaScroll,
    );
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Kemeja flanel 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
