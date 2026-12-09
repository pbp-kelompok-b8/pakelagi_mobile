import 'package:flutter/material.dart';

import '../core/api_session.dart';
import '../favorites/favorites_store.dart';
import '../listings/screens/storefront_page.dart';
import '../listings/services/listing_service.dart';
import 'akun_guest_view.dart';
import 'account_deletion_page.dart';
import '../profiles/services/account_deletion_recovery.dart';
import 'widgets/account_menu_section.dart';
import '../profiles/screens/profile_form_page.dart';
import '../profiles/screens/profile_deletion_page.dart';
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
    this.onOpenReports,
    this.onOpenDrafts,
    this.deletionAdapter,
    this.onAccountDeleted,
  });
  final ApiSession session;
  final AccountDeletionAdapter? deletionAdapter;
  final VoidCallback? onAccountDeleted;
  final VoidCallback onOpenJournal;
  final VoidCallback? onOpenListings;
  final VoidCallback? onOpenFavorites;
  final VoidCallback? onOpenReports;
  final VoidCallback? onOpenDrafts;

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

  late final FavoritesStore _favorites = FavoritesStore.of(widget.session);

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_sessionChanged);
    _favorites.addListener(_favoritesChanged);
    _sessionChanged();
  }

  /// Hati di Beranda/Katalog/detail mengubah favorit tanpa membuka halaman
  /// ini, jadi jumlahnya diikuti dari [FavoritesStore] yang sama.
  void _favoritesChanged() {
    if (!mounted || !_member) return;
    if (!_favorites.loaded) {
      // Daftar lengkap belum dimuat: minta ulang jumlahnya dari server.
      if (!_favorites.isLoading) _loadCount('Favorit', 'favorites/');
      return;
    }
    final count = _favorites.items.length;
    if (_counts['Favorit'] == count && !_countErrors.contains('Favorit')) {
      return;
    }
    setState(() {
      _counts['Favorit'] = count;
      _countErrors.remove('Favorit');
    });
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

  /// Etalase publik milik akun ini (sama seperti yang dilihat pembeli).
  void _openStorefront() {
    final account = widget.session.account;
    if (account == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => StorefrontPage(
          service: ListingService(widget.session),
          sellerId: account.id,
          sellerName: _own?.profile.displayName,
        ),
      ),
    );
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

  Future<void> _deleteAccount() async {
    final result = await Navigator.of(context).push<DeletionOutcome>(
      MaterialPageRoute(
        builder: (_) => AccountDeletionPage(
          session: widget.session,
          adapter: widget.deletionAdapter,
        ),
      ),
    );
    if (!mounted) return;
    if (result == DeletionOutcome.deleted) {
      widget.onAccountDeleted?.call();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Akun telah dihapus.')));
    } else if (result == DeletionOutcome.expired) {
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Masuk kembali')),
            body: AkunGuestView(
              session: widget.session,
              onOpenJournal: widget.onOpenJournal,
            ),
          ),
        ),
      );
    }
  }

  Future<void> _deleteProfile() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileDeletionPage(session: widget.session),
      ),
    );
    // AccountPage listens to profile completeness and displays safe onboarding
    // without logging out or automatically creating a replacement profile.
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
    _favorites.removeListener(_favoritesChanged);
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

  Widget _avatarFallback() {
    final name =
        (_own?.profile.displayName ?? widget.session.account?.username ?? '')
            .trim();
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return ColoredBox(
      color: const Color(0xFFF7DCCD),
      child: Center(
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: const TextStyle(
            color: Color(0xFFB04B25),
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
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
        : ColoredBox(
            color: const Color(0xFFFBF8F3),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Akun',
                          style: TextStyle(
                            fontFamily: 'Fraunces',
                            fontSize: 26,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_loading) const LinearProgressIndicator(),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: const Color(0xFFECE5D9)),
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Row(
                            children: [
                              ClipOval(
                                child: SizedBox.square(
                                  dimension: 72,
                                  child:
                                      _own?.profile.avatarUrl.isNotEmpty == true
                                      ? Image.network(
                                          _own!.profile.avatarUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) =>
                                              _avatarFallback(),
                                        )
                                      : _avatarFallback(),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_own case final own?)
                                      Text(
                                        own.profile.displayName,
                                        style: const TextStyle(
                                          color: Color(0xFF1D1A16),
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    Text(
                                      widget.session.account!.username,
                                      style: const TextStyle(
                                        color: Color(0xFF645C52),
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (_own?.profile.city.isNotEmpty == true)
                                      Text(
                                        _own!.profile.city,
                                        style: const TextStyle(
                                          color: Color(0xFF645C52),
                                          fontSize: 12,
                                        ),
                                      ),
                                    if (_member)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                            foregroundColor: const Color(
                                              0xFF1D1A16,
                                            ),
                                            side: const BorderSide(
                                              color: Color(0xFFDDD4C5),
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          onPressed: _openStorefront,
                                          child: const Text('Lihat etalase'),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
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
                          AccountMenuSection(
                            title: 'AKTIVITAS',
                            children: [
                              for (final entry in {
                                'Listing saya': widget.onOpenListings,
                                'Favorit': widget.onOpenFavorites,
                                'Laporan saya': widget.onOpenReports,
                                'Draf jurnal': widget.onOpenDrafts,
                              }.entries)
                                AccountMenuItem(
                                  label: entry.key,
                                  icon: {
                                    'Listing saya': Icons.sell_outlined,
                                    'Favorit': Icons.favorite_border,
                                    'Laporan saya': Icons.flag_outlined,
                                    'Draf jurnal': Icons.edit_note,
                                  }[entry.key]!,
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
                                                      _countErrors.contains(
                                                        entry.key,
                                                      )
                                                  ? (entry.value == null
                                                        ? 'Tidak tersedia'
                                                        : '')
                                                  : '…'),
                                        ),
                                  onTap:
                                      entry.value ??
                                      () => _unavailable(entry.key),
                                ),
                            ],
                          ),
                          AccountMenuSection(
                            title: 'PROFIL',
                            children: [
                              for (final label in [
                                'Edit profil',
                                'Kontak penjual',
                                'Kota umum',
                              ])
                                AccountMenuItem(
                                  label: label,
                                  icon: {
                                    'Edit profil': Icons.person_outline,
                                    'Kontak penjual': Icons.alternate_email,
                                    'Kota umum': Icons.location_on_outlined,
                                  }[label]!,
                                  onTap: _edit,
                                ),
                            ],
                          ),
                        ],
                        if (_member && _own?.account.isModerator == true)
                          AccountMenuSection(
                            title: 'ADMIN',
                            children: [
                              AccountMenuItem(
                                label: 'Moderasi',
                                icon: Icons.shield_outlined,
                                onTap: () => _unavailable('Moderasi'),
                              ),
                            ],
                          ),
                        AccountMenuSection(
                          title: 'LAINNYA',
                          children: [
                            AccountMenuItem(
                              label: 'Tentang Pakelagi',
                              icon: Icons.info_outline,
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
                            AccountMenuItem(
                              label: _loggingOut
                                  ? 'Mengakhiri sesi…'
                                  : 'Keluar',
                              icon: Icons.logout,
                              onTap: _loggingOut ? null : _logout,
                            ),
                            AccountMenuItem(
                              label: 'Hapus profil',
                              icon: Icons.person_remove_outlined,
                              danger: true,
                              onTap: _deleteProfile,
                            ),
                            if (_own?.account.isStaff != true &&
                                _own?.account.isSuperuser != true)
                              AccountMenuItem(
                                label: 'Hapus akun',
                                icon: Icons.delete_outline,
                                danger: true,
                                onTap: _deleteAccount,
                              ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 24, bottom: 8),
                          child: Text(
                            'Transaksi berlangsung di luar Pakelagi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF847B6F),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
  );
}
