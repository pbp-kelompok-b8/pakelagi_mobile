import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/favorites/services/favorite_service.dart';

import 'fake_favorite_api.dart';

void main() {
  test('fetchAll mengikuti semua halaman lewat ?page=', () async {
    final api = FakeFavoriteApi(available: 25, sold: 0);
    await api.login();

    final favorites = await FavoriteService(api.session).fetchAll();

    expect(favorites, hasLength(25));
    final pages = api.requestsTo('/api/v1/favorites/').toList();
    expect(pages, hasLength(2));
    expect(pages.first.url.queryParameters, isEmpty);
    expect(pages.last.url.queryParameters, {'page': '2'});
  });

  test('JSON favorit diolah jadi model, termasuk detail kartu', () async {
    final api = FakeFavoriteApi(available: 1, sold: 0);
    await api.login();

    final favorite = (await FavoriteService(api.session).fetchAll()).single;

    expect(favorite.id, 1);
    expect(favorite.listing.id, 100);
    expect(favorite.listing.price, 145000);
    expect(favorite.listing.isAvailable, isTrue);
    expect(favorite.listing.shortCity, 'Bandung');
    expect(favorite.listing.details, 'S · Good · Bandung');
    expect(favorite.hasNote, isFalse);
  });

  test('PWS lama tanpa size/condition/city tetap terbaca', () async {
    final api = FakeFavoriteApi(available: 1, sold: 0)..legacyFields = true;
    await api.login();

    final favorite = (await FavoriteService(api.session).fetchAll()).single;

    expect(favorite.listing.size, '');
    expect(favorite.listing.city, '');
    expect(favorite.listing.details, '');
  });

  test(
    'add, updateNote, dan remove memakai endpoint dan token yang benar',
    () async {
      final api = FakeFavoriteApi(available: 0, sold: 0);
      await api.login();
      final service = FavoriteService(api.session);

      final created = await service.add(42);
      final post = api.requestsTo('/api/v1/favorites/', 'POST').single;
      expect(jsonDecode(post.body), {'listing_id': 42});
      expect(post.headers['Authorization'], 'Token test-token');
      expect(created.listing.id, 42);

      final updated = await service.updateNote(created.id, 'Tanya COD');
      final patch = api
          .requestsTo('/api/v1/favorites/${created.id}/', 'PATCH')
          .single;
      expect(jsonDecode(patch.body), {'note': 'Tanya COD'});
      expect(updated.note, 'Tanya COD');

      await service.remove(created.id);
      expect(
        api.requestsTo('/api/v1/favorites/${created.id}/', 'DELETE'),
        hasLength(1),
      );
      expect(api.favorites, isEmpty);
    },
  );

  test('error validasi catatan dikembalikan per field', () async {
    final api = FakeFavoriteApi(available: 1, sold: 0);
    await api.login();

    expect(
      () => FavoriteService(api.session).updateNote(1, 'x' * 1001),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having((e) => e.fieldError('note'), 'note', isNotNull),
      ),
    );
  });
}
