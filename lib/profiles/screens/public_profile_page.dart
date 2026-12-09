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
    final fallback = Semantics(
      label: '$label tidak tersedia',
      child: Icon(icon, size: 48),
    );
    return SizedBox(
      height: 120,
      child: url.isEmpty
          ? fallback
          : Image.network(
              url,
              fit: BoxFit.cover,
              semanticLabel: label,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil publik')),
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
        : ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _image(
                _data!.profile.coverUrl,
                'Foto sampul',
                Icons.landscape_outlined,
              ),
              _image(
                _data!.profile.avatarUrl,
                'Foto profil',
                Icons.person_outline,
              ),
              Text(
                _data!.profile.displayName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (_data!.profile.bio.isNotEmpty) Text(_data!.profile.bio),
              if (_data!.profile.city.isNotEmpty) Text(_data!.profile.city),
              const SizedBox(height: 24),
              const Text('Kontak penjual'),
              if (_data!.contact == null)
                const Text('Kontak tidak tersedia.')
              else ...[
                if (_data!.contact!.type != null)
                  Text(switch (_data!.contact!.type) {
                    'instagram' => 'Instagram',
                    'email' => 'Email',
                    _ => 'Lainnya',
                  }),
                if (_data!.contact!.value != null) Text(_data!.contact!.value!),
                if (_data!.contact!.phoneNumber.isNotEmpty)
                  Text(_data!.contact!.phoneNumber),
                if (_contactUri != null)
                  TextButton(
                    onPressed: _openContact,
                    child: const Text('Buka kontak'),
                  ),
              ],
            ],
          ),
  );
}
