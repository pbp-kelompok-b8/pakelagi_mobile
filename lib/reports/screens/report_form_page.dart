import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/widgets/listing_login_sheet.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/report.dart';
import '../services/report_service.dart';
import 'my_report_page.dart';

class ReportFormPage extends StatefulWidget {
  const ReportFormPage({
    super.key,
    required this.listingId,
    required this.listingTitle,
    this.service,
  });

  final int listingId;
  final String listingTitle;
  final ReportService? service;

  @override
  State<ReportFormPage> createState() => _ReportFormPageState();
}

class _ReportFormPageState extends State<ReportFormPage> {
  static const List<String> _reportReasons = [
    'Counterfeit',
    'Misleading',
    'Offensive',
    'Prohibited Item',
    'Other',
  ];

  late final ReportService _reportService = widget.service ?? ReportService();
  final _formKey = GlobalKey<FormState>();
  final _descController = TextEditingController();

  String _selectedReason = _reportReasons.first;
  bool _isChecking = false;
  bool _isSubmitting = false;
  bool _wasLoggedIn = false;
  Report? _existingReport;

  @override
  void initState() {
    super.initState();
    final session = _reportService.session;
    _wasLoggedIn = session.isLoggedIn;
    session.addListener(_onSessionChanged);
    if (_wasLoggedIn) {
      _checkExistingReport();
    }
  }

  @override
  void dispose() {
    _reportService.session.removeListener(_onSessionChanged);
    _descController.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    final loggedIn = _reportService.session.isLoggedIn;
    if (loggedIn == _wasLoggedIn) return;
    _wasLoggedIn = loggedIn;

    if (loggedIn) {
      _checkExistingReport();
    } else if (mounted) {
      setState(() {
        _existingReport = null;
        _isChecking = false;
      });
    }
  }

  String _extractErrorMessage(Object e) {
    if (e is ApiException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _checkExistingReport() async {
    setState(() => _isChecking = true);
    try {
      final existing = await _reportService.findReportForListing(
        widget.listingId,
      );
      if (!mounted) return;
      setState(() {
        _existingReport = existing;
        _isChecking = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 403 && !e.isProfileIncomplete) {
        _reportService.session.logout();
        return;
      }
      // Jika pengecekan awal gagal karena jaringan, biarkan form tetap bisa dicoba.
      setState(() => _isChecking = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isChecking = false);
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting || _existingReport != null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      // Pengecekan terakhir sebelum POST dikirim
      final existing = await _reportService.findReportForListing(
        widget.listingId,
      );
      if (existing != null) {
        if (!mounted) return;
        setState(() {
          _existingReport = existing;
          _isSubmitting = false;
        });
        return;
      }

      final created = await _reportService.createReport(
        listingId: widget.listingId,
        reason: _selectedReason,
        description: _descController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop<Report>(created);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 403 && !e.isProfileIncomplete) {
        _reportService.session.logout();
      }
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(_extractErrorMessage(e)),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _reportService.session;

    return Scaffold(
      appBar: AppBar(title: const Text('Laporkan Listing'), centerTitle: false),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) {
              if (!session.isLoggedIn) {
                return ListView(
                  children: [
                    ListingMessage(
                      icon: Icons.flag_outlined,
                      title: 'Masuk untuk melaporkan',
                      message:
                          'Kamu perlu masuk dengan akun Pakelagi terlebih dahulu '
                          'untuk mengirim laporan listing.',
                      actionLabel: 'Masuk',
                      onAction: () => showListingLoginSheet(context, session),
                    ),
                  ],
                );
              }

              if (_isChecking) {
                return const Center(child: CircularProgressIndicator());
              }

              if (_existingReport != null) {
                return ListView(
                  children: [
                    ListingMessage(
                      icon: Icons.assignment_turned_in_outlined,
                      title: 'Listing sudah pernah dilaporkan',
                      message:
                          'Kamu sudah mengirim laporan untuk "${widget.listingTitle}" '
                          'dengan alasan ${_existingReport!.reason} '
                          '(status: ${_existingReport!.status}). Setiap pengguna hanya '
                          'dapat mengirim satu laporan untuk listing yang sama.',
                      actionLabel: 'Lihat Laporan Saya',
                      onAction: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => MyReportsPage(session: session),
                          ),
                        );
                      },
                    ),
                  ],
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: ListingColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.flag_outlined,
                              color: Color(0xFF9A2E22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Listing yang dilaporkan',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: ListingColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.listingTitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedReason,
                        decoration: const InputDecoration(
                          labelText: 'Alasan Pelaporan',
                          border: OutlineInputBorder(),
                        ),
                        items: _reportReasons
                            .map(
                              (r) => DropdownMenuItem(value: r, child: Text(r)),
                            )
                            .toList(),
                        onChanged: _isSubmitting
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _selectedReason = val);
                                }
                              },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _descController,
                        enabled: !_isSubmitting,
                        maxLines: 4,
                        maxLength: 1000,
                        decoration: const InputDecoration(
                          labelText: 'Detail Keterangan',
                          hintText: 'Jelaskan mengapa listing ini melanggar aturan Pakelagi...',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Detail keterangan wajib diisi.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF9A2E22),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _isSubmitting ? null : _submit,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                          label: Text(
                            _isSubmitting ? 'Mengirim...' : 'Kirim Laporan',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
