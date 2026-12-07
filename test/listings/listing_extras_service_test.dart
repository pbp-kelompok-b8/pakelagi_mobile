import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/listings/models/listing.dart';

import 'fake_listing_api.dart';

void main() {
  group('ListingService moderasi', () {
    test('status moderator dibaca dari endpoint moderasi', () async {
      final api = FakeListingApi();
      expect(await api.service.refreshModeratorStatus(), isFalse); // tamu
      await api.session.login('nugraha', 'rahasia');
      expect(await api.service.refreshModeratorStatus(), isFalse);
      api.moderator = true;
      expect(await api.service.refreshModeratorStatus(), isTrue);
      expect(api.session.isModerator, isTrue);
      await api.session.logout();
      expect(api.session.isModerator, isFalse);
    });

    test('daftar moderasi mengirim status dan pencarian', () async {
      final api = FakeListingApi()..moderator = true;
      await api.session.login('nugraha', 'rahasia');
      final page = await api.service.fetchModeration(
        status: 'Hidden',
        query: ' flanel ',
      );
      expect(api.requests.last.url.queryParameters, {
        'status': 'Hidden',
        'q': 'flanel',
      });
      expect(page.results.single.id, 33);
      expect(page.results.single.sellerName, 'Nina Arum');
      expect(page.counts['Hidden'], 1);
    });

    test('moderate mengirim aksi dan 409 diteruskan', () async {
      final api = FakeListingApi()..moderator = true;
      await api.session.login('nugraha', 'rahasia');
      final hidden = await api.service.moderate(31, 'hide');
      expect(hidden.isHidden, isTrue);
      await expectLater(
        api.service.moderate(32, 'unhide'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
      );
    });
  });

  group('ListingService upload foto', () {
    test('upload mengembalikan URL untuk image_url', () async {
      final api = FakeListingApi();
      await api.session.login('nugraha', 'rahasia');
      final progress = <double>[];
      final photo = await api.service.uploadPhoto(
        List<int>.filled(1024, 1),
        onProgress: progress.add,
      );
      expect(photo.url, 'https://pakelagi.test/api/v1/listings/photos/foto-1/');
      expect(progress.last, 1.0);
      final upload = api.requestsTo('/api/v1/listings/photos/', 'POST').single;
      expect(upload.headers['content-type'], startsWith('multipart/form-data'));
    });

    test('error validasi foto diteruskan per field', () async {
      final api = FakeListingApi()..failUpload = true;
      await api.session.login('nugraha', 'rahasia');
      await expectLater(
        api.service.uploadPhoto([1, 2, 3]),
        throwsA(
          isA<ApiException>().having(
            (e) => e.fieldError('image'),
            'image',
            'File bukan gambar yang valid.',
          ),
        ),
      );
    });
  });

  test('detail membaca cart_item_id dan chat_id bila ada', () {
    final detail = ListingDetail.fromJson({
      ...FakeListingApi().detail(5),
      'cart_item_id': 9,
      'chat_id': 4,
    });
    expect(detail.cartItemId, 9);
    expect(detail.chatId, 4);
    final old = ListingDetail.fromJson(FakeListingApi().detail(5));
    expect(old.cartItemId, isNull);
    expect(old.copyWith(cartItemId: () => 3).cartItemId, 3);
  });
}
