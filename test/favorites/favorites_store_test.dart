import 'package:flutter_test/flutter_test.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/favorites/favorites_store.dart';

import 'fake_favorite_api.dart';

void main() {
  test('satu store per sesi', () {
    final api = FakeFavoriteApi();
    expect(FavoritesStore.of(api.session), same(api.store));
    expect(
      FavoritesStore.of(FakeFavoriteApi().session),
      isNot(same(api.store)),
    );
  });

  test('toggle menyimpan lalu menghapus favorit', () async {
    final api = FakeFavoriteApi(available: 0, sold: 0);
    await api.login();
    final store = api.store;

    expect(await store.toggle(55), isTrue);
    expect(store.isFavorited(55), isTrue);
    expect(api.requestsTo('/api/v1/favorites/', 'POST'), hasLength(1));

    expect(await store.toggle(55), isFalse);
    expect(store.isFavorited(55, fallback: true), isFalse);
    expect(api.requestsTo('/api/v1/favorites/1/', 'DELETE'), hasLength(1));
  });

  test('dua ketukan cepat hanya mengirim satu POST', () async {
    final api = FakeFavoriteApi(available: 0, sold: 0);
    await api.login();

    await Future.wait([api.store.toggle(55), api.store.toggle(55)]);

    expect(api.requestsTo('/api/v1/favorites/', 'POST'), hasLength(1));
    expect(api.store.isFavorited(55), isTrue);
  });

  test(
    'hapus favorit yang statusnya baru diketahui dari API listing',
    () async {
      final api = FakeFavoriteApi(available: 1, sold: 0); // listing 100
      await api.login();
      final store = api.store;

      // Belum dimuat: status memakai is_favorited dari API listing.
      expect(store.isFavorited(100, fallback: true), isTrue);
      expect(await store.toggle(100, fallback: true), isFalse);

      // Store memuat daftar dulu untuk mendapat id favorit, lalu DELETE.
      expect(api.requestsTo('/api/v1/favorites/'), hasLength(1));
      expect(api.requestsTo('/api/v1/favorites/1/', 'DELETE'), hasLength(1));
      expect(store.isFavorited(100, fallback: true), isFalse);
    },
  );

  test('sesi server habis (403) menghapus sesi dan isi store', () async {
    final api = FakeFavoriteApi();
    await api.login();
    await api.store.refresh();
    expect(api.store.items, hasLength(3));

    api.sessionExpired = true;
    await expectLater(api.store.toggle(999), throwsA(isA<ApiException>()));
    await pumpEventQueue(); // logout berjalan di belakang

    expect(api.session.isLoggedIn, isFalse);
    expect(api.store.items, isEmpty);
    expect(api.store.loaded, isFalse);
  });

  test('403 profil belum lengkap hanya menandai profil', () async {
    final api = FakeFavoriteApi();
    await api.login();
    api.profileComplete = false;

    await api.store.refresh();

    expect(api.session.isLoggedIn, isTrue);
    expect(api.session.profileComplete, isFalse);
    expect(api.store.error?.isProfileIncomplete, isTrue);
  });

  test('logout mengosongkan favorit', () async {
    final api = FakeFavoriteApi();
    await api.login();
    await api.store.refresh();

    await api.session.logout();

    expect(api.store.items, isEmpty);
    expect(api.store.isFavorited(100), isFalse);
  });

  test('updateNote dan remove memperbarui daftar', () async {
    final api = FakeFavoriteApi(available: 2, sold: 0);
    await api.login();
    final store = api.store;
    await store.refresh();
    final first = store.items.first;

    await store.updateNote(first, 'Cocok untuk kondangan');
    expect(store.items.first.note, 'Cocok untuk kondangan');

    await store.remove(store.items.first);
    expect(store.items, hasLength(1));
    expect(store.isFavorited(first.listing.id), isFalse);
  });
}
