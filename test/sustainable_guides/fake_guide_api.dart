import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pakelagi_mobile/core/api_session.dart';
import 'package:pakelagi_mobile/sustainable_guides/services/guide_api.dart';

/// Alias untuk objek JSON agar deklarasi list dan map tidak memakai generik bersarang.
typedef JsonMap = Map<String, dynamic>;

/// Builder fixture JSON untuk satu objek `Guide` sesuai format DRF `GuideSerializer`.
JsonMap guideJson({
  int id = 1,
  int author = 7,
  String authorName = 'Rafif A.',
  int? approvedBy = 1,
  String moderatorName = 'Admin',
  String category = 'PERAWATAN',
  String? categoryDisplay,
  String title = 'Cara Merawat Sepatu Kanvas',
  String ringkasan = 'Langkah sederhana menjaga sepatu kanvas tetap awet.',
  String konten = '## Langkah 1\nCuci lembut dengan air dingin.',
  String imageUrl = '',
  int readingTime = 3,
  String status = 'DISETUJUI',
  String? statusDisplay,
  bool isPublished = true,
  bool isScheduled = false,
  String? rejectedNotes,
  String dateSubmitted = '2026-09-01T10:00:00Z',
  String? datePublished = '2026-09-03T10:00:00Z',
}) => {
  'id': id,
  'author': author,
  'author_name': authorName,
  'approved_by': approvedBy,
  'moderator_name': moderatorName,
  'category': category,
  if (categoryDisplay != null) 'category_display': categoryDisplay,
  'title': title,
  'ringkasan': ringkasan,
  'konten': konten,
  'content_html': '',
  'table_of_contents': '',
  'image_url': imageUrl,
  'reading_time': readingTime,
  'status': status,
  'status_display': statusDisplay ?? status,
  'is_published': isPublished,
  'is_scheduled': isScheduled,
  'rejected_notes': rejectedNotes,
  'date_submitted': dateSubmitted,
  'date_published': datePublished,
};

/// Mock klien HTTP untuk modul `sustainable_guides`, `account` (login),
/// dan `profiles` (avatar & profil publik penulis) melalui `ApiSession` asli.
class FakeGuideApi {
  FakeGuideApi({
    List<JsonMap>? publishedGuides,
    List<JsonMap>? drafts,
    Map<int, JsonMap>? profiles,
    this.loginProfileComplete = true,
    this.publishedError,
    this.submissionsError,
    this.createError,
    this.updateError,
    this.deleteError,
    this.customHandler,
  }) : publishedGuides = publishedGuides ?? _defaultPublished(),
       drafts = drafts ?? _defaultDrafts(),
       profiles = profiles ?? _defaultProfiles() {
    session = ApiSession(
      client: MockClient(_handle),
      baseUrl: 'https://test.pakelagi.local',
    );
    api = GuideApi(session: session);
  }

  late final ApiSession session;
  late final GuideApi api;

  final List<http.Request> requests = [];
  final List<JsonMap> publishedGuides;
  final List<JsonMap> drafts;
  final Map<int, JsonMap> profiles;

  bool loginProfileComplete;
  http.Response? publishedError;
  http.Response? submissionsError;
  http.Response? createError;
  http.Response? updateError;
  http.Response? deleteError;
  Future<http.Response?> Function(http.Request request)? customHandler;

  int _nextId = 100;

  /// Membantu login langsung ke `session` melalui endpoint mock `auth/token/`.
  Future<void> loginAsMember({bool profileComplete = true}) async {
    loginProfileComplete = profileComplete;
    await session.login('erza', 'rahasia123');
  }

  /// Membuat respons JSON UTF-8 agar karakter non-ASCII selalu terbaca benar.
  static http.Response jsonResponse(Object? body, {int statusCode = 200}) {
    if (body == null) {
      return http.Response('', statusCode);
    }
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);

    if (customHandler != null) {
      final override = await customHandler!(request);
      if (override != null) return override;
    }

    final path = request.url.path;
    final method = request.method.toUpperCase();

    // POST /api/v1/auth/token/
    if (method == 'POST' && path == '/api/v1/auth/token/') {
      final body = jsonDecode(request.body) as JsonMap;
      if (body['password'] == 'salah') {
        return jsonResponse({
          'error': {
            'code': 'invalid_credentials',
            'message': 'Username atau kata sandi belum cocok. Coba lagi.',
          },
        }, statusCode: 401);
      }
      return jsonResponse({
        'token': 'test-token-123',
        'account': {
          'id': 7,
          'username': body['username'] ?? 'erza',
          'email': 'erza@example.com',
        },
        'profile_complete': loginProfileComplete,
        'is_moderator': false,
        'next': loginProfileComplete
            ? '/api/v1/profiles/me/'
            : '/api/v1/profiles/',
      });
    }

    // GET /api/v1/guides/my-submissions/
    if (method == 'GET' && path == '/api/v1/guides/my-submissions/') {
      if (submissionsError != null) return submissionsError!;
      final pendingCount = drafts.where((d) => d['status'] == 'PENDING').length;
      return jsonResponse({
        'count': drafts.length,
        'pending_count': pendingCount,
        'results': drafts,
      });
    }

    // GET /api/v1/guides/
    if (method == 'GET' && path == '/api/v1/guides/') {
      if (publishedError != null) return publishedError!;
      final category = request.url.queryParameters['category'];
      final items = (category == null || category.isEmpty)
          ? publishedGuides
          : publishedGuides.where((g) => g['category'] == category).toList();
      return jsonResponse(items);
    }

