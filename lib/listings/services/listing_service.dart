import '../../core/api_session.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';
import '../models/listing_input.dart';

/// Tab "Listing saya", sama dengan `MINE_TABS` di backend. Nilai kosong = semua.
enum MineTab {
  semua('', 'all', 'Semua'),
  tersedia('tersedia', 'tersedia', 'Dijual'),
  terjual('terjual', 'terjual', 'Terjual'),
  disembunyikan('disembunyikan', 'disembunyikan', 'Disembunyikan');

  const MineTab(this.value, this.countKey, this.label);

  final String value;
  final String countKey;
  final String label;
}

/// Semua request modul listing ke `/api/v1/listings/`.
class ListingService {
  ListingService([ApiSession? session])
    : session = session ?? ApiSession.instance;

  final ApiSession session;

  /// Katalog publik (hanya listing `Available`), 12 item per halaman.
  ///
  /// Halaman berikutnya diminta dengan nomor halaman, bukan URL `next`, karena
  /// `next` dari server bisa berskema `http` di belakang proxy PWS.
  Future<ListingPage> fetchCatalog(ListingFilter filter, {int page = 1}) async {
    final data = await session.getJson(
      'listings/',
      query: filter.toQuery(page: page),
    );
    return ListingPage.fromJson(data);
  }

  Future<ListingDetail> fetchDetail(int id) async =>
      _detail(await session.getJson('listings/$id/'));

  /// Listing milik akun yang login, beserta jumlah per tab.
  Future<ListingPage> fetchMine({
    MineTab tab = MineTab.semua,
    int page = 1,
  }) async {
    final data = await session.getJson(
      'listings/mine/',
      query: {
        if (tab.value.isNotEmpty) 'status': tab.value,
        if (page > 1) 'page': '$page',
      },
    );
    return ListingPage.fromJson(data);
  }

  Future<ListingDetail> create(ListingInput input) async => _detail(
    await session.sendJson('POST', 'listings/', body: input.toJson()),
  );

  Future<ListingDetail> update(int id, ListingInput input) async => _detail(
    await session.sendJson('PATCH', 'listings/$id/', body: input.toJson()),
  );

  Future<void> delete(int id) async {
    await session.sendJson('DELETE', 'listings/$id/');
  }

  /// Hanya `Available` atau `Sold`. Listing `Hidden` ditolak backend (409).
  Future<ListingDetail> setStatus(int id, String status) async => _detail(
    await session.sendJson(
      'POST',
      'listings/$id/status/',
      body: {'status': status},
    ),
  );

  /// Jumlah listing tersedia per kategori. Endpoint publik, tanpa paginasi.
  Future<List<CategoryCount>> fetchCategories() async {
    final data = await session.getJson('categories/');
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map)
          CategoryCount.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<LocationSearchResult> searchLocations(String city) async {
    final data = await session.getJson(
      'listings/locations/',
      query: {'city': city},
    );
    return LocationSearchResult.fromJson(data);
  }

  ListingDetail _detail(Object? data) {
    if (data is! Map) {
      throw const ApiException('Respons listing dari server tidak valid.');
    }
    return ListingDetail.fromJson(Map<String, dynamic>.from(data));
  }
}
