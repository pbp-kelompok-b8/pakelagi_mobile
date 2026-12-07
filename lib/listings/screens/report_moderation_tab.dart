import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../models/listing.dart';
import '../models/listing_report.dart';
import '../services/listing_service.dart';
import '../utils/format.dart';
import '../widgets/listing_image.dart';
import '../widgets/listing_style.dart';
import 'listing_detail_page.dart';

/// Tab "Laporan" di halaman moderasi: moderator melihat laporan dari
/// pengguna, lalu bisa langsung menyembunyikan listing yang dilaporkan.
/// Status laporan (selesai/ditolak) tetap diubah di web `/moderation/reports/`.
class ReportModerationTab extends StatefulWidget {
  const ReportModerationTab({super.key, required this.service});

  final ListingService service;

  @override
  State<ReportModerationTab> createState() => _ReportModerationTabState();
}

class _ReportModerationTabState extends State<ReportModerationTab> {
  late Future<List<ListingReport>> _future = widget.service.fetchReports();
  bool _activeOnly = true;

  Future<void> _reload() async {
    setState(() => _future = widget.service.fetchReports());
    await _future.then((_) {}, onError: (_) {});
  }

  Future<void> _open(ListingReport report) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReportDetailPage(service: widget.service, report: report),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Untuk akun biasa API ini hanya berisi laporan miliknya sendiri, jadi
    // tab ini hanya bermakna untuk moderator.
    if (!widget.service.session.isModerator) {
      return const ListingMessage(
        icon: Icons.lock_outline_rounded,
        title: 'Khusus moderator',
        message: 'Akunmu tidak punya akses moderasi laporan.',
      );
    }
    return _reports();
  }

  Widget _reports() => FutureBuilder<List<ListingReport>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            children: [
              ListingMessage(
                icon: Icons.wifi_off_rounded,
                title: 'Laporan gagal dimuat',
                message: error is ApiException
                    ? error.message
                    : 'Terjadi kesalahan.',
                actionLabel: 'Coba lagi',
                onAction: _reload,
              ),
            ],
          ),
        );
      }
      final all = snapshot.data!;
      final reports = _activeOnly ? all.where((r) => r.isActive).toList() : all;
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Wrap(
              spacing: 8,
              children: [
                _chip(
                  'Perlu ditindak (${all.where((r) => r.isActive).length})',
                  _activeOnly,
                  () => setState(() => _activeOnly = true),
                ),
                _chip(
                  'Semua (${all.length})',
                  !_activeOnly,
                  () => setState(() => _activeOnly = false),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (reports.isEmpty)
              const ListingMessage(
                icon: Icons.verified_outlined,
                title: 'Tidak ada laporan',
                message: 'Belum ada laporan yang perlu ditindaklanjuti.',
              )
            else
              for (final report in reports) _row(report),
          ],
        ),
      );
    },
  );

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    selectedColor: ListingColors.ink,
    backgroundColor: Colors.white,
    labelStyle: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: selected ? Colors.white : ListingColors.ink,
    ),
    side: BorderSide(
      color: selected ? ListingColors.ink : ListingColors.border,
    ),
    shape: const StadiumBorder(),
    onSelected: (_) => onTap(),
  );

  Widget _row(ListingReport report) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: ListingColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () => _open(report),
        leading: Icon(
          Icons.flag_outlined,
          color: report.isActive
              ? const Color(0xFF9A2E22)
              : ListingColors.subtle,
        ),
        title: Text(
          report.listingTitle.isEmpty ? 'Listing' : report.listingTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${report.reasonLabel} · ${report.statusLabel}'
          '${report.createdAt == null ? '' : ' · ${formatRelativeTime(report.createdAt)}'}',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    ),
  );
}

/// Detail satu laporan beserta listing yang dilaporkan dan aksi moderasi.
class ReportDetailPage extends StatefulWidget {
  const ReportDetailPage({
    super.key,
    required this.service,
    required this.report,
  });

  final ListingService service;
  final ListingReport report;

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  ListingDetail? _listing;
  ApiException? _listingError;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadListing();
  }

  Future<void> _loadListing() async {
    final id = widget.report.listingId;
    if (id == null) {
      setState(() => _loading = false); // listing sudah dihapus penjual
      return;
    }
    try {
      final listing = await widget.service.fetchDetail(id);
      if (!mounted) return;
      setState(() {
        _listing = listing;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _listingError = e;
        _loading = false;
      });
    }
  }

  Future<void> _moderate(ListingDetail listing) async {
    final hide = !listing.isHidden;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(hide ? 'Sembunyikan listing?' : 'Munculkan listing?'),
        content: Text(
          hide
              ? '"${listing.title}" akan hilang dari katalog karena laporan ini.'
              : '"${listing.title}" akan kembali berstatus Dijual.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(hide ? 'Sembunyikan' : 'Munculkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.service.moderate(
        listing.id,
        hide ? 'hide' : 'unhide',
      );
      if (!mounted) return;
      setState(() => _listing = updated);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              hide ? 'Listing disembunyikan.' : 'Listing dimunculkan kembali.',
            ),
          ),
        );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail laporan'),
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            report.reasonLabel,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Status: ${report.statusLabel}',
            style: const TextStyle(color: ListingColors.muted),
          ),
          const SizedBox(height: 12),
          // Teks laporan dari pengguna ditampilkan sebagai teks biasa.
          Text(
            report.description.isEmpty ? '-' : report.description,
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 20),
          const Text(
            'Listing yang dilaporkan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _listingSection(),
          const SizedBox(height: 20),
          const Text(
            'Status laporan (selesai/ditolak) dan catatan moderator diubah '
            'di halaman web /moderation/reports/.',
            style: TextStyle(fontSize: 12, color: ListingColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _listingSection() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final listing = _listing;
    if (listing == null) {
      return Text(
        widget.report.listingId == null || _listingError?.statusCode == 404
            ? 'Listing "${widget.report.listingTitle}" sudah dihapus.'
            : (_listingError?.message ?? 'Listing gagal dimuat.'),
        style: const TextStyle(color: ListingColors.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 72,
              child: ListingImage(url: listing.imageUrl, radius: 12),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListingStatusBadge(
                    status: listing.status,
                    label: ListingChoices.statusLabel(listing.status),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    listing.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${formatRupiah(listing.price)} · '
                    '${listing.seller.displayName}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: ListingColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: listing.isHidden
                ? ListingColors.green
                : const Color(0xFF9A2E22),
          ),
          onPressed: _busy ? null : () => _moderate(listing),
          icon: Icon(
            listing.isHidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          label: Text(
            listing.isHidden ? 'Munculkan listing' : 'Sembunyikan listing',
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ListingDetailPage(
                listingId: listing.id,
                service: widget.service,
              ),
            ),
          ),
          child: const Text('Buka detail listing'),
        ),
      ],
    );
  }
}
