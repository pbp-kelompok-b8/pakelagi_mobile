import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/listing_catalog_page.dart';

import 'fake_listing_api.dart';

Future<void> _pumpCatalog(WidgetTester tester, FakeListingApi api) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ListingCatalogPage(service: api.service)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('katalog memuat listing dari API', (tester) async {
    final api = FakeListingApi(total: 3);
    await _pumpCatalog(tester, api);

    expect(find.text('Katalog Pakaian'), findsOneWidget);
    expect(find.text('Kemeja flanel 1'), findsOneWidget);
    expect(find.text('Rp85.001'), findsOneWidget);
    expect(find.text('3 pakaian · Terbaru'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sudah semua. Cek lagi nanti untuk listing baru.'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('kategori, pencarian, dan filter dikirim sebagai parameter', (
    tester,
  ) async {
    final api = FakeListingApi();
    await _pumpCatalog(tester, api);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Dress'));
    await tester.pumpAndSettle();
    expect(api.requests.last.url.queryParameters['category'], 'Dress');

    await tester.enterText(find.byType(TextField), 'flanel');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(api.requests.last.url.queryParameters, {
      'q': 'flanel',
      'category': 'Dress',
    });

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    expect(find.text('Filter katalog'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'XL'));
    await tester.tap(find.widgetWithText(FilterChip, 'Harga terendah'));
    await tester.pump();
    await tester.tap(find.text('Terapkan'));
    await tester.pumpAndSettle();

    final query = api.requests.last.url.queryParametersAll;
    expect(query['size'], ['XL']);
    expect(query['sort'], ['harga_terendah']);
    expect(find.text('1'), findsOneWidget); // badge jumlah filter

    await tester.tap(find.text('Hapus filter'));
    await tester.pumpAndSettle();
    expect(api.requests.last.url.queryParameters, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scroll ke bawah memuat halaman berikutnya', (tester) async {
    final api = FakeListingApi(total: 15);
    await _pumpCatalog(tester, api);

    expect(api.requestsTo('/api/v1/listings/'), hasLength(1));
    await tester.scrollUntilVisible(
      find.text('Kemeja flanel 15'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(api.requests.last.url.queryParameters['page'], '2');
    await tester.scrollUntilVisible(
      find.text('Sudah semua. Cek lagi nanti untuk listing baru.'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(api.requestsTo('/api/v1/listings/'), hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('error jaringan bisa dicoba lagi', (tester) async {
    final api = FakeListingApi()..failCatalog = true;
    await _pumpCatalog(tester, api);

    expect(find.text('Katalog gagal dimuat'), findsOneWidget);
    api.failCatalog = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Kemeja flanel 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kartu membuka halaman detail', (tester) async {
    final api = FakeListingApi();
    await _pumpCatalog(tester, api);

    await tester.tap(find.text('Kemeja flanel 2'));
    await tester.pumpAndSettle();
    expect(find.text('Nina Arum'), findsOneWidget);
    expect(api.requestsTo('/api/v1/listings/2/'), hasLength(1));

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Katalog Pakaian'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
