import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/main.dart';

import 'listings/fake_listing_api.dart';

void main() {
  testWidgets('Beranda renders and local interactions work', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MyApp(listingService: FakeListingApi().service));
    await tester.pumpAndSettle();

    expect(find.text('Baru masuk'), findsOneWidget);
    expect(find.text('Flutter Demo Home Page'), findsNothing);
    expect(find.text('Beranda'), findsOneWidget);

    await tester.tap(find.text('Top').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    // Favorit tersimpan di server, jadi guest diminta masuk dulu.
    await tester.tap(find.byTooltip('Simpan ke favorit').first);
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke Pakelagi'), findsOneWidget);
    await tester.tapAt(const Offset(195, 20)); // tutup sheet
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke Pakelagi'), findsNothing);
    expect(find.byTooltip('Hapus dari favorit'), findsNothing);

    await tester.scrollUntilVisible(
      find.byTooltip('Filter'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih kategori'), findsOneWidget);
    await tester.tap(find.widgetWithText(ActionChip, 'Dress'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih kategori'), findsNothing);
  });

  testWidgets('Navigasi membuka setiap modul dan bisa kembali', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MyApp(listingService: FakeListingApi().service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Katalog'));
    await tester.pumpAndSettle();
    expect(find.text('Katalog Pakaian'), findsOneWidget);

    await tester.tap(find.text('Jual'));
    await tester.pumpAndSettle();
    expect(find.text('Pasang Listing'), findsOneWidget);

    await tester.tap(find.text('Jurnal'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cari panduan'), findsOneWidget);

    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Profil dan Akun'), findsOneWidget);

    await tester.tap(find.text('Laporan'));
    await tester.pumpAndSettle();
    expect(find.text('Laporan dan Moderasi'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Profil dan Akun'), findsOneWidget);

    await tester.tap(find.text('Beranda'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Favorit'));
    await tester.pumpAndSettle();
    expect(find.text('Favorit saya'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Favorit'), findsOneWidget);
    expect(find.text('Favorit saya'), findsNothing);

    final lihatKatalog = find.descendant(
      of: find.widgetWithText(Row, 'Baru masuk'),
      matching: find.text('Lihat semua'),
    );
    await tester.scrollUntilVisible(
      lihatKatalog,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(lihatKatalog);
    await tester.pumpAndSettle();
    expect(find.text('Katalog Pakaian'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Beranda scrolls on narrow mobile screens without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MyApp(listingService: FakeListingApi().service));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Lemarimu penuh cerita.'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pasang iklan'));
    await tester.tap(find.text('Pasang iklan'));
    await tester.pumpAndSettle();
    expect(find.text('Pasang Listing'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Pasang Listing'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
