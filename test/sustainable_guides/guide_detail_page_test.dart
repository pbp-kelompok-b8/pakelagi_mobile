import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/profiles/screens/public_profile_page.dart';
import 'package:pakelagi_mobile/sustainable_guides/models/guide.dart';
import 'package:pakelagi_mobile/sustainable_guides/screens/guide_detail_page.dart';

import 'fake_guide_api.dart';

// Representasi tiga backtick untuk fenced code block Markdown.
const _codeFence = '\x60\x60\x60';

Future<void> _pumpDetail(
  WidgetTester tester,
  FakeGuideApi fake, {
  required Guide guide,
  List<Guide> relatedGuides = const [],
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: GuideDetailPage(
        guide: guide,
        relatedGuides: relatedGuides,
        api: fake.api,
        session: fake.session,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('merender metadata, inisial penulis, dan seluruh blok Markdown', (
    tester,
  ) async {
    const markdown = '''
## Ringkasan Perawatan

Gunakan **air dingin** dan *detergen lembut* dengan `siklus pelan`.
Kunjungi [Pakelagi](https://pakelagi.example.com) untuk info lain.

> **Tips komunitas**
> Jemur di tempat teduh agar warna tidak pudar.

- Pisahkan warna terang
- Hindari pemutih

1. Rendam 10 menit
2. Bilas hingga bersih

| Bahan | Suhu Air |
| --- | --- |
| Katun | 30 C |
| Wol | Dingin |

$_codeFence
cuci --mode=lembut
$_codeFence
''';

    final detailJson = guideJson(
      id: 1,
      author: 7,
      authorName: 'Rafif A.',
      title: 'Panduan Markdown Lengkap',
      ringkasan: 'Ringkasan singkat perawatan pakaian harian.',
      konten: markdown,
    );
    final fake = FakeGuideApi(
      publishedGuides: [
        detailJson,
        guideJson(id: 2, title: 'Artikel Rekomendasi'),
      ],
    );
    final guide = Guide.fromJson(detailJson);

    await _pumpDetail(tester, fake, guide: guide);

    final verticalScroll = find.byType(Scrollable).first;

    expect(find.text('Panduan Markdown Lengkap'), findsOneWidget);
    expect(find.text('Rafif A.'), findsOneWidget);
    expect(find.text('RA'), findsOneWidget); // Fallback inisial saat avatar_url kosong
    expect(find.text('Ringkasan Perawatan'), findsOneWidget);
    expect(find.text('Tips komunitas'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('cuci --mode=lembut'),
      250,
      scrollable: verticalScroll,
    );
    expect(find.text('Bahan', findRichText: true), findsOneWidget);
    expect(find.text('Katun', findRichText: true), findsOneWidget);
    expect(find.text('cuci --mode=lembut'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Artikel Rekomendasi'),
      250,
      scrollable: verticalScroll,
    );
    expect(find.text('Baca juga'), findsOneWidget);
    expect(find.text('Artikel Rekomendasi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mengetuk baris penulis member membuka PublicProfilePage', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    final guide = Guide.fromJson(fake.publishedGuides.first);

    await _pumpDetail(tester, fake, guide: guide);

    await tester.tap(find.text('Rafif A.'));
    await tester.pumpAndSettle();

    expect(find.byType(PublicProfilePage), findsOneWidget);
    expect(find.text('Profil publik'), findsOneWidget);
    expect(find.text('Depok'), findsOneWidget);
  });

  testWidgets('penulis admin Tim Pakelagi tidak membuka PublicProfilePage', (
    tester,
  ) async {
    final adminGuideJson = guideJson(
      id: 50,
      author: 1,
      authorName: 'Tim Pakelagi',
      title: 'Panduan Resmi Editorial',
    );
    final fake = FakeGuideApi(publishedGuides: [adminGuideJson]);
    final guide = Guide.fromJson(adminGuideJson);

    await _pumpDetail(tester, fake, guide: guide);

    expect(find.text('TP'), findsOneWidget);
    await tester.tap(find.text('Tim Pakelagi'));
    await tester.pumpAndSettle();

    expect(find.byType(PublicProfilePage), findsNothing);
    expect(find.byType(GuideDetailPage), findsOneWidget);
  });

  testWidgets('tombol Bagikan menyalin tautan panduan ke clipboard', (
    tester,
  ) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final fake = FakeGuideApi();
    final guide = Guide.fromJson(fake.publishedGuides.first);

    await _pumpDetail(tester, fake, guide: guide);

    await tester.tap(find.byTooltip('Bagikan panduan'));
    await tester.pumpAndSettle();

    expect(copiedText, endsWith('/guides/1/'));
    expect(find.text('Tautan panduan disalin ke clipboard.'), findsOneWidget);
  });
}