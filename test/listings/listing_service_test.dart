import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';

import '../core/authentication_fixture.dart';

import 'package:pakelagi_mobile/listings/models/listing.dart';
import 'package:pakelagi_mobile/listings/models/listing_filter.dart';
import 'package:pakelagi_mobile/listings/services/listing_service.dart';

// Contoh nyata dari GET /api/v1/listings/1/ di PWS.
const _detailJson = {
  'id': 1,
  'title': 'Kemeja flanel kotak merah',
  'brand': 'Uniqlo',
  'category': 'Top',
  'size': 'M',
  'condition': 'Good',
  'price': 85000,
  'image_url': 'https://images.example/flanel.jpg',
  'city': 'Kota Bandung, Jawa Barat',
  'status': 'Available',
  'sustainability_tags': ['Tersedia lokal', 'Memperpanjang usia pakaian'],
  'is_favorited': false,
  'created_at': '2026-10-30T15:30:48.726902Z',
  'description': 'Flanel tebal warna merah-hitam.',
  'is_repairable': false,
  'is_upcycled': false,
  'is_locally_available': true,
  'extends_clothing_life': true,
  'sold_at': null,
  'updated_at': '2026-10-30T15:30:48.714146Z',
  'seller': {'id': 1, 'display_name': 'Nina Arum', 'active_listings': 10},
  'is_owner': false,
  'latitude': null,
  'longitude': null,
};

ListingService _service(MockClientHandler handler) => ListingService(
  ApiSession(baseUrl: 'https://pakelagi.test', client: MockClient(handler)),
);

void main() {
  group('ListingFilter', () {
    test('nilai berulang diurutkan sesuai daftar resmi backend', () {
      const filter = ListingFilter(
        query: '  kemeja  ',
        category: 'Top',
        sizes: {'XL', 'S'},
        conditions: {'Fair', 'Like New'},
        priceMin: 10000,
        priceMax: 200000,
        city: 'Depok',
        tags: {'extends', 'repairable'},
        sort: ListingSort.hargaTerendah,
      );

      expect(filter.toQuery(page: 3), {
        'q': 'kemeja',
        'category': 'Top',
        'size': ['S', 'XL'],
        'condition': ['Like New', 'Fair'],
        'price_min': '10000',
        'price_max': '200000',
        'city': 'Depok',
        'tag': ['repairable', 'extends'],
        'sort': 'harga_terendah',
        'page': '3',
      });
      expect(filter.sheetFilterCount, 9);
    });
  });

  group('Model', () {
    test('JSON tidak lengkap tidak membuat crash', () {
      final listing = Listing.fromJson(const {'id': '5', 'price': null});
      expect(listing.id, 5);
      expect(listing.price, 0);
      expect(listing.status, ListingChoices.statusAvailable);
      expect(ListingPage.fromJson(null).results, isEmpty);
      expect(
        ListingDetail.fromJson(const {}).seller.displayName,
        'Penjual Pakelagi',
      );
    });
  });

  group('ListingService', () {
    test('katalog mengirim filter dan membaca halaman', () async {
      late Uri url;
      final service = _service((request) async {
        url = request.url;
        return http.Response(
          jsonEncode({
            'count': 13,
            'next': 'http://pakelagi.test/api/v1/listings/?page=2',
            'previous': null,
            'results': [_detailJson],
          }),
          200,
        );
      });

      final page = await service.fetchCatalog(
        const ListingFilter(category: 'Dress', sizes: {'M'}),
      );

      expect(url.path, '/api/v1/listings/');
      expect(url.queryParametersAll, {
        'category': ['Dress'],
        'size': ['M'],
      });
      expect(page.count, 13);
      expect(page.hasNext, isTrue);
      expect(page.results.single.title, 'Kemeja flanel kotak merah');
    });

    test('listing saya membaca jumlah per tab', () async {
      late Uri url;
      final service = _service((request) async {
        url = request.url;
        return http.Response(
          jsonEncode({
            'count': 0,
            'next': null,
            'results': [],
            'status': 'terjual',
            'counts': {
              'all': 4,
              'tersedia': 3,
              'terjual': 1,
              'disembunyikan': 0,
            },
          }),
          200,
        );
      });

      final page = await service.fetchMine(tab: MineTab.terjual, page: 2);
      expect(url.path, '/api/v1/listings/mine/');
      expect(url.queryParameters, {'status': 'terjual', 'page': '2'});
      expect(page.counts['all'], 4);
      expect(page.hasNext, isFalse);
    });

    test('ubah status dan hapus memakai token', () async {
      final requests = <http.Request>[];
      final session = authenticatedSession((request) async {
        requests.add(request);
        if (request.method == 'DELETE') return http.Response('', 204);
        return http.Response(
          jsonEncode({..._detailJson, 'status': 'Sold', 'is_owner': true}),
          200,
        );
      });

      await session.login('nina', 'sandi');
      final service = ListingService(session);
      final sold = await service.setStatus(1, ListingChoices.statusSold);
      await service.delete(1);

      expect(sold.isSold, isTrue);
      expect(requests[0].method, 'POST');
      expect(requests[0].url.path, '/api/v1/listings/1/status/');
      expect(jsonDecode(requests[0].body), {'status': 'Sold'});
      expect(requests[0].headers['Authorization'], 'Token test-token');
      expect(requests[1].method, 'DELETE');
      expect(requests[1].headers['Authorization'], 'Token test-token');
    });

    test('status 409 diteruskan sebagai ApiException', () async {
      final service = _service((request) async {
        return http.Response(
          jsonEncode({
            'detail': 'Listing yang disembunyikan moderator tidak bisa diubah statusnya.',
          }),
          409,
        );
      });

      await expectLater(
        service.setStatus(1, ListingChoices.statusSold),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.message, 'message', contains('moderator')),
        ),
      );
    });

    test('pencarian lokasi', () async {
      final service = _service(
        (request) async => http.Response(
          jsonEncode({
            'query': 'Depok',
            'status': 'ok',
            'results': [
              {
                'title': 'Depok',
                'subtitle': 'Jawa Barat',
                'city': 'Kota Depok, Jawa Barat',
                'lat': '-6.402484',
                'lon': '106.794243',
              },
            ],
            'attribution': 'Data lokasi © OpenStreetMap contributors',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );

      final result = await service.searchLocations('Depok');
      expect(result.status, 'ok');
      expect(result.results.single.city, 'Kota Depok, Jawa Barat');
      expect(result.results.single.latitude, closeTo(-6.402484, 1e-6));
      expect(result.attribution, contains('OpenStreetMap'));
    });
  });
}
