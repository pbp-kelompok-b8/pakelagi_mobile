import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/my_listings_page.dart';

import 'fake_listing_api.dart';

Future<FakeListingApi> _pumpLoggedIn(
  WidgetTester tester, {
  bool moderator = false,
}) async {
  final api = FakeListingApi()..moderator = moderator;
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await api.session.login('nugraha', 'rahasia');
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: MyListingsPage(service: api.service)),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('menu Moderasi tidak muncul untuk member biasa', (tester) async {
    await _pumpLoggedIn(tester);
    expect(find.text('Kemeja flanel 21'), findsOneWidget);
    expect(find.text('Moderasi'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('moderator menyembunyikan dan memunculkan listing', (
    tester,
  ) async {
    final api = await _pumpLoggedIn(tester, moderator: true);

    await tester.tap(find.text('Moderasi'));
    await tester.pumpAndSettle();
    expect(find.text('Moderasi listing'), findsOneWidget);
    expect(find.text('Semua (3)'), findsOneWidget);
    expect(find.text('Disembunyikan (1)'), findsOneWidget);

    // Sembunyikan listing 31 (masih Dijual).
    await tester.tap(find.text('Sembunyikan').first);
    await tester.pumpAndSettle();
    expect(find.text('Sembunyikan listing?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sembunyikan'));
    await tester.pumpAndSettle();
    final hide = api.requestsTo('/api/v1/listings/31/moderate/', 'POST');
    expect(hide.single.body, '{"action":"hide"}');
    expect(api.moderationStatuses[31], 'Hidden');
    expect(find.text('Listing disembunyikan.'), findsOneWidget);
    expect(find.text('Disembunyikan (2)'), findsOneWidget);

    // Filter Disembunyikan lalu munculkan kembali listing 33.
    await tester.tap(find.text('Disembunyikan (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Munculkan'), findsNWidgets(2));
    await tester.tap(find.text('Munculkan').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Munculkan'));
    await tester.pumpAndSettle();
    expect(api.moderationStatuses[33], 'Available');
    // Listing yang dimunculkan keluar dari filter Disembunyikan.
    expect(find.text('Munculkan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('akun yang kehilangan akses melihat pesan khusus moderator', (
    tester,
  ) async {
    final api = await _pumpLoggedIn(tester, moderator: true);
    api.moderator = false; // akses dicabut setelah menu tampil
    await tester.tap(find.text('Moderasi'));
    await tester.pumpAndSettle();
    expect(find.text('Khusus moderator'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
