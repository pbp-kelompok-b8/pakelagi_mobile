import '../../core/api_session.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';
import '../models/listing_input.dart';
import '../models/listing_report.dart';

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
  /// Etalase publik penjual. [tab]: `dijual` atau `terjual`. Listing Hidden
  /// tidak pernah dikirim server, dan kontak penjual tidak ada di sini.
  Future<Storefront> fetchStorefront(
    int sellerId, {
    String tab = 'dijual',
    ListingSort sort = ListingSort.terbaru,
    int page = 1,
  }) async {
    final data = await session.getJson(
      'listings/sellers/$sellerId/',
      query: {
        'tab': tab,
        if (sort != ListingSort.terbaru) 'sort': sort.value,
        if (page > 1) 'page': '$page',
      },
    );
    return Storefront.fromJson(data);
  }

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

  /// Semua listing (termasuk Hidden) untuk moderator. Kosongkan [status]
  /// untuk semua status. `counts` berisi `all`, `Available`, `Sold`, `Hidden`.
  Future<ListingPage> fetchModeration({
    String status = '',
    String query = '',
    int page = 1,
  }) async {
    final data = await session.getJson(
      'listings/moderation/',
      query: {
        if (status.isNotEmpty) 'status': status,
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (page > 1) 'page': '$page',
      },
    );
    return ListingPage.fromJson(data);
  }

  /// `hide` atau `unhide` (khusus moderator).
  Future<ListingDetail> moderate(int id, String action) async => _detail(
    await session.sendJson(
      'POST',
      'listings/$id/moderate/',
      body: {'action': action},
    ),
  );

  /// Cek apakah akun yang login moderator: endpoint moderasi membalas 200
  /// hanya untuk moderator dan 403 untuk akun lain. Hasilnya disimpan di
  /// [ApiSession.isModerator]. Error jaringan tidak mengubah status.
  Future<bool> refreshModeratorStatus() async {
    if (!session.isLoggedIn) {
      session.setModerator(false);
      return false;
    }
    try {
      await session.getJson('listings/moderation/');
      session.setModerator(true);
    } on ApiException catch (e) {
      if (e.statusCode == 403 || e.statusCode == 404) {
        session.setModerator(false);
      }
    }
    return session.isModerator;
  }

  /// Laporan listing untuk moderator. API modul Reports mengembalikan semua
  /// laporan untuk superuser (tanpa paginasi); yang masih aktif didahulukan.
  Future<List<ListingReport>> fetchReports() async {
    final data = await session.getJson('reports/');
    final rows = data is List ? data : const [];
    final reports = [for (final row in rows) ListingReport.fromJson(row)];
    reports.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      final aTime = a.createdAt ?? DateTime(0);
      final bTime = b.createdAt ?? DateTime(0);
      return bTime.compareTo(aTime); // terbaru dulu
    });
    return reports;
  }

  /// Unggah foto (sudah dikompres di klien). Server memperkecil foto ke
  /// 1600 px dan membuang EXIF, lalu membalas URL untuk `image_url`.
  Future<UploadedPhoto> uploadPhoto(
    List<int> bytes, {
    String filename = 'foto.jpg',
    void Function(double progress)? onProgress,
  }) async {
    final data = await session.sendMultipart(
      'listings/photos/',
      field: 'image',
      bytes: bytes,
      filename: filename,
      onProgress: onProgress,
    );
    final photo = UploadedPhoto.fromJson(data);
    if (photo.url.isEmpty) {
      throw const ApiException('Respons upload foto dari server tidak valid.');
    }
    return photo;
  }

  ListingDetail _detail(Object? data) {
    if (data is! Map) {
      throw const ApiException('Respons listing dari server tidak valid.');
    }
    return ListingDetail.fromJson(Map<String, dynamic>.from(data));
  }
}
