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
}
