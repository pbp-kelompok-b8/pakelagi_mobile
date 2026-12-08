import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';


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
  });
}
