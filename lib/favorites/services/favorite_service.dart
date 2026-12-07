import '../../core/api_session.dart';
import '../models/favorite.dart';

/// Semua request modul favorit ke `/api/v1/favorites/`.
///
/// Endpoint ini privat: butuh sesi login dan profil lengkap (403 kalau tidak).
class FavoriteService {
  FavoriteService([ApiSession? session])
    : session = session ?? ApiSession.instance;

  final ApiSession session;

  /// Batas aman supaya respons aneh dari server tidak membuat loop tanpa akhir.
  static const maxPages = 50;

  /// Ambil semua favorit (backend memberi 20 per halaman). Halaman berikutnya
  /// diminta dengan `?page=`, bukan URL `next`, karena `next` dari server bisa
  /// berskema `http` di belakang proxy PWS.
  Future<List<Favorite>> fetchAll() async {
    final favorites = <Favorite>[];
    for (var page = 1; page <= maxPages; page++) {
      final data = await session.getJson(
        'favorites/',
        query: {if (page > 1) 'page': '$page'},
      );
      if (data is! Map) {
        throw const ApiException('Respons favorit dari server tidak valid.');
      }
      final results = data['results'];
      if (results is List) {
        for (final item in results) {
          if (item is Map) {
            favorites.add(Favorite.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
      if (data['next'] == null) break;
    }
    return favorites;
  }

  /// `201` untuk favorit baru, `200` kalau sudah ada (catatan lama tidak
  /// ditimpa). Keduanya mengembalikan favorit yang sama bentuknya.
  Future<Favorite> add(int listingId) async => _favorite(
    await session.sendJson(
      'POST',
      'favorites/',
      body: {'listing_id': listingId},
    ),
  );

  /// Kirim `""` untuk mengosongkan catatan. Maksimal 1.000 karakter.
  Future<Favorite> updateNote(int favoriteId, String note) async => _favorite(
    await session.sendJson(
      'PATCH',
      'favorites/$favoriteId/',
      body: {'note': note},
    ),
  );

  Future<void> remove(int favoriteId) async {
    await session.sendJson('DELETE', 'favorites/$favoriteId/');
  }

  Favorite _favorite(Object? data) {
    if (data is! Map) {
      throw const ApiException('Respons favorit dari server tidak valid.');
    }
    return Favorite.fromJson(Map<String, dynamic>.from(data));
  }
}
