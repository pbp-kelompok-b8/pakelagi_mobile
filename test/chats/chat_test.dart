import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/listing_detail_page.dart';

import '../listings/fake_listing_api.dart';

void main() {
  testWidgets('chat penjual: kirim pesan, balasan masuk lewat polling', (
    tester,
  ) async {
    final api = FakeListingApi();
    await api.session.login('nugraha', 'rahasia');
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: ListingDetailPage(listingId: 7, service: api.service)),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Chat penjual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat penjual'));
    await tester.pumpAndSettle();
    expect(api.requestsTo('/api/v1/chats/', 'POST'), hasLength(1));
    expect(find.text('Mulai percakapan'), findsOneWidget);

    // Teks berisi tag HTML tetap tampil apa adanya (tidak dirender).
    await tester.enterText(find.byType(TextField), '<b>Masih ada, kak?</b>');
    await tester.tap(find.byTooltip('Kirim'));
    await tester.pumpAndSettle();
    expect(find.text('<b>Masih ada, kak?</b>'), findsOneWidget);

    // Penjual membalas; pesan muncul setelah satu putaran polling (5 detik).
    api.sellerReplies(7, 'Masih, kak.');
    expect(find.text('Masih, kak.'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Masih, kak.'), findsOneWidget);
    final polls = api.requestsTo('/api/v1/chats/7/messages/');
    expect(polls.last.url.queryParameters['after'], isNotNull);
    expect(tester.takeException(), isNull);
  });
}
