import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/sustainable_guides/models/guide.dart';

import 'fake_guide_api.dart';

void main() {
  group('Guide & GuideCategory model', () {
    test('fromJson memakai default aman ketika field opsional null/kosong', () {
      final guide = Guide.fromJson({
        'id': 5,
        'category': 'SLOW_FASHION',
        'title': 'Panduan Denim',
        'ringkasan': 'Ringkas.',
        'konten': 'Isi.',
        'author_name': '   ',
        'rejected_notes': '',
      });

      expect(guide.id, 5);
      expect(guide.authorName, 'Tim Pakelagi');
      expect(guide.displayCategory, 'Slow Fashion');
      expect(guide.readTimeLabel, '1 menit baca');
      expect(guide.rejectedNotes, isNull);
      expect(guide.status, 'PENDING');
    });

    test('toPayload memangkas spasi berlebih dan hanya menyertakan field form', () {
      const guide = Guide(
        category: 'PERBAIKAN',
        title: '  Jahit Kancing  ',
        ringkasan: '  Ringkasan cepat  ',
        konten: '  Isi panduan  ',
        imageUrl: '  https://example.com/img.png  ',
      );

      expect(guide.toPayload(), {
        'category': 'PERBAIKAN',
        'title': 'Jahit Kancing',
        'ringkasan': 'Ringkasan cepat',
        'konten': 'Isi panduan',
        'image_url': 'https://example.com/img.png',
      });
    });

    test('GuideCategory.formOptions mengecualikan opsi Semua', () {
      expect(GuideCategory.formOptions.any((c) => c.apiValue == null), isFalse);
      expect(GuideCategory.labelFor('CONSCIOUS_SHOPPING'), 'Conscious Shopping');
      expect(GuideCategory.labelFor('KODE_ASING'), 'KODE_ASING');
    });
  });

  group('GuideApi', () {
    test('getPublishedGuides mendukung filter kategori dan membungkus hasil', () async {
      final fake = FakeGuideApi();

      final all = await fake.api.getPublishedGuides();
      expect(all.length, 4);
      expect(fake.requests.last.url.queryParameters, isEmpty);

      final filtered = await fake.api.getPublishedGuides(category: 'PERBAIKAN');
      expect(filtered.length, 1);
      expect(filtered.first.category, 'PERBAIKAN');
      expect(fake.requests.last.url.queryParameters, {'category': 'PERBAIKAN'});
    });

    test('getGuideDetail mengambil detail berdasarkan ID dan melempar 404 jika tidak ada', () async {
      final fake = FakeGuideApi();

      final detail = await fake.api.getGuideDetail(1);
      expect(detail.title, 'Cara Merawat Sepatu Kanvas');

      await expectLater(
        () => fake.api.getGuideDetail(999),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    test('getMySubmissions mendukung format object DRF maupun list langsung', () async {
      final fake = FakeGuideApi();
      await fake.loginAsMember();

      final res = await fake.api.getMySubmissions();
      expect(res.count, 4);
      expect(res.pendingCount, 1);
      expect(res.results.first.status, 'PENDING');
      expect(
        fake.requests.last.headers['Authorization'],
        'Token test-token-123',
      );

      // Verifikasi fallback jika endpoint mengembalikan array langsung
      final listFake = FakeGuideApi(
        customHandler: (req) async {
          if (req.url.path == '/api/v1/guides/my-submissions/') {
            return FakeGuideApi.jsonResponse([
              guideJson(id: 21, status: 'PENDING', isPublished: false),
            ]);
          }
          return null;
        },
      );
      final listRes = await listFake.api.getMySubmissions();
      expect(listRes.count, 1);
      expect(listRes.pendingCount, 1);
    });

    test('createDraft, updateDraft, dan deleteDraft mengirim method dan payload yang tepat', () async {
      final fake = FakeGuideApi();
      await fake.loginAsMember();

      // POST
      final created = await fake.api.createDraft(
        const Guide(
          category: 'REUSE',
          title: 'Tas dari Jeans Bekas',
          ringkasan: 'Memanfaatkan celana denim lama.',
          konten: '## Bahan\nCelana denim lama.',
        ),
      );
      expect(created.id, isNotNull);
      expect(created.status, 'PENDING');
      expect(fake.requests.last.method, 'POST');

      // PATCH
      final updated = await fake.api.updateDraft(
        created.id!,
        const Guide(
          category: 'REUSE',
          title: 'Tas Tote dari Jeans Bekas',
          ringkasan: 'Versi revisi ringkasan.',
          konten: '## Bahan\nCelana denim lama dan gunting.',
        ),
      );
      expect(updated.title, 'Tas Tote dari Jeans Bekas');
      expect(fake.requests.last.method, 'PATCH');
      final patchBody =
          jsonDecode(fake.requests.last.body) as Map<String, dynamic>;
      expect(patchBody['title'], 'Tas Tote dari Jeans Bekas');

      // DELETE
      await fake.api.deleteDraft(created.id!);
      expect(fake.requests.last.method, 'DELETE');
      expect(fake.drafts.any((d) => d['id'] == created.id), isFalse);
    });

    test('getAuthorAvatarUrl membaca format nested profile maupun flat', () async {
      final fake = FakeGuideApi(
        profiles: {
          7: {
            'profile': {
              'user_id': 7,
              'display_name': 'Rafif A.',
              'avatar_url': 'https://cdn.example.com/rafif.png',
            },
          },
          8: {'avatar_url': 'https://cdn.example.com/flat.png'},
        },
      );

      expect(
        await fake.api.getAuthorAvatarUrl(7),
        'https://cdn.example.com/rafif.png',
      );
      expect(
        await fake.api.getAuthorAvatarUrl(8),
        'https://cdn.example.com/flat.png',
      );
    });
  });
}