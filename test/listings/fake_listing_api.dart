import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/listings/services/listing_service.dart';

/// Backend palsu untuk widget test: menyimpan semua request dan menjawab
/// seperti API listing Django, tanpa jaringan.
class FakeListingApi {
  FakeListingApi({this.total = 3, this.owner = false});

  /// Jumlah listing di katalog (12 per halaman seperti backend).
  int total;
  bool owner;
  bool failCatalog = false;
  bool expireMutation = false;
  bool loggedIn = false;
  bool profileComplete = true;
  String status = 'Available';
  final List<http.Request> requests = [];

  /// Akun login dianggap moderator (superuser) oleh endpoint moderasi.
  bool moderator = false;

  /// Status listing yang terlihat di halaman moderasi (id -> status).
  final Map<int, String> moderationStatuses = {
    31: 'Available',
    32: 'Sold',
    33: 'Hidden',
  };

  /// Upload foto berikutnya ditolak server (400).
  bool failUpload = false;

  /// Keranjang palsu: id item -> id listing.
  final Map<int, int> cart = {};
  int _nextCartId = 1;

  /// Pesanan palsu: id pesanan -> status.
  final Map<int, String> orders = {};
  final Map<int, List<int>> _orderListings = {};

  /// Pembayaran berikutnya kalah rebutan: barang sudah dibeli orang lain.
  bool loseNextPurchase = false;

  /// Percakapan palsu: id -> pesan (map seperti JSON backend).
  final Map<int, List<Map<String, dynamic>>> chats = {};
  int _nextMessageId = 1;

  /// Penjual (id 1) membalas di percakapan [chatId] tanpa lewat aplikasi.
  void sellerReplies(int chatId, String body) => chats[chatId]!.add({
    'id': _nextMessageId++,
    'sender_id': 1,
    'body': body,
    'created_at': '2026-12-07T10:00:00Z',
    'read_at': null,
  });

  late final ApiSession session = ApiSession(
    baseUrl: 'https://pakelagi.test',
    client: MockClient(_handle),
  );
  late final ListingService service = ListingService(session);

  Iterable<http.Request> requestsTo(String path, [String method = 'GET']) =>
      requests.where((r) => r.url.path == path && r.method == method);

  static Map<String, dynamic> card(
    int id, {
    String status = 'Available',
    String? category,
  }) => {
    'id': id,
    'title': category == null ? 'Kemeja flanel $id' : '$category pilihan $id',
    'brand': 'Uniqlo',
    'category': category ?? 'Top',
    'size': 'M',
    'condition': 'Good',
    'price': 85000 + id,
    'image_url': '',
    'city': 'Kota Bandung, Jawa Barat',
    'status': status,
    'sustainability_tags': ['Tersedia lokal'],
    'is_favorited': false,
    'created_at': '2026-11-20T10:00:00Z',
  };

  Map<String, dynamic> detail(int id) => {
    ...card(id, status: status),
    'description': 'Flanel tebal, kancing lengkap.',
    'is_repairable': false,
    'is_upcycled': false,
    'is_locally_available': true,
    'extends_clothing_life': true,
    'sold_at': null,
    'updated_at': '2026-11-20T10:00:00Z',
    'seller': {'id': 1, 'display_name': 'Nina Arum', 'active_listings': 4},
    'is_owner': owner,
    'latitude': null,
    'longitude': null,
    'cart_item_id': cart.entries
        .where((e) => e.value == id)
        .map((e) => e.key)
        .firstOrNull,
    'chat_id': null,
  };

  Map<String, dynamic> _order(int id) {
    final listings = _orderListings[id] ?? const [];
    return {
      'id': id,
      'status': orders[id],
      'payment_result': orders[id] == 'paid' ? 'success' : null,
      'payment_reference': orders[id] == 'paid' ? 'SIM-TEST01' : null,
      'total': listings.fold<int>(0, (sum, l) => sum + 85000 + l),
      'items': [
        for (final l in listings)
          {
            'listing_id': l,
            'title': 'Kemeja flanel $l',
            'price': 85000 + l,
            'image_url': '',
            'seller': {'id': 1, 'display_name': 'Nina Arum'},
          },
      ],
    };
  }

