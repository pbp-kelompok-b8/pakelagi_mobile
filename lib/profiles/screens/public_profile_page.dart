import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_session.dart';
import '../models/profile.dart';
import '../services/profile_service.dart';

/// Biodata baca-saja; tidak mengambil data akun atau etalase listing.
class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({
    super.key,
    required this.session,
    required this.userId,
    this.openLink,
  });
  final Future<bool> Function(Uri)? openLink;
  final ApiSession session;
  final int userId;

  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  PublicProfile? _data;
  String? _error;
  bool _loading = true;
  int _request = 0;
  late int _revision;
  late int _profileRevision;
  late bool _complete;

  @override
  void initState() {
    super.initState();
    _observeSession();
    widget.session.addListener(_sessionChanged);
    _load();
  }

  void _observeSession() {
    _revision = widget.session.authenticationRevision;
    _profileRevision = widget.session.profileRevision;
    _complete = widget.session.profileComplete;
  }

  void _sessionChanged() {
    if (_revision == widget.session.authenticationRevision &&
        _profileRevision == widget.session.profileRevision &&
        _complete == widget.session.profileComplete) {
      return;
    }
    _observeSession();
    _load();
  }

  @override
  void didUpdateWidget(covariant PublicProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session == widget.session &&
        oldWidget.userId == widget.userId) {
      return;
    }
    oldWidget.session.removeListener(_sessionChanged);
    widget.session.addListener(_sessionChanged);
    _observeSession();
    _load();
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _data = null;
      _error = null;
    });
    try {
      final data = await ProfileService(widget.session)
          .fetchPublic(widget.userId);
      if (mounted && request == _request) {
        setState(() {
          if (data.profile.displayName.trim().isEmpty) {
            _error = 'Profil tidak ditemukan.';
          } else {
            _data = data;
          }
        });
      }
    } on ApiException catch (e) {
      if (mounted && request == _request) {
        setState(
          () => _error = e.statusCode == 404
              ? 'Profil tidak ditemukan.'
              : 'Profil belum dapat dimuat. Silakan coba lagi.',
        );
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Uri? get _contactUri {
    final uri = Uri.tryParse(_data?.contact?.url ?? '');
    if (uri == null || uri.userInfo.isNotEmpty) return null;
    if (uri.scheme == 'https' && uri.host.isNotEmpty) return uri;
    if (uri.scheme == 'mailto' &&
        !uri.hasAuthority &&
        uri.path.isNotEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment) {
      return uri;
    }
    return null;
  }

  Future<void> _openContact() async {
    final uri = _contactUri;
    if (uri == null) return;
    final request = _request;
    var opened = false;
    try {
      opened = await (widget.openLink?.call(uri) ?? launchUrl(uri));
    } catch (_) {
      // Jangan tampilkan exception platform atau URL kontak dalam error.
    }
    if (!opened && mounted && request == _request) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tautan belum dapat dibuka.')),
      );
    }
  }

  Widget _image(String url, String label, IconData icon) {
    final avatar = label == 'Foto profil';
    final initials = _data!.profile.displayName
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s.characters.first)
        .join()
        .toUpperCase();
    final fallback = Semantics(
      label: '$label tidak tersedia',
      image: true,
      excludeSemantics: true,
      child: avatar && initials.isNotEmpty
          ? Text(
              initials,
              style: const TextStyle(
                fontFamily: 'Fraunces',
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: Color(0xFFB04B25),
              ),
            )
          : Icon(icon, color: const Color(0xFFB04B25)),
    );
    return Container(
      height: 96,
      width: avatar ? 96 : double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: avatar ? const Color(0xFFF7DCCD) : const Color(0xFFF5F0E8),
        borderRadius: BorderRadius.circular(avatar ? 999 : 14),
      ),
      child: url.isEmpty
          ? Center(child: fallback)
          : Image.network(
              url,
              fit: BoxFit.cover,
              semanticLabel: label,
              errorBuilder: (_, _, _) => Center(child: fallback),
            ),
    );
  }

  Widget _card(List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: const Color(0xFFECE5D9)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  // Tampilan field mengikuti form pemilik, tetapi bukan input yang dapat diedit.
  Widget _field(String label, String value, {int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF645C52),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: BoxConstraints(minHeight: lines == 1 ? 52 : 100),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFDDD4C5)),
          ),
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1D1A16),
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFBF8F3),
    appBar: AppBar(
      backgroundColor: const Color(0xFFFBF8F3),
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      title: const Text(
        'Profil publik',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      leadingWidth: 72,
      leading: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: IconButton(
          style: IconButton.styleFrom(backgroundColor: const Color(0xFFF5F0E8)),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.arrow_back, size: 22),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _data == null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? 'Profil belum dapat dimuat.'),
                TextButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            ),
          )
        : SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        child: _image(
                          _data!.profile.avatarUrl,
                          'Foto profil',
                          Icons.person_outline,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _card([
                        _field('Nama tampilan', _data!.profile.displayName),
                        if (_data!.profile.bio.isNotEmpty)
                          _field(
                            'Bio (opsional)',
                            _data!.profile.bio,
                            lines: 3,
                          ),
                        if (_data!.profile.city.isNotEmpty)
                          _field('Kota umum', _data!.profile.city),
                      ]),
                      _card([
                        const Text(
                          'Foto sampul',
                          style: TextStyle(
                            color: Color(0xFF645C52),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _image(
                          _data!.profile.coverUrl,
                          'Foto sampul',
                          Icons.landscape_outlined,
                        ),
                        const SizedBox(height: 18),
                      ]),
                      _card([
                        const Text(
                          'Kontak penjual',
                          style: TextStyle(
                            color: Color(0xFF1D1A16),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_data!.contact == null)
                          const Text(
                            'Kontak tidak tersedia.',
                            style: TextStyle(
                              color: Color(0xFF645C52),
                              height: 1.5,
                            ),
                          )
                        else ...[
                          if (_data!.contact!.type != null)
                            _field(
                              'Metode utama',
                              switch (_data!.contact!.type) {
                                'instagram' => 'Instagram',
                                'email' => 'Email',
                                _ => 'Lainnya',
                              },
                            ),
                          if (_data!.contact!.value != null)
                            _field(switch (_data!.contact!.type) {
                              'instagram' => 'Akun Instagram',
                              'email' => 'Email kontak penjual',
                              _ => 'Nilai kontak',
                            }, _data!.contact!.value!),
                          if (_data!.contact!.phoneNumber.isNotEmpty)
                            _field(
                              'Nomor telepon (opsional)',
                              _data!.contact!.phoneNumber,
                            ),
                          if (_contactUri != null)
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: const Color(0xFF1D1A16),
                                minimumSize: const Size.fromHeight(52),
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onPressed: _openContact,
                              child: const Text('Buka kontak'),
                            ),
                        ],
                        const SizedBox(height: 18),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
  );
}
