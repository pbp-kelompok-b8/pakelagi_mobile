import '../../core/api_session.dart';
import '../models/report.dart';

class ReportService {
  ReportService({ApiSession? session})
    : session = session ?? ApiSession.instance;

  final ApiSession session;

  List<Report> _parseReportList(dynamic decoded) {
    final List<dynamic> list = decoded is List
        ? decoded
        : (decoded is Map ? (decoded['results'] ?? []) : []);
    return list
        .whereType()
        .map((item) => Report.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Mengambil daftar laporan milik user yang sedang login (`GET /api/v1/reports/?reporter=<id>`).
  Future<List<Report>> fetchMyReports() async {
    final userId = session.account?.id;
    final decoded = await session.getJson(
      'reports/',
      query: userId != null ? {'reporter': userId.toString()} : null,
    );
    return _parseReportList(decoded);
  }

  /// Mengambil seluruh laporan masuk untuk moderator (`GET /api/v1/reports/`).
  Future<List<Report>> fetchAllReports() async {
    final decoded = await session.getJson('reports/');
    return _parseReportList(decoded);
  }

  /// Mengecek apakah user sudah pernah melaporkan listing ini sebelum POST.
  Future<Report?> findReportForListing(int listingId) async {
    final targetId = listingId.toString();
    final reports = await fetchMyReports();
    for (final report in reports) {
      if (report.listingId.trim() == targetId) {
        return report;
      }
    }
    return null;
  }

  /// Membuat laporan baru untuk sebuah listing (`POST /api/v1/reports/`).
  Future<Report> createReport({
    required int listingId,
    required String reason,
    required String description,
  }) async {
    final decoded = await session.sendJson(
      'POST',
      'reports/',
      body: {
        'listing': listingId,
        'reason': reason,
        'description': description,
      },
    );
    return Report.fromJson(Map<String, dynamic>.from(decoded as Map));
  }

  /// Memperbarui laporan yang masih berstatus Open (`PATCH /api/v1/reports/<uuid>/`).
  Future<Report> updateReport({
    required String reportId,
    required String reason,
    required String description,
  }) async {
    final decoded = await session.sendJson(
      'PATCH',
      'reports/$reportId/',
      body: {'reason': reason, 'description': description},
    );
    return Report.fromJson(Map<String, dynamic>.from(decoded as Map));
  }

  /// Aksi moderator: ubah status (`Open`/`Reviewing`/`Resolved`/`Rejected`)
  /// dan/atau catatan moderasi privat (`PATCH /api/v1/moderation/reports/<uuid>/`).
  Future<Report> moderateReport({
    required String reportId,
    required String status,
    String? moderationNote,
  }) async {
    final body = <String, dynamic>{'status': status};
    if (moderationNote != null) {
      body['moderation_note'] = moderationNote.trim();
    }
    final decoded = await session.sendJson(
      'PATCH',
      'moderation/reports/$reportId/',
      body: body,
    );
    return Report.fromJson(Map<String, dynamic>.from(decoded as Map));
  }

  /// Menyembunyikan listing yang melanggar aturan (`PATCH /api/v1/listings/<id>/`).
  Future<void> hideListing(int listingId) async {
    await session.sendJson(
      'PATCH',
      'listings/$listingId/',
      body: {'status': 'Hidden'},
    );
  }

  /// Menghapus laporan yang masih berstatus Open (`DELETE /api/v1/reports/<uuid>/`).
  Future<void> deleteReport(String reportId) async {
    await session.sendJson('DELETE', 'reports/$reportId/');
  }
}