  http.Response _json(Object body, [int code = 200]) => http.Response(
    jsonEncode(body),
    code,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    final method = request.method;
    if (path == '/api/v1/auth/token/') {
      loggedIn = true;
      return _json({
        'token': 'test-token',
        'account': {'id': 9, 'username': 'nugraha', 'email': 'n@x.id'},
        'profile_complete': profileComplete,
      });
    }
    if (expireMutation && method != 'GET') {
      return _json({
        'error': {'code': 'not_authenticated'},
      }, 401);
    }
    if (path == '/api/v1/listings/mine/') {
      if (!loggedIn) {
        return _json({
          'detail': 'Authentication credentials were not provided.',
        }, 403);
      }
      if (!profileComplete) {
        return _json({
          'detail': 'Lengkapi profil untuk mengelola listing.',
        }, 403);
      }
      return _json({
        'count': 2,
        'next': null,
        'previous': null,
        'results': [card(21), card(22, status: 'Sold')],
        'status': request.url.queryParameters['status'] ?? '',
        'counts': {'all': 2, 'tersedia': 1, 'terjual': 1, 'disembunyikan': 0},
      });
    }
    if (path == '/api/v1/listings/' && method == 'GET') {
      if (failCatalog) return _json({'detail': 'boom'}, 500);
      final page = int.tryParse(request.url.queryParameters['page'] ?? '') ?? 1;
      final start = (page - 1) * 12;
      final end = (start + 12).clamp(0, total);
      return _json({
        'count': total,
        'next': end < total
            ? 'http://pakelagi.test/api/v1/listings/?page=${page + 1}'
            : null,
        'previous': null,
        'results': [
          for (var i = start; i < end; i++)
            card(i + 1, category: request.url.queryParameters['category']),
        ],
      });
    }
    if (path == '/api/v1/categories/') {
      return _json([
        for (final (value, count) in [
          ('Top', 10),
          ('Bottom', 10),
          ('Dress', 7),
          ('Outerwear', 12),
          ('Modest Wear', 0),
        ])
          {
            'value': value,
            'label': value,
            'slug': value.toLowerCase(),
            'count': count,
          },
      ]);
    }
    if (path == '/api/v1/listings/' && method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if ((body['title'] as String).contains('tolak')) {
        return _json({
          'image_url': ['URL gambar tidak bisa dipakai.'],
        }, 400);
      }
      owner = true;
      return _json({...detail(50), 'title': body['title']}, 201);
    }
    if (path == '/api/v1/cart/') {
      if (!loggedIn) return _json({'detail': 'Masuk dulu.'}, 403);
      if (method == 'POST') {
        final listingId =
            (jsonDecode(request.body) as Map)['listing_id'] as int;
        final existing = cart.entries.where((e) => e.value == listingId);
        final id = existing.isEmpty ? _nextCartId++ : existing.first.key;
        cart[id] = listingId;
        return _json({
          'id': id,
          'available': true,
          'unavailable_reason': null,
          'listing': card(listingId),
        }, existing.isEmpty ? 201 : 200);
      }
      return _json({
        'items': [
          for (final e in cart.entries)
            {
              'id': e.key,
              'available': true,
              'unavailable_reason': null,
              'listing': {
                ...card(e.value),
                'seller': {'id': 1, 'display_name': 'Nina Arum'},
              },
            },
        ],
        'count': cart.length,
        'total_available': cart.values.fold<int>(0, (s, l) => s + 85000 + l),
      });
    }
    final cartItem = RegExp(r'^/api/v1/cart/(\d+)/$').firstMatch(path);
    if (cartItem != null && method == 'DELETE') {
      cart.remove(int.parse(cartItem.group(1)!));
      return http.Response('', 204);
    }
    if (path == '/api/v1/orders/checkout/') {
      if (cart.isEmpty) {
        return _json({'detail': 'Tidak ada barang di keranjang.'}, 400);
      }
      final id = orders.length + 1;
      orders[id] = 'pending_payment';
      _orderListings[id] = cart.values.toList();
      cart.clear();
      return _json(_order(id), 201);
    }
    final orderAction = RegExp(r'^/api/v1/orders/(\d+)/(pay|cancel|complete)/$')
        .firstMatch(path);
    if (orderAction != null) {
      final id = int.parse(orderAction.group(1)!);
      switch (orderAction.group(2)) {
        case 'pay':
          if (loseNextPurchase) {
            orders[id] = 'cancelled';
            return _json({
              'detail': 'Barang sudah dibeli orang lain. Pesanan dibatalkan.',
              'unavailable': _orderListings[id],
            }, 409);
          }
          final failure =
              (jsonDecode(request.body) as Map)['simulate'] == 'failure';
          if (!failure) orders[id] = 'paid';
          return _json({
            ..._order(id),
            if (failure) 'payment_result': 'failed',
          });
        case 'cancel':
          orders[id] = 'cancelled';
        case 'complete':
          orders[id] = 'completed';
      }
      return _json(_order(id));
    }
    if (path == '/api/v1/orders/') {
      return _json({
        'count': orders.length,
        'next': null,
        'results': [for (final id in orders.keys.toList().reversed) _order(id)],
      });
    }
    if (path == '/api/v1/orders/sales/') {
      return _json({'count': 0, 'next': null, 'results': []});
    }
    if (path == '/api/v1/chats/' && method == 'POST') {
      if (!loggedIn) return _json({'detail': 'Masuk dulu.'}, 403);
      final listingId = (jsonDecode(request.body) as Map)['listing_id'] as int;
      final id = listingId; // satu percakapan per listing di backend palsu
      final created = !chats.containsKey(id);
      chats.putIfAbsent(id, () => []);
      return _json({
        'id': id,
        'role': 'buyer',
        'listing': card(listingId),
        'other': {'id': 1, 'display_name': 'Nina Arum'},
        'last_message': null,
        'unread_count': 0,
      }, created ? 201 : 200);
    }
    final chatMessages = RegExp(r'^/api/v1/chats/(\d+)/(messages|read)/$')
        .firstMatch(path);
    if (chatMessages != null) {
      final id = int.parse(chatMessages.group(1)!);
      final messages = chats[id];
      if (messages == null) return _json({'detail': 'Not found.'}, 404);
      if (chatMessages.group(2) == 'read') return _json({'unread_count': 0});
      if (method == 'POST') {
        final body = ((jsonDecode(request.body) as Map)['body'] as String)
            .trim();
        final message = {
          'id': _nextMessageId++,
          'sender_id': 9, // akun 'nugraha' di backend palsu
          'body': body,
          'created_at': '2026-12-07T10:00:00Z',
          'read_at': null,
        };
        messages.add(message);
        return _json(message, 201);
      }
      final after = int.tryParse(request.url.queryParameters['after'] ?? '');
      return _json({
        'results': [
          for (final m in messages)
            if (after == null || (m['id'] as int) > after) m,
        ],
        'has_more': false,
      });
    }
    if (path == '/api/v1/reports/') {
      // Seperti API modul Reports: superuser melihat semua laporan.
      return _json([
        {
          'id': 'rep-1',
          'reporter': 5,
          'listing': 31,
          'listing_title': 'Kemeja flanel 31',
          'reason': 'Counterfeit',
          'description': 'Foto diambil dari internet.',
          'status': 'open',
          'created_at': '2026-12-06T10:00:00Z',
        },
        {
          'id': 'rep-2',
          'reporter': 6,
          'listing': 32,
          'listing_title': 'Kemeja flanel 32',
          'reason': 'Misleading',
          'description': 'Ukuran tidak sesuai.',
          'status': 'resolved',
          'created_at': '2026-12-01T10:00:00Z',
        },
      ]);
    }
    if (path == '/api/v1/profiles/1/') {
      // Kontak hanya untuk akun yang login (aturan modul Profil).
      final loggedIn = request.headers['Authorization'] != null;
      return _json({
        'profile': {
          'user_id': 1,
          'display_name': 'Nina Arum',
          'bio': 'Lemari kecil berisi linen dan wol.',
          'city': 'Kota Bandung, Jawa Barat',
          'avatar_url': '',
          'cover_url': '',
        },
        'contact': loggedIn
            ? {
                'type': 'instagram',
                'value': '@nina.lemari',
                'url': 'https://instagram.com/nina.lemari',
                'phone_number': null,
              }
            : null,
      });
    }
    final storefront = RegExp(r'^/api/v1/listings/sellers/(\d+)/$')
        .firstMatch(path);
    if (storefront != null) {
      // Penjual 1 (Nina Arum) punya 2 listing dijual dan 1 terjual.
      if (storefront.group(1) != '1') {
        return _json({'detail': 'Not found.'}, 404);
      }
      final tab = request.url.queryParameters['tab'] ?? 'dijual';
      return _json({
        'count': tab == 'terjual' ? 1 : 2,
        'next': null,
        'previous': null,
        'results': tab == 'terjual'
            ? [card(61, status: 'Sold')]
            : [card(41), card(42)],
        'seller': {
          'id': 1,
          'display_name': 'Nina Arum',
          'city': 'Kota Bandung, Jawa Barat',
          'avatar_url': '',
        },
        'counts': {'available': 2, 'sold': 1},
        'tab': tab,
        'sort': request.url.queryParameters['sort'] ?? 'terbaru',
      });
    }
    if (path == '/api/v1/listings/moderation/') {
      if (!loggedIn || !moderator) {
        return _json({
          'detail': 'Hanya moderator yang bisa memoderasi listing.',
        }, 403);
      }
      final filter = request.url.queryParameters['status'] ?? '';
      final q = (request.url.queryParameters['q'] ?? '').toLowerCase();
      final rows = [
        for (final entry in moderationStatuses.entries)
          if ((filter.isEmpty || entry.value == filter) &&
              (q.isEmpty || 'kemeja flanel ${entry.key}'.contains(q)))
            {
              ...card(entry.key, status: entry.value),
              'seller': {'id': 1, 'display_name': 'Nina Arum'},
            },
      ];
      int count(String value) =>
          moderationStatuses.values.where((s) => s == value).length;
      return _json({
        'count': rows.length,
        'next': null,
        'previous': null,
        'results': rows,
        'status': filter,
        'counts': {
          'all': moderationStatuses.length,
          'Available': count('Available'),
          'Sold': count('Sold'),
          'Hidden': count('Hidden'),
        },
      });
    }
    final moderateMatch = RegExp(r'^/api/v1/listings/(\d+)/moderate/$')
        .firstMatch(path);
    if (moderateMatch != null) {
      if (!moderator) return _json({'detail': 'Hanya moderator.'}, 403);
      final id = int.parse(moderateMatch.group(1)!);
      final action = (jsonDecode(request.body) as Map)['action'];
      final current = moderationStatuses[id] ?? 'Available';
      if (action == 'unhide' && current != 'Hidden') {
        return _json({
          'detail':
              'Hanya listing yang disembunyikan yang bisa dimunculkan kembali.',
        }, 409);
      }
      moderationStatuses[id] = action == 'hide' ? 'Hidden' : 'Available';
      return _json({...detail(id), 'status': moderationStatuses[id]});
    }
    if (path == '/api/v1/listings/photos/' && method == 'POST') {
      if (!loggedIn) return _json({'detail': 'Masuk dulu.'}, 403);
      if (failUpload) {
        return _json({
          'image': ['File bukan gambar yang valid.'],
        }, 400);
      }
      return _json({
        'id': 'foto-1',
        'url': 'https://pakelagi.test/api/v1/listings/photos/foto-1/',
        'width': 800,
        'height': 600,
        'size': 1234,
      }, 201);
    }
    final statusMatch = RegExp(r'^/api/v1/listings/(\d+)/status/$')
        .firstMatch(path);
    if (statusMatch != null) {
      status = (jsonDecode(request.body) as Map)['status'] as String;
      return _json(detail(int.parse(statusMatch.group(1)!)));
    }
    final detailMatch = RegExp(r'^/api/v1/listings/(\d+)/$').firstMatch(path);
    if (detailMatch != null) {
      final id = int.parse(detailMatch.group(1)!);
      if (method == 'DELETE') return http.Response('', 204);
      if (method == 'PATCH') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({...detail(id), 'title': body['title']});
      }
      if (id == 404) {
        return _json({'detail': 'No Listing matches the given query.'}, 404);
      }
      return _json(detail(id));
    }
    if (path == '/api/v1/listings/locations/') {
      return _json({
        'query': request.url.queryParameters['city'],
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
      });
    }
    return _json({'detail': 'Not found.'}, 404);
  }
}
