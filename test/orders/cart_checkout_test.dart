import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/listings/screens/listing_detail_page.dart';

import '../listings/fake_listing_api.dart';

/// Buka detail listing 7 sebagai pembeli yang sudah login.
Future<FakeListingApi> _openDetailAsBuyer(WidgetTester tester) async {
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
  return api;
}

Future<void> _tapVisible(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tambah ke keranjang, checkout, lalu bayar (simulasi)', (
    tester,
  ) async {
    final api = await _openDetailAsBuyer(tester);

    await _tapVisible(tester, 'Tambah ke keranjang');
    expect(api.cart.values, [7]);
    expect(find.text('Lihat keranjang'), findsOneWidget);

    await _tapVisible(tester, 'Lihat keranjang');
    expect(find.text('Kemeja flanel 7'), findsOneWidget);
    expect(find.text('Rp85.007'), findsWidgets);

    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.text('Ringkasan pesanan'), findsOneWidget);
    expect(api.cart, isEmpty); // item pindah ke pesanan

    await tester.tap(find.text('Bayar Rp85.007'));
    await tester.pumpAndSettle();
    final pay = api.requestsTo('/api/v1/orders/1/pay/', 'POST').single;
    expect(pay.body, '{"method":"bank_transfer","simulate":"success"}');
    expect(find.text('Pembayaran berhasil'), findsOneWidget);
    expect(api.orders[1], 'paid');
    expect(tester.takeException(), isNull);
  });

  testWidgets('kalah rebutan: barang sudah dibeli orang lain', (tester) async {
    final api = await _openDetailAsBuyer(tester);
    await _tapVisible(tester, 'Tambah ke keranjang');
    await _tapVisible(tester, 'Lihat keranjang');
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();

    api.loseNextPurchase = true;
    await tester.tap(find.text('Bayar Rp85.007'));
    await tester.pumpAndSettle();
    expect(find.text('Barang sudah dibeli orang lain'), findsOneWidget);
    expect(api.orders[1], 'cancelled');
    expect(tester.takeException(), isNull);
  });
}
