/// Laporan listing dari API modul Reports (`GET /api/v1/reports/`).
/// Superuser (moderator) bisa membaca semua laporan; akun lain hanya
/// laporannya sendiri.
class ListingReport {
  const ListingReport({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.reason,
    required this.description,
    required this.status,
    this.createdAt,
  });

  factory ListingReport.fromJson(Object? raw) {
    final json = raw is Map ? raw : const {};
    final listing = json['listing'];
    return ListingReport(
      id: json['id']?.toString() ?? '',
      listingId: listing is num ? listing.toInt() : null,
      listingTitle: json['listing_title']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)?.toLocal()
          : null,
    );
  }

  /// UUID laporan.
  final String id;

  /// `null` bila listing sudah dihapus penjual.
  final int? listingId;
  final String listingTitle;
  final String reason;
  final String description;
  final String status;
  final DateTime? createdAt;

  /// `open` dan `reviewing` masih perlu ditindaklanjuti.
  bool get isActive => status == 'open' || status == 'reviewing';

  static const reasonLabels = {
    'Counterfeit': 'Barang palsu',
    'Misleading': 'Menyesatkan',
    'Offensive': 'Menyinggung',
    'Prohibited Item': 'Barang terlarang',
    'Other': 'Lainnya',
  };

  static const statusLabels = {
    'open': 'Baru',
    'reviewing': 'Sedang ditinjau',
    'resolved': 'Selesai',
    'rejected': 'Ditolak',
  };

  String get reasonLabel => reasonLabels[reason] ?? reason;
  String get statusLabel => statusLabels[status] ?? status;
}
