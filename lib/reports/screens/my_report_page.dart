import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/widgets/listing_login_sheet.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/report.dart';
import '../services/report_service.dart';
import 'moderation_reports_page.dart';

class MyReportsPage extends StatefulWidget {
  const MyReportsPage({super.key, this.session});

  final ApiSession? session;

  @override
  State<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<MyReportsPage> {
  final ReportService _reportService = ReportService();
  late final ApiSession _session = widget.session ?? ApiSession.instance;

  List<Report> _allReports = [];
  String _selectedStatus = 'Semua';
  bool _isLoading = true;
  String? _errorMessage;
  bool _wasLoggedIn = false;

  final List<String> _statusFilters = [
    'Semua',
    'Open',
    'Reviewing',
    'Resolved',
    'Rejected',
  ];

  final List<String> _reportReasons = [
    'Counterfeit',
    'Misleading',
    'Offensive',
    'Prohibited Item',
    'Other',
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
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final reports = await _reportService.fetchMyReports();
      if (!mounted) return;
      setState(() {
        _allReports = reports;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 403 && !e.isProfileIncomplete) {
        _session.logout();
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

  Future<void> _confirmDelete(Report report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus laporan?'),
        content: Text(
          'Laporan untuk "${report.listingTitle}" akan dihapus permanen dan tidak bisa dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF9A2E22),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _reportService.deleteReport(report.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Laporan berhasil dihapus.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      _loadReports();
    } catch (e) {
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
  }

  void _showEditSheet(Report report) {
    String selectedReason = _reportReasons.contains(report.reason)
        ? report.reason
        : _reportReasons.last;
    final descController = TextEditingController(text: report.description);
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
                    'Edit Laporan',
                    style: listingTitleStyle.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.listingTitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: ListingColors.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedReason,
                    decoration: const InputDecoration(
                      labelText: 'Alasan Pelaporan',
                      border: OutlineInputBorder(),
                    ),
                    items: _reportReasons
                        .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() => selectedReason = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Detail Keterangan',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ListingColors.brand,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (descController.text.trim().isEmpty) return;
                              setModalState(() => isSubmitting = true);
                              try {
                                await _reportService.updateReport(
                                  reportId: report.id,
                                  reason: selectedReason,
                                  description: descController.text.trim(),
                                );
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                }
                                if (!mounted) return;
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    const SnackBar(
                                      content: Text('Laporan diperbarui.'),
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
                          : const Text('Simpan Perubahan'),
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

  void _showReportDetail(Report report) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    report.listingTitle,
                    style: listingTitleStyle.copyWith(fontSize: 18),
                  ),
                ),
                const SizedBox(width: 8),
                _buildStatusBadge(report.status),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Alasan: ${report.reason}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: ListingColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              report.description,
              style: const TextStyle(color: ListingColors.ink, height: 1.5),
            ),
            if (report.moderationNote != null &&
                report.moderationNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ListingColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ListingColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Catatan Moderator',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ListingColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      report.moderationNote!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: ListingColors.muted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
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
          return ChoiceChip(
            label: Text(status),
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
            onSelected: (_) {
              setState(() => _selectedStatus = status);
            },
          );
        },
      ),
    );
  }

  Widget _buildReportCard(Report report) {
    final formattedDate =
        '${report.createdAt.day.toString().padLeft(2, '0')}/${report.createdAt.month.toString().padLeft(2, '0')}/${report.createdAt.year}';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ListingColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showReportDetail(report),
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
                        Row(
                          children: [
                            const Icon(
                              Icons.flag_outlined,
                              size: 14,
                              color: ListingColors.subtle,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              report.reason,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ListingColors.muted,
                              ),
                            ),
                            const SizedBox(width: 8),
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: ListingColors.ink,
                  height: 1.45,
                ),
              ),
              if (report.isOpen) ...[
                const Divider(height: 22, color: ListingColors.border),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _showEditSheet(report),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Ubah'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ListingColors.ink,
                        side: const BorderSide(color: ListingColors.border),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _confirmDelete(report),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text('Hapus'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF9A2E22),
                        side: const BorderSide(color: ListingColors.border),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Laporan Saya',
          style: listingTitleStyle.copyWith(fontSize: 22),
        ),
        centerTitle: false,
        actions: [
          // Hanya moderator yang punya akses ke peninjauan laporan.
          if (_session.isModerator)
            IconButton(
              tooltip: 'Moderasi Laporan (Admin)',
              onPressed: () {
                Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => ModerationReportsPage(session: _session),
                  ),
                );
              },
              icon: const Icon(Icons.shield_outlined),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _session,
        builder: (context, _) {
          if (!_session.isLoggedIn) {
            return ListView(
              children: [
                ListingMessage(
                  icon: Icons.flag_outlined,
                  title: 'Masuk untuk melihat laporan',
                  message:
                      'Kamu perlu masuk dengan akun Pakelagi terlebih dahulu '
                      'untuk melihat dan mengelola laporan listing.',
                  actionLabel: 'Masuk',
                  onAction: () => showListingLoginSheet(context, _session),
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
            title: 'Laporan gagal dimuat',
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
              icon: Icons.assignment_turned_in_outlined,
              title: _selectedStatus == 'Semua'
                  ? 'Belum ada laporan yang dibuat'
                  : 'Tidak ada laporan ${_selectedStatus.toLowerCase()}',
              message: 'Jika menemukan listing yang melanggar aturan, kamu dapat melaporkannya langsung dari halaman detail produk.',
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
        itemBuilder: (context, index) => _buildReportCard(reports[index]),
      ),
    );
  }
}
