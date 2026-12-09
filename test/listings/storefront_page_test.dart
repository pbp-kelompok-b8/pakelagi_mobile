import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/listing_detail_page.dart';
import 'package:pakelagi_mobile/listings/screens/storefront_page.dart';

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
    expect(find.text('Nina Arum'), findsOneWidget);
    expect(find.text('NA'), findsOneWidget);
    expect(find.text('Lemari kecil berisi linen dan wol.'), findsOneWidget);
    // Tamu tidak melihat kontak, hanya ajakan masuk.
    expect(
      find.text('Masuk dan lengkapi profil untuk melihat kontak penjual.'),
      findsOneWidget,
    );
    expect(find.text('Dijual · 2'), findsOneWidget);
    expect(find.text('Kemeja flanel 41'), findsOneWidget);
    expect(find.text('Kemeja flanel 61'), findsNothing);

    await tester.ensureVisible(find.text('Terjual · 1'));
    await tester.tap(find.text('Terjual · 1'));
    await tester.pumpAndSettle();
    expect(
      api
          .requestsTo('/api/v1/listings/sellers/1/')
          .last
          .url
          .queryParameters['tab'],
      'terjual',
    );
    expect(find.text('Kemeja flanel 61'), findsOneWidget);
    expect(find.text('Kemeja flanel 41'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('akun yang login melihat kontak dan bisa membukanya', (
    tester,
  ) async {
    final api = FakeListingApi();
    final opened = <Uri>[];
    await api.session.login('nina', 'sandi');
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: StorefrontPage(
          service: api.service,
          sellerId: 1,
          openLink: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kontak penjual · Instagram'), findsOneWidget);
    expect(find.text('IG'), findsOneWidget);
    await tester.tap(find.text('@nina.lemari'));
    await tester.pumpAndSettle();
    expect(opened.single.toString(), 'https://instagram.com/nina.lemari');
  });
}
