import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/account/login_page.dart';
import 'package:pakelagi_mobile/sustainable_guides/screens/jurnal_page.dart';
import 'package:pakelagi_mobile/sustainable_guides/screens/my_drafts_page.dart';

import 'fake_guide_api.dart';

Future<void> _pumpJurnal(WidgetTester tester, FakeGuideApi fake) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: JurnalPage(api: fake.api, session: fake.session),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('memuat daftar jurnal, Pilihan editor, dan bagian Terbaru', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await _pumpJurnal(tester, fake);

    expect(find.text('Jurnal'), findsOneWidget);
    expect(find.text('Pilihan editor'), findsOneWidget);
    expect(find.text('Terbaru'), findsOneWidget);
    // Artikel bisa muncul di Pilihan editor sekaligus Terbaru, jadi cukup cek >= 1.
    expect(find.text('Cara Merawat Sepatu Kanvas'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('menangani daftar kosong tanpa crash dan menyembunyikan Pilihan editor', (
    tester,
  ) async {
    final fake = FakeGuideApi(publishedGuides: []);
    await _pumpJurnal(tester, fake);

    expect(find.text('Pilihan editor'), findsNothing);
    expect(
      find.text('Belum ada panduan untuk kategori atau pencarian ini.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter kategori mengirim parameter API dan pencarian menyaring lokal', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await _pumpJurnal(tester, fake);

    // Pilih chip kategori "Perbaikan"
    await tester.tap(find.text('Perbaikan').first);
    await tester.pumpAndSettle();
    expect(fake.requests.last.url.queryParameters, {'category': 'PERBAIKAN'});
    expect(find.text('Pilihan editor'), findsNothing);
    expect(find.text('Menjahit Kancing Lepas Sendiri'), findsOneWidget);

    // Kembali ke "Semua" lalu gunakan kolom pencarian
    await tester.tap(find.text('Semua'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Cari panduan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tote bag');
    await tester.pumpAndSettle();

    expect(find.text('Pilihan editor'), findsNothing);
    expect(find.text('Mengubah Kaos Lama Jadi Tote Bag'), findsOneWidget);
    expect(find.text('Cara Merawat Sepatu Kanvas'), findsNothing);
  });

  testWidgets('menampilkan error state dan dapat memuat ulang via Coba lagi', (
    tester,
  ) async {
    final fake = FakeGuideApi(
      publishedError: FakeGuideApi.jsonResponse(
        {'detail': 'Server error'},
        statusCode: 500,
      ),
    );
    await _pumpJurnal(tester, fake);

    expect(find.text('Coba lagi'), findsOneWidget);

    // Perbaiki respons server lalu tekan Coba lagi
    fake.publishedError = null;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Pilihan editor'), findsOneWidget);
    expect(find.text('Terbaru'), findsOneWidget);
  });

  testWidgets('tombol Tulis mengarahkan ke LoginPage jika belum login lalu ke MyDraftsPage', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await _pumpJurnal(tester, fake);

    await tester.scrollUntilVisible(
      find.text('Tulis'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Tulis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tulis'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);

    // Isi kredensial dan tekan Masuk
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'erza');
    await tester.enterText(fields.at(1), 'rahasia123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(fake.session.isLoggedIn, isTrue);
    expect(find.byType(MyDraftsPage), findsOneWidget);
    expect(find.text('Draf jurnal'), findsOneWidget);
  });
}