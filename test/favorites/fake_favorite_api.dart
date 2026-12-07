import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/favorites/favorites_store.dart';
import 'package:pakelagi_mobile/listings/services/listing_service.dart';

/// Backend palsu untuk API favorit (dan sedikit API akun/listing yang
/// dibutuhkan layar favorit). Menyimpan semua request untuk diperiksa test.
class FakeFavoriteApi {
  FakeFavoriteApi({int available = 2, int sold = 1}) {
    for (var i = 0; i < available + sold; i++) {
      _add(100 + i, status: i < available ? 'Available' : 'Sold');
    }
  }

  final List<Map<String, dynamic>> favorites = [];
  final List<http.Request> requests = [];
  int _nextId = 1;

  bool profileComplete = true;
  bool failList = false;

  /// Simulasi sesi server yang sudah habis: semua request favorit -> 403.
  bool sessionExpired = false;

  /// Hilangkan `size`/`condition`/`city` seperti PWS versi lama.
  bool legacyFields = false;

  late final ApiSession session = ApiSession(
    baseUrl: 'https://pakelagi.test',
    client: MockClient(_handle),
  );
  late final ListingService listingService = ListingService(session);
  FavoritesStore get store => FavoritesStore.of(session);

  Iterable<http.Request> requestsTo(String path, [String method = 'GET']) =>
      requests.where((r) => r.url.path == path && r.method == method);

  Future<void> login() => session.login('david', 'rahasia');

  static Map<String, dynamic> listing(int id, {String status = 'Available'}) =>
      {
        'id': id,
        'title': 'Linen midi dress $id',
        'price': 145000,
        'category': 'Dress',
        'size': 'S',
        'condition': 'Good',
        'city': 'Kota Bandung, Jawa Barat',
        'image_url': '',
        'status': status,
      };

  Map<String, dynamic> _add(int listingId, {String status = 'Available'}) {
    final favorite = {
      'id': _nextId++,
      'listing': listing(listingId, status: status),
      'note': '',
      'created_at': '2026-12-01T10:00:00Z',
      'updated_at': '2026-12-01T10:00:00Z',
    };
    // Backend mengurutkan favorit terbaru lebih dulu.
    favorites.insert(0, favorite);
    return favorite;
  }

  Map<String, dynamic> _view(Map<String, dynamic> favorite) {
    if (!legacyFields) return favorite;
    final listing = Map<String, dynamic>.from(favorite['listing'] as Map)
      ..remove('size')
      ..remove('condition')
      ..remove('city');
    return {...favorite, 'listing': listing};
  }

  http.Response _json(Object? body, [int code = 200]) => http.Response(
    body == null ? '' : jsonEncode(body),
    code,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    final method = request.method;

    if (path == '/accounts/login/') {
      return http.Response(
        '',
        200,
        headers: {'set-cookie': 'csrftoken=tok; Path=/'},
      );
    }
    if (path == '/api/v1/accounts/login/') {
      return _json({
        'account': {'id': 7, 'username': 'david', 'email': 'd@x.id'},
        'profile_complete': profileComplete,
      });
    }
    if (path == '/api/v1/accounts/logout/') return _json({'detail': 'ok'});

    if (path.startsWith('/api/v1/favorites/')) {
      if (sessionExpired) {
        return _json({
          'detail': 'Authentication credentials were not provided.',
        }, 403);
      }
      if (!profileComplete) {
        return _json({
          'detail': 'Lengkapi profil untuk mengakses favorit.',
        }, 403);
      }
    }

    if (path == '/api/v1/favorites/' && method == 'GET') {
      if (failList) return _json({'detail': 'boom'}, 500);
      final page = int.tryParse(request.url.queryParameters['page'] ?? '') ?? 1;
      final start = (page - 1) * 20;
      final end = (start + 20).clamp(0, favorites.length);
      return _json({
        'count': favorites.length,
        'next': end < favorites.length
            ? 'http://pakelagi.test/api/v1/favorites/?page=${page + 1}'
            : null,
        'previous': null,
        'results': [
          for (final f in favorites.sublist(start.clamp(0, end), end)) _view(f),
        ],
      });
    }
    if (path == '/api/v1/favorites/' && method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final listingId = body['listing_id'] as int;
      for (final f in favorites) {
        if ((f['listing'] as Map)['id'] == listingId) return _json(_view(f));
      }
      return _json(_view(_add(listingId)), 201);
    }
    final match = RegExp(r'^/api/v1/favorites/(\d+)/$').firstMatch(path);
    if (match != null) {
      final id = int.parse(match.group(1)!);
      final index = favorites.indexWhere((f) => f['id'] == id);
      if (index < 0) return _json({'detail': 'No Favorite matches.'}, 404);
      if (method == 'DELETE') {
        favorites.removeAt(index);
        return _json(null, 204);
      }
      if (method == 'PATCH') {
        final note = (jsonDecode(request.body) as Map)['note'] as String;
        if (note.length > 1000) {
          return _json({
            'note': [
              'Pastikan field ini tidak memiliki lebih dari 1000 karakter.',
            ],
          }, 400);
        }
        favorites[index] = {...favorites[index], 'note': note};
      }
      return _json(_view(favorites[index]));
    }

    final detail = RegExp(r'^/api/v1/listings/(\d+)/$').firstMatch(path);
    if (detail != null) {
      final id = int.parse(detail.group(1)!);
      return _json({
        ...listing(id),
        'brand': 'Uniqlo',
        'sustainability_tags': <String>[],
        'is_favorited': favorites.any((f) => (f['listing'] as Map)['id'] == id),
        'created_at': '2026-11-20T10:00:00Z',
        'description': 'Linen adem.',
        'is_repairable': false,
        'is_upcycled': false,
        'is_locally_available': true,
        'extends_clothing_life': true,
        'sold_at': null,
        'updated_at': '2026-11-20T10:00:00Z',
        'seller': {'id': 1, 'display_name': 'Nina Arum', 'active_listings': 4},
        'is_owner': false,
        'latitude': null,
        'longitude': null,
      });
    }
    return _json({'detail': 'Not found.'}, 404);
  }
}