    // POST /api/v1/guides/
    if (method == 'POST' && path == '/api/v1/guides/') {
      if (createError != null) return createError!;
      final payload = jsonDecode(request.body) as JsonMap;
      final created = guideJson(
        id: _nextId++,
        category: payload['category']?.toString() ?? 'PERAWATAN',
        title: payload['title']?.toString() ?? '',
        ringkasan: payload['ringkasan']?.toString() ?? '',
        konten: payload['konten']?.toString() ?? '',
        imageUrl: payload['image_url']?.toString() ?? '',
        status: 'PENDING',
        isPublished: false,
        datePublished: null,
      );
      drafts.insert(0, created);
      return jsonResponse(created, statusCode: 201);
    }

    // GET / PATCH / DELETE /api/v1/guides/<id>/
    final detailMatch = RegExp(r'^/api/v1/guides/(\d+)/$').firstMatch(path);
    if (detailMatch != null) {
      final id = int.parse(detailMatch.group(1)!);

      if (method == 'GET') {
        JsonMap? found;
        for (final item in [...publishedGuides, ...drafts]) {
          if (item['id'] == id) {
            found = item;
            break;
          }
        }
        if (found == null) {
          return jsonResponse({'detail': 'Not found.'}, statusCode: 404);
        }
        return jsonResponse(found);
      }

      if (method == 'PATCH' || method == 'PUT') {
        if (updateError != null) return updateError!;
        final index = drafts.indexWhere((g) => g['id'] == id);
        if (index == -1) {
          return jsonResponse({'detail': 'Not found.'}, statusCode: 404);
        }
        final payload = jsonDecode(request.body) as JsonMap;
        final updated = {...drafts[index], ...payload};
        drafts[index] = updated;
        return jsonResponse(updated);
      }

      if (method == 'DELETE') {
        if (deleteError != null) return deleteError!;
        final index = drafts.indexWhere((g) => g['id'] == id);
        if (index == -1) {
          return jsonResponse({'detail': 'Not found.'}, statusCode: 404);
        }
        drafts.removeAt(index);
        return jsonResponse(null, statusCode: 204);
      }
    }

    // GET /api/v1/profiles/<userId>/
    final profileMatch = RegExp(r'^/api/v1/profiles/(\d+)/$').firstMatch(path);
    if (method == 'GET' && profileMatch != null) {
      final userId = int.parse(profileMatch.group(1)!);
      final data = profiles[userId];
      if (data == null) {
        return jsonResponse({'detail': 'Not found.'}, statusCode: 404);
      }
      return jsonResponse(data);
    }

    return jsonResponse({'detail': 'Not found.'}, statusCode: 404);
  }

  static List<JsonMap> _defaultPublished() => [
    guideJson(
      id: 1,
      category: 'PERAWATAN',
      title: 'Cara Merawat Sepatu Kanvas',
      ringkasan: 'Menjaga kanvas tetap bersih tanpa merusak lem.',
      readingTime: 4,
    ),
    guideJson(
      id: 2,
      category: 'PERBAIKAN',
      title: 'Menjahit Kancing Lepas Sendiri',
      ringkasan: 'Perbaikan kancing cepat dalam sepuluh menit.',
      readingTime: 3,
    ),
    guideJson(
      id: 3,
      category: 'REUSE',
      title: 'Mengubah Kaos Lama Jadi Tote Bag',
      ringkasan: 'Manfaatkan kaos bekas tanpa perlu mesin jahit.',
      readingTime: 5,
    ),
    guideJson(
      id: 4,
      category: 'SLOW_FASHION',
      title: 'Mengenal Capsule Wardrobe Harian',
      ringkasan: 'Memilih sedikit pakaian berkualitas yang mudah dipadukan.',
      readingTime: 6,
    ),
  ];

  static List<JsonMap> _defaultDrafts() => [
    guideJson(
      id: 10,
      category: 'PERAWATAN',
      title: 'Draf Menunggu Review',
      status: 'PENDING',
      isPublished: false,
      isScheduled: false,
      datePublished: null,
    ),
    guideJson(
      id: 11,
      category: 'PERBAIKAN',
      title: 'Draf Sudah Terbit',
      status: 'DISETUJUI',
      isPublished: true,
      isScheduled: false,
      datePublished: '2026-09-03T10:00:00Z',
    ),
    guideJson(
      id: 12,
      category: 'REUSE',
      title: 'Draf Terjadwal Terbit',
      status: 'DISETUJUI',
      isPublished: false,
      isScheduled: true,
      datePublished: '2026-12-25T10:00:00Z',
    ),
    guideJson(
      id: 13,
      category: 'SLOW_FASHION',
      title: 'Draf Ditolak Moderator',
      status: 'DITOLAK',
      isPublished: false,
      isScheduled: false,
      datePublished: null,
      rejectedNotes: 'Mohon lengkapi langkah perawatan dengan lebih rinci.',
    ),
  ];

  static Map<int, JsonMap> _defaultProfiles() => {
    7: {
      'profile': {
        'user_id': 7,
        'display_name': 'Rafif A.',
        'bio': 'Suka merawat pakaian berbahan denim dan kanvas.',
        'city': 'Depok',
        'avatar_url': '',
        'cover_url': '',
      },
      'contact': {
        'type': 'instagram',
        'value': '@rafif.pakelagi',
        'url': 'https://instagram.com/rafif.pakelagi',
        'phone_number': '08123456789',
      },
    },
  };
}