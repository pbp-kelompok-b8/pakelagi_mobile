import '../../core/api_session.dart';
import '../models/report.dart';

class ReportService {
  ReportService({ApiSession? session})
    : session = session ?? ApiSession.instance;

  final ApiSession session;

  /// Mengambil daftar laporan milik user yang sedang login (`GET /api/v1/reports/`).
  Future<List<Report>> fetchMyReports() async {
    final decoded = await session.getJson('reports/');
    final List<dynamic> list = decoded is List
        ? decoded
        : (decoded is Map ? (decoded['results'] ?? []) : []);
    return list
        .whereType()
        .map((item) => Report.fromJson(Map<String, dynamic>.from(item)))
        .toList();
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

  /// Menghapus laporan yang masih berstatus Open (`DELETE /api/v1/reports/<uuid>/`).
  Future<void> deleteReport(String reportId) async {
    await session.sendJson('DELETE', 'reports/$reportId/');
  }
}
