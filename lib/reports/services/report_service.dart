import '../../core/api_session.dart';
import '../models/report.dart';

class ReportService {
  ReportService({ApiSession? session})
    : _session = session ?? ApiSession.instance;

  final ApiSession _session;

  /// Mengambil daftar laporan milik user yang sedang login (`GET /api/v1/reports/`).
  Future<List<Report>> fetchMyReports() async {
    final decoded = await _session.getJson('reports/');
    final List<dynamic> list = decoded is List
        ? decoded
        : (decoded is Map ? (decoded['results'] ?? []) : []);
    return list
        .whereType()
        .map((item) => Report.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Memperbarui laporan yang masih berstatus Open (`PATCH /api/v1/reports/<uuid>/`).
  Future<Report> updateReport({
    required String reportId,
    required String reason,
    required String description,
  }) async {
    final decoded = await _session.sendJson(
      'PATCH',
      'reports/$reportId/',
      body: {'reason': reason, 'description': description},
    );
    return Report.fromJson(Map<String, dynamic>.from(decoded as Map));
  }

  /// Menghapus laporan yang masih berstatus Open (`DELETE /api/v1/reports/<uuid>/`).
  Future<void> deleteReport(String reportId) async {
    await _session.sendJson('DELETE', 'reports/$reportId/');
  }
}
