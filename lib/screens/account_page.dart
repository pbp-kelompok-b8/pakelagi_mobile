import 'package:flutter/material.dart';

import '../core/api_session.dart';
import 'akun_guest_view.dart';
import '../profiles/screens/profile_form_page.dart';
import '../profiles/models/profile.dart';
import '../profiles/services/profile_service.dart';

/// Ringkasan akun berdasarkan sesi dan profil pemilik dari server.
class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.session,
    required this.onOpenJournal,
    this.onOpenListings,
    this.onOpenFavorites,
  });
  final ApiSession session;
  final VoidCallback onOpenJournal;
  final VoidCallback? onOpenListings;
  final VoidCallback? onOpenFavorites;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _loggingOut = false;
  OwnProfile? _own;
  final Map<String, int?> _counts = {};
  final Set<String> _countErrors = {};
  String? _profileError;
  bool _loading = false;
  int _revision = -1;
  bool _member = false;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_sessionChanged);
    _sessionChanged();
  }

  void _sessionChanged() {
    final session = widget.session;
    final member = session.isLoggedIn && session.profileComplete;
    if (_revision == session.authenticationRevision && _member == member) {
      return;
    }
    _revision = session.authenticationRevision;
    _member = member;
    _own = null;
    _profileError = null;
    _loading = false;
    _counts.clear();
    _countErrors.clear();
    if (member) {
      _loadProfile();
      _loadCount('Listing saya', 'listings/mine/');
      _loadCount('Favorit', 'favorites/');
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadProfile() async {
    final revision = _revision;
    setState(() {
      _loading = true;
      _profileError = null;
    });
    try {
      final own = await ProfileService(widget.session).fetchOwn();
      if (!mounted || revision != _revision || !_member) return;
      setState(() => _own = own);
    } on ApiException catch (error) {
      if (mounted && revision == _revision && _member) {
        setState(() => _profileError = error.message);
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  Future<void> _loadCount(String label, String path) async {
    final revision = _revision;
    try {
      final data = await widget.session.getJson(path);
      final count = data is Map
          ? (label == 'Listing saya' && data['counts'] is Map
                ? data['counts']['all']
                : data['count'])
          : null;
      if (count is! int || count < 0) {
        throw const ApiException('Hitungan tidak tersedia.');
      }
      if (!mounted || revision != _revision || !_member) return;
      setState(() {
        _counts[label] = count;
        _countErrors.remove(label);
      });
    } on ApiException {
      if (!mounted || revision != _revision || !_member) return;
      setState(() => _countErrors.add(label));
    }
  }

  void _unavailable(String title) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: const Text('Fitur ini belum tersedia di aplikasi mobile.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _edit() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileFormPage(session: widget.session, edit: true),
      ),
    );
    if (mounted &&
        widget.session.isLoggedIn &&
        widget.session.profileComplete) {
      await _loadProfile();
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    super.dispose();
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    final error = await widget.session.logout();
    if (!mounted) return;
    setState(() => _loggingOut = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sesi lokal sudah dihapus. Server belum dapat dihubungi; sesi server mungkin masih aktif.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (_, _) => !widget.session.isLoggedIn
        ? Column(
            children: [
              if (widget.session.sessionExpired)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Semantics(
                    liveRegion: true,
                    child: const Text('Sesi berakhir. Silakan masuk kembali.'),
                  ),
                ),
              Expanded(
                child: AkunGuestView(
                  session: widget.session,
                  onOpenJournal: widget.onOpenJournal,
                ),
              ),
            ],
          )
        : SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Profil dan Akun',
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_loading) const LinearProgressIndicator(),
                  if (_own case final own?) ...[
                    CircleAvatar(
                      backgroundImage: own.profile.avatarUrl.isNotEmpty
                          ? NetworkImage(own.profile.avatarUrl)
                          : null,
                      onBackgroundImageError: own.profile.avatarUrl.isNotEmpty
                          ? (_, _) {}
                          : null,
                      child: Text(
                        own.profile.displayName.characters.first.toUpperCase(),
                      ),
                    ),
                    Text(own.profile.displayName),
                    if (own.profile.city.isNotEmpty) Text(own.profile.city),
                  ],
                  Text(widget.session.account!.username),
                  if (_profileError != null) ...[
                    Text(_profileError!),
                    TextButton(
                      onPressed: _loadProfile,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (!widget.session.profileComplete)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) =>
                              ProfileFormPage(session: widget.session),
                        ),
                      ),
                      child: const Text('Lengkapi profil'),
                    )
                  else ...[
                    TextButton(
                      onPressed: () => _unavailable('Etalase'),
                      child: const Text('Lihat etalase'),
                    ),
                    const Text('AKTIVITAS'),
                    for (final entry in {
                      'Listing saya': widget.onOpenListings,
                      'Favorit': widget.onOpenFavorites,
                      'Laporan saya': null,
                      'Draf jurnal': null,
                    }.entries)
                      ListTile(
                        title: Text(entry.key),
                        trailing: _countErrors.contains(entry.key)
                            ? IconButton(
                                tooltip: 'Coba lagi ${entry.key}',
                                icon: const Icon(Icons.refresh),
                                onPressed: () => _loadCount(
                                  entry.key,
                                  entry.key == 'Favorit'
                                      ? 'favorites/'
                                      : 'listings/mine/',
                                ),
                              )
                            : Text(
                                _counts[entry.key]?.toString() ??
                                    ([
                                              'Laporan saya',
                                              'Draf jurnal',
                                            ].contains(entry.key) ||
                                            _countErrors.contains(entry.key)
                                        ? 'Tidak tersedia'
                                        : '…'),
                              ),
                        onTap: entry.value ?? () => _unavailable(entry.key),
                      ),
                    const Text('PROFIL'),
                    for (final label in [
                      'Edit profil',
                      'Kontak penjual',
                      'Kota umum',
                    ])
                      ListTile(
                        title: Text(label),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _edit,
                      ),
                  ],
                  if (_member && _own?.account.isModerator == true) ...[
                    const Text('ADMIN'),
                    ListTile(
                      title: const Text('Moderasi'),
                      onTap: () => _unavailable('Moderasi'),
                    ),
                  ],
                  const Text('LAINNYA'),
                  ListTile(
                    title: const Text('Tentang Pakelagi'),
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: 'Pakelagi',
                      children: [
                        const Text(
                          'Temukan rumah baru untuk pakaian preloved. Transaksi berlangsung di luar Pakelagi.',
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    title: const Text('Hapus akun'),
                    subtitle: const Text('Belum tersedia di aplikasi mobile.'),
                    enabled: false,
                  ),
                  const Text('Transaksi berlangsung di luar Pakelagi.'),
                  FilledButton(
                    onPressed: _loggingOut ? null : _logout,
                    child: Text(_loggingOut ? 'Mengakhiri sesi…' : 'Keluar'),
                  ),
                ],
              ),
            ),
          ),
  );
}
