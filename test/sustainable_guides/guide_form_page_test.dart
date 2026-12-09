import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/sustainable_guides/models/guide.dart';
import 'package:pakelagi_mobile/sustainable_guides/screens/guide_form_page.dart';

import 'fake_guide_api.dart';

/// Pembungkus rute untuk menangkap nilai return `Navigator.pop(context, true)`.
Future<bool?> _pumpFormWithResultCapture(
  WidgetTester tester,
  FakeGuideApi fake, {
  Guide? initialDraft,
  required void Function(bool? result) onResult,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                final res = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GuideFormPage(
                      initialDraft: initialDraft,
                      api: fake.api,
                    ),
                  ),
                );
                onResult(res);
              },
              child: const Text('Buka Form'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Buka Form'));
  await tester.pumpAndSettle();
  return null;
}

void main() {
  testWidgets('memvalidasi field wajib dan skema https pada URL thumbnail', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await _pumpFormWithResultCapture(tester, fake, onResult: (_) {});

    // Submit kosong
    await tester.tap(find.text('Kirim untuk ditinjau'));
    await tester.pumpAndSettle();

    expect(find.text('Judul panduan wajib diisi.'), findsOneWidget);
    expect(find.text('Ringkasan wajib diisi.'), findsOneWidget);
    expect(find.text('Isi panduan wajib diisi.'), findsOneWidget);

    // Uji URL non-https ditolak
    final urlField = find.byType(TextFormField).at(3);
    await tester.ensureVisible(urlField);
    await tester.enterText(urlField, 'http://tidak-aman.com/img.png');
    await tester.tap(find.text('Kirim untuk ditinjau'));
    await tester.pumpAndSettle();

    expect(
      find.text('Tautan gambar harus berupa URL https:// yang valid.'),
      findsOneWidget,
    );
    expect(fake.requests, isEmpty);
  });

  testWidgets('mode buat baru memperbarui counter karakter dan mengirim POST', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await fake.loginAsMember();
    bool? poppedResult;

    await _pumpFormWithResultCapture(
      tester,
      fake,
      onResult: (res) => poppedResult = res,
    );

    expect(find.text('Tulis draf'), findsOneWidget);
    expect(find.text('0 / 300'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Tips Mencuci Denim');
    await tester.tap(find.text('Perbaikan'));
    await tester.pump();
    await tester.enterText(fields.at(1), 'Ringkasan singkat.');
    await tester.pump();

    expect(find.text('18 / 300'), findsOneWidget);

    await tester.ensureVisible(fields.at(2));
    await tester.enterText(fields.at(2), '## 1. Balik celana\nCuci dingin.');
    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'https://cdn.example.com/denim.png');

    await tester.tap(find.text('Kirim untuk ditinjau'));
    await tester.pumpAndSettle();

    expect(poppedResult, isTrue);
    expect(fake.requests.last.method, 'POST');
    final body = jsonDecode(fake.requests.last.body) as Map<String, dynamic>;
    expect(body['category'], 'PERBAIKAN');
    expect(body['title'], 'Tips Mencuci Denim');
    expect(body['image_url'], 'https://cdn.example.com/denim.png');
  });

  testWidgets('mode ubah mengisi data awal dan mengirim PATCH ke ID draf', (
    tester,
  ) async {
    final fake = FakeGuideApi();
    await fake.loginAsMember();
    final existing = Guide.fromJson(fake.drafts.first);
    bool? poppedResult;

    await _pumpFormWithResultCapture(
      tester,
      fake,
      initialDraft: existing,
      onResult: (res) => poppedResult = res,
    );

    expect(find.text('Ubah draf'), findsOneWidget);
    expect(find.text('Simpan perubahan'), findsOneWidget);
    expect(find.text('Draf Menunggu Review'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Draf Menunggu Review (Revisi)',
    );
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();

    expect(poppedResult, isTrue);
    expect(fake.requests.last.method, 'PATCH');
    expect(fake.requests.last.url.path, '/api/v1/guides/${existing.id}/');
    final body = jsonDecode(fake.requests.last.body) as Map<String, dynamic>;
    expect(body['title'], 'Draf Menunggu Review (Revisi)');
  });

  testWidgets('menampilkan error validasi per field dari respons 400 DRF', (
    tester,
  ) async {
    final fake = FakeGuideApi(
      createError: FakeGuideApi.jsonResponse({
        'title': ['Judul tidak boleh hanya berisi tag HTML.'],
      }, statusCode: 400),
    );
    await fake.loginAsMember();

    await _pumpFormWithResultCapture(tester, fake, onResult: (_) {});

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '<b>Judul</b>');
    await tester.enterText(fields.at(1), 'Ringkasan valid.');
    await tester.ensureVisible(fields.at(2));
    await tester.enterText(fields.at(2), 'Isi valid.');

    await tester.tap(find.text('Kirim untuk ditinjau'));
    await tester.pumpAndSettle();

    expect(
      find.text('Judul tidak boleh hanya berisi tag HTML.'),
      findsOneWidget,
    );

    // Mengubah isi field menghapus error server untuk field tersebut
    await tester.ensureVisible(fields.at(0));
    await tester.enterText(fields.at(0), 'Judul Bersih');
    await tester.pumpAndSettle();

    expect(
      find.text('Judul tidak boleh hanya berisi tag HTML.'),
      findsNothing,
    );
  });
}