import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../services/profile_service.dart';
import '../widgets/deletion_page_layout.dart';

/// Konfirmasi penghapusan biodata, bukan penghapusan akun.
class ProfileDeletionPage extends StatefulWidget {
  const ProfileDeletionPage({super.key, required this.session});

  final ApiSession session;

  @override
  State<ProfileDeletionPage> createState() => _ProfileDeletionPageState();
}

class _ProfileDeletionPageState extends State<ProfileDeletionPage> {
  bool _busy = false;
  bool _uncertain = false;
  String? _error;
  late final int _revision;
  bool get _changedSession =>
      _revision != widget.session.authenticationRevision;

  @override
  void initState() {
    super.initState();
    _revision = widget.session.authenticationRevision;
    widget.session.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    if (mounted && _changedSession) setState(() {});
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    super.dispose();
  }

  Future<void> _checkStatus() async {
    if (_busy || _changedSession) return;
    setState(() => _busy = true);
    try {
      final absent = await ProfileService(widget.session).checkDeletionStatus();
      if (!mounted || _changedSession) return;
      if (absent) {
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _uncertain = false;
          _error = 'Profil masih ada. Tinjau konfirmasi di atas sebelum menghapus lagi.';
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy || _changedSession) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ProfileService(widget.session).deleteOwn();
      if (mounted && !_changedSession) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _uncertain =
              error.statusCode == null ||
              error.statusCode! >= 500 ||
              error.code == 'invalid_response';
          _error = _uncertain
              ? 'Hasil penghapusan belum dapat dipastikan. Periksa status profil sebelum mencoba lagi.'
              : error.statusCode == 403
              ? 'Izin penghapusan ditolak. Profil tidak dihapus.'
              : error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DeletionPageLayout(
    title: 'Hapus profil',
    icon: Icons.person_remove_outlined,
    subtitle: 'Kelola profil Anda. Akun tetap dapat digunakan.',
    child: _changedSession
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Sesi berubah. Tutup halaman ini dan buka kembali dari akun aktif.',
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          )
        : ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'Hanya profil dan biodata yang dihapus. Anda dapat melengkapi profil lagi setelahnya.',
              ),
              const SizedBox(height: 16),
              const Text(
                'Akun, token login, listing, favorit, panduan, dan laporan tetap ada.',
              ),
              const SizedBox(height: 16),
              const Text('File eksternal dari tautan foto tidak dihapus.'),
              const SizedBox(height: 24),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Semantics(liveRegion: true, child: Text(_error!)),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: LinearProgressIndicator(),
                ),
              FilledButton(
                onPressed: _busy ? null : (_uncertain ? _checkStatus : _delete),
                child: Text(
                  _uncertain ? 'Periksa status profil' : 'Hapus profil',
                ),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('Batal'),
              ),
            ],
          ),
  );
}
