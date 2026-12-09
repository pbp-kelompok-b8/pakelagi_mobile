import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/account/login_page.dart';
import 'package:pakelagi_mobile/sustainable_guides/screens/guide_detail_page.dart';
import 'package:pakelagi_mobile/sustainable_guides/screens/my_drafts_page.dart';

import 'fake_guide_api.dart';

Future<void> _pumpDrafts(WidgetTester tester, FakeGuideApi fake) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: MyDraftsPage(key: UniqueKey(), api: fake.api, session: fake.session),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('menampilkan ajakan login saat belum masuk dan membuka LoginPage', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await _pumpDrafts(tester, fake);

    expect(find.text('Masuk untuk mengelola draf'), findsOneWidget);
    await tester.tap(find.text('Masuk ke akun'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('menampilkan keempat status draf beserta aksi dan catatan moderator', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await fake.loginAsMember();
    await _pumpDrafts(tester, fake);

    // 1. PENDING
    expect(find.text('Menunggu tinjauan'), findsOneWidget);
    expect(find.text('Draf Menunggu Review'), findsOneWidget);
    expect(find.text('Ubah'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);

    // 2. DISETUJUI & Terbit
    expect(find.text('Terbit'), findsOneWidget);
    expect(find.text('Draf Sudah Terbit'), findsOneWidget);

    // 3. DISETUJUI (terjadwal)
    await tester.scrollUntilVisible(
      find.text('Draf Terjadwal Terbit'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Disetujui'), findsOneWidget);

    // 4. DITOLAK
    await tester.scrollUntilVisible(
      find.text('Catatan moderator'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ditolak'), findsOneWidget);
    expect(
      find.text('Mohon lengkapi langkah perawatan dengan lebih rinci.'),
      findsOneWidget,
    );
  });

  testWidgets('konfirmasi hapus memanggil DELETE dan menyegarkan daftar draf', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await fake.loginAsMember();
    await _pumpDrafts(tester, fake);

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Hapus draf ini?'), findsOneWidget);

    // Ketuk tombol Hapus di dalam AlertDialog
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Hapus'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      fake.requests.any(
        (r) => r.method == 'DELETE' && r.url.path == '/api/v1/guides/10/',
      ),
      isTrue,
    );
    expect(find.text('Draf Menunggu Review'), findsNothing);
    expect(
      find.text('Draf "Draf Menunggu Review" berhasil dihapus.'),
      findsOneWidget,
    );
  });

  testWidgets('mengetuk kartu draf berstatus Terbit membuka GuideDetailPage', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await fake.loginAsMember();
    await _pumpDrafts(tester, fake);

    await tester.tap(find.text('Draf Sudah Terbit'));
    await tester.pumpAndSettle();

    expect(find.byType(GuideDetailPage), findsOneWidget);
  });

  testWidgets('membedakan 403 profil belum lengkap dengan 403 akses ditolak', (
    tester,
  ) async {
    // Kasus 1: profil belum lengkap -> tombol harus "Coba lagi" (bukan "Masuk ulang")
    final incompleteFake = FakeGuideApi(
      submissionsError: FakeGuideApi.jsonResponse({
        'error': {
          'code': 'profile_incomplete',
          'message': 'Lengkapi profil untuk mengelola panduan.',
        },
      }, statusCode: 403),
    );
    await incompleteFake.loginAsMember(profileComplete: false);
    await _pumpDrafts(tester, incompleteFake);

    expect(
      find.text('Lengkapi profil untuk mengelola panduan.'),
      findsOneWidget,
    );
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Masuk ulang'), findsNothing);

    // Kasus 2: 403 umum tanpa code profile_incomplete -> tombol "Masuk ulang"
    final forbiddenFake = FakeGuideApi(
      submissionsError: FakeGuideApi.jsonResponse(
        {'detail': 'Akses ditolak.'},
        statusCode: 403,
      ),
    );
    await forbiddenFake.loginAsMember();
    await _pumpDrafts(tester, forbiddenFake);

    expect(find.text('Masuk ulang'), findsOneWidget);
  });
}