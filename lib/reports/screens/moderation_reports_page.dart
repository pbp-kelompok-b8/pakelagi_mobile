import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/screens/listing_detail_page.dart';
import '../../listings/services/listing_service.dart';
import '../../listings/widgets/listing_login_sheet.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/report.dart';
import '../services/report_service.dart';

class ModerationReportsPage extends StatefulWidget {
  const ModerationReportsPage({super.key, this.session, this.listingService});

  final ApiSession? session;
  final ListingService? listingService;

  @override
  State<ModerationReportsPage> createState() => _ModerationReportsPageState();
}

class _ModerationReportsPageState extends State<ModerationReportsPage> {
  late final ApiSession _session = widget.session ?? ApiSession.instance;
  late final ReportService _reportService = ReportService(session: _session);
  late final ListingService _listingService =
      widget.listingService ?? ListingService(_session);

  List<Report> _allReports = [];
  String _selectedStatus = 'Semua';
  bool _isLoading = true;
  bool _isForbidden = false;
  String? _errorMessage;
  bool _wasLoggedIn = false;

  static const List<String> _statusFilters = [
    'Semua',
    'Open',
    'Reviewing',
    'Resolved',
    'Rejected',
  ];

  static const List<String> _moderationStatuses = [
    'Open',
    'Reviewing',
    'Resolved',
    'Rejected',
  ];

  @override
  void initState() {
    super.initState();
    _wasLoggedIn = _session.isLoggedIn;
    _session.addListener(_onSessionChanged);
    if (_wasLoggedIn) {
      _loadReports();
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    final loggedIn = _session.isLoggedIn;
    if (loggedIn == _wasLoggedIn) return;
    _wasLoggedIn = loggedIn;

    if (loggedIn) {
      _loadReports();
    } else if (mounted) {
      setState(() {
        _allReports = [];
        _errorMessage = null;
        _isForbidden = false;
        _isLoading = false;
      });
    }
  }

  String _extractErrorMessage(Object e) {
    if (e is ApiException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _loadReports() async {
    if (!_session.isLoggedIn) {
      if (!mounted) return;
      setState(() {
        _allReports = [];
        _errorMessage = null;
        _isForbidden = false;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _isForbidden = false;
    });

    try {
      final reports = await _reportService.fetchAllReports();
      if (!mounted) return;
      setState(() {
        _allReports = reports;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 403) {
        setState(() {
          _isForbidden = true;
          _isLoading = false;
        });
        return;
      }
      setState(() {
        _errorMessage = _extractErrorMessage(e);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _extractErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  List<Report> get _filteredReports {
    if (_selectedStatus == 'Semua') return _allReports;
    return _allReports
        .where((r) => r.status.toLowerCase() == _selectedStatus.toLowerCase())
        .toList();
  }

  int _countForStatus(String status) {
    if (status == 'Semua') return _allReports.length;
    return _allReports
        .where((r) => r.status.toLowerCase() == status.toLowerCase())
        .length;
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return const Color(0xFFB45309);
      case 'reviewing':
        return const Color(0xFF1D4ED8);
      case 'resolved':
        return ListingColors.green;
      case 'rejected':
        return const Color(0xFF9A2E22);
      default:
        return ListingColors.muted;
    }
  }

  Color _statusBgColor(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return const Color(0xFFFEF3C7);
      case 'reviewing':
        return const Color(0xFFDBEAFE);
      case 'resolved':
        return ListingColors.greenSoft;
      case 'rejected':
        return const Color(0xFFFEE2E2);
      default:
        return ListingColors.surface;
    }
  }

  void _openListing(Report report) {
    final listingId = int.tryParse(report.listingId.trim());
    if (listingId == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('ID listing tidak valid.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailPage(listingId: listingId, service: _listingService),
      ),
    );
  }

  void _showReviewSheet(Report report) {
    String selectedStatus = _moderationStatuses.firstWhere(
      (s) => s.toLowerCase() == report.status.toLowerCase(),
      orElse: () => _moderationStatuses.first,
    );
    final noteController = TextEditingController(
      text: report.moderationNote ?? '',
    );
    bool hideListing = false;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tinjau Laporan',
                    style: listingTitleStyle.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${report.listingTitle} • ${report.reason}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: ListingColors.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    decoration: const InputDecoration(
                      labelText: 'Status Peninjauan',
                      border: OutlineInputBorder(),
                    ),
                    items: _moderationStatuses
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: isSubmitting
                        ? null
                        : (val) {
                            if (val != null) {
                              setModalState(() => selectedStatus = val);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    enabled: !isSubmitting,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Moderasi (Privat)',
                      hintText: 'Tambahkan hasil pemeriksaan atau alasan keputusan...',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (int.tryParse(report.listingId.trim()) != null) ...[
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      value: hideListing,
                      onChanged: isSubmitting
                          ? null
                          : (val) =>
                                setModalState(() => hideListing = val == true),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'Sembunyikan listing terkait (Hidden)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Listing tidak akan tampil di katalog publik.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ListingColors.ink,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              setModalState(() => isSubmitting = true);
                              try {
                                await _reportService.moderateReport(
                                  reportId: report.id,
                                  status: selectedStatus,
                                  moderationNote: noteController.text,
                                );
                                if (hideListing) {
                                  final id = int.tryParse(
                                    report.listingId.trim(),
                                  );
                                  if (id != null) {
                                    await _reportService.hideListing(id);
                                  }
                                }
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        hideListing
                                            ? 'Status laporan diperbarui & listing disembunyikan.'
                                            : 'Status laporan diperbarui.',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                _loadReports();
                              } catch (e) {
                                if (ctx.mounted) {
                                  setModalState(() => isSubmitting = false);
                                }
                                if (!mounted) return;
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(_extractErrorMessage(e)),
                                      backgroundColor: const Color(0xFF9A2E22),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Simpan Keputusan'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _statusBgColor(status),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _statusColor(status).withValues(alpha: 0.25)),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: _statusColor(status),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        scrollDirection: Axis.horizontal,
        itemCount: _statusFilters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final status = _statusFilters[index];
          final isSelected = _selectedStatus == status;
          final count = _countForStatus(status);
          return ChoiceChip(
            label: Text('$status ($count)'),
            selected: isSelected,
            showCheckmark: false,
            selectedColor: ListingColors.ink,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : ListingColors.ink,
            ),
            side: BorderSide(
              color: isSelected ? ListingColors.ink : ListingColors.border,
            ),
            shape: const StadiumBorder(),
            onSelected: (_) => setState(() => _selectedStatus = status),
          );
        },
      ),
    );
  }

  Widget _buildModerationCard(Report report) {
    final formattedDate =
        '${report.createdAt.day.toString().padLeft(2, '0')}/${report.createdAt.month.toString().padLeft(2, '0')}/${report.createdAt.year}';
    final reporterLabel = (report.reporterUsername?.isNotEmpty ?? false)
        ? '@${report.reporterUsername}'
        : (report.reporterId.isNotEmpty
              ? 'User #${report.reporterId}'
              : 'Member');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ListingColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.listingTitle,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: ListingColors.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            report.reason,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ListingColors.muted,
                            ),
                          ),
                          Text(
                            '• Pelapor: $reporterLabel',
                            style: const TextStyle(
                              fontSize: 12,
                              color: ListingColors.subtle,
                            ),
                          ),
                          Text(
                            '• $formattedDate',
                            style: const TextStyle(
                              fontSize: 12,
                              color: ListingColors.subtle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildStatusBadge(report.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              report.description,
              style: const TextStyle(
                fontSize: 13,
                color: ListingColors.ink,
                height: 1.45,
              ),
            ),
            if (report.moderationNote != null &&
                report.moderationNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ListingColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ListingColors.border),
                ),
                child: Text(
                  'Catatan: ${report.moderationNote!}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: ListingColors.muted,
                  ),
                ),
              ),
            ],
            const Divider(height: 22, color: ListingColors.border),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openListing(report),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Lihat Listing'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ListingColors.ink,
                    side: const BorderSide(color: ListingColors.border),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _showReviewSheet(report),
                  icon: const Icon(Icons.gavel_rounded, size: 16),
                  label: const Text('Tinjau'),
                  style: FilledButton.styleFrom(
                    backgroundColor: ListingColors.ink,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Moderasi Laporan',
          style: listingTitleStyle.copyWith(fontSize: 22),
        ),
        centerTitle: false,
      ),
      body: ListenableBuilder(
        listenable: _session,
        builder: (context, _) {
          if (!_session.isLoggedIn) {
            return ListView(
              children: [
                ListingMessage(
                  icon: Icons.shield_outlined,
                  title: 'Masuk sebagai moderator',
                  message:
                      'Kamu perlu masuk dengan akun staff/admin Pakelagi untuk '
                      'meninjau laporan pengguna.',
                  actionLabel: 'Masuk',
                  onAction: () => showListingLoginSheet(context, _session),
                ),
              ],
            );
          }

          if (_isForbidden) {
            return ListView(
              children: const [
                ListingMessage(
                  icon: Icons.lock_person_outlined,
                  title: 'Akses khusus moderator',
                  message:
                      'Halaman peninjauan laporan hanya dapat diakses oleh akun '
                      'admin atau staff Pakelagi.',
                ),
              ],
            );
          }

          return Column(
            children: [
              _buildFilterChips(),
              const Divider(height: 1, color: ListingColors.border),
              Expanded(child: _buildBody()),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return ListView(
        children: [
          ListingMessage(
            icon: Icons.wifi_off_rounded,
            title: 'Daftar laporan gagal dimuat',
            message: _errorMessage!,
            actionLabel: 'Coba lagi',
            onAction: _loadReports,
          ),
        ],
      );
    }

    final reports = _filteredReports;

    if (reports.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadReports,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ListingMessage(
              icon: Icons.verified_user_outlined,
              title: _selectedStatus == 'Semua'
                  ? 'Tidak ada laporan masuk'
                  : 'Tidak ada laporan ${_selectedStatus.toLowerCase()}',
              message: 'Semua laporan dari pengguna akan tampil di sini untuk ditinjau.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadReports,
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 10, bottom: 28),
        itemCount: reports.length,
        itemBuilder: (context, index) => _buildModerationCard(reports[index]),
      ),
    );
  }
}
