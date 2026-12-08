import 'package:flutter/foundation.dart';

import '../../core/api_session.dart';
import '../models/guide.dart';

// Klien REST API untuk modul Sustainable Guides (`/api/v1/guides/...`).
class GuideApi {
  final ApiSession _session;

  GuideApi({ApiSession? session}) : _session = session ?? ApiSession.instance;

  // GET '/api/v1/guides/'
  Future<List<Guide>> getPublishedGuides({String? category}) async {
    final query = (category != null && category.isNotEmpty)
        ? {'category': category}
        : null;
    final data = await _session.getJson('guides/', query: query);
    return _parseGuideList(data);
  }

  // GET `/api/v1/guides/<id>/`.
  Future<Guide> getGuideDetail(int id) async {
    final data = await _session.getJson('guides/$id/');
    if (data is! Map) {
      throw const ApiException(
        'Format detail panduan dari server tidak valid.',
      );
    }
    return Guide.fromJson(Map<String, dynamic>.from(data));
  }

  // GET `/api/v1/guides/my-submissions/`.
  Future<MySubmissionsResponse> getMySubmissions() async {
    final data = await _session.getJson('guides/my-submissions/');
    if (data is Map) {
      return MySubmissionsResponse.fromJson(Map<String, dynamic>.from(data));
    }
    if (data is List) {
      final list = _parseGuideList(data);
      return MySubmissionsResponse(
        count: list.length,
        pendingCount: list.where((g) => g.status == 'PENDING').length,
        results: list,
      );
    }
    throw const ApiException('Format daftar draf dari server tidak valid.');
  }

  // POST `/api/v1/guides/` untuk mengirim draf baru.
  Future<Guide> createDraft(Guide draft) async {
    final data = await _session.sendJson(
      'POST',
      'guides/',
      body: draft.toPayload(),
    );
    if (data is! Map) {
      throw const ApiException('Respons pembuatan draf tidak valid.');
    }
    return Guide.fromJson(Map<String, dynamic>.from(data));
  }
  
  // PATCH `/api/v1/guides/<id>/`
  Future<Guide> updateDraft(int id, Guide draft) async {
    final data = await _session.sendJson(
      'PATCH',
      'guides/$id/',
      body: draft.toPayload(),
    );
    if (data is! Map) {
      throw const ApiException('Respons pembaruan draf tidak valid.');
    }
    return Guide.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> deleteDraft(int id) async {
    await _session.sendJson('DELETE', 'guides/$id/');
  }

  /// GET `/api/v1/profiles/<userId>/` untuk mengambil `avatar_url` penulis.
  /// Mengembalikan string kosong jika penulis belum punya profil atau foto.
  Future<String> getAuthorAvatarUrl(int userId) async {
    final data = await _session.getJson('profiles/$userId/');
    if (data is! Map) return '';

    // Antisipasi dua bentuk respons JSON:
    // 1) Langsung: `{"avatar_url": "https://..."}`
    // 2) Terbungkus: `{"profile": {"avatar_url": "https://..."}}`
    final profileMap = data['profile'] is Map
        ? Map<String, dynamic>.from(data['profile'] as Map)
        : Map<String, dynamic>.from(data);

    // Operator `?.` mencegah error jika `avatar_url` null,
    // lalu `?? ''` memastikan hasil akhirnya selalu String (bukan null).
    return profileMap['avatar_url']?.toString().trim() ?? '';
  }
  
  List<Guide> _parseGuideList(dynamic data) {
    final List<dynamic> rawList;
    if (data is List) {
      rawList = data;
    } else if (data is Map && data['results'] is List) {
      rawList = data['results'] as List<dynamic>;
    } else if (data is Map && data['guides'] is List) {
      rawList = data['guides'] as List<dynamic>;
    } else {
      throw const ApiException(
        'Format daftar panduan dari server tidak valid.',
      );
    }
    return rawList
        .whereType()
        .map((item) => Guide.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}
