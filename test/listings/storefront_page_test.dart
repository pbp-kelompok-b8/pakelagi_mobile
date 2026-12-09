import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/listing_detail_page.dart';

import 'fake_listing_api.dart';

void main() {
  testWidgets('etalase dibuka dari detail: tab Dijual lalu Terjual', (
    tester,
  ) async {
    final api = FakeListingApi();
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: ListingDetailPage(listingId: 7, service: api.service)),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Lihat etalase'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat etalase'));
    await tester.pumpAndSettle();

    // Tamu pun bisa membuka etalase (endpoint publik).
    expect(api.requestsTo('/api/v1/listings/sellers/1/'), hasLength(1));
    expect(find.text('Etalase Nina Arum'), findsOneWidget);
    expect(find.text('Dijual (2)'), findsOneWidget);
    expect(find.text('Kemeja flanel 41'), findsOneWidget);
    expect(find.text('Kemeja flanel 61'), findsNothing);

    await tester.tap(find.text('Terjual (1)'));
    await tester.pumpAndSettle();
    expect(api.requests.last.url.queryParameters['tab'], 'terjual');
    expect(find.text('Kemeja flanel 61'), findsOneWidget);
    expect(find.text('Kemeja flanel 41'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
