import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../models/profile.dart';
import '../services/profile_service.dart';

/// Form pemilik bersama untuk onboarding dan edit, tanpa upload/cache privat.
class ProfileFormPage extends StatefulWidget {
  const ProfileFormPage({super.key, required this.session, this.edit = false});
  final ApiSession session;
  final bool edit;
  @override
  State<ProfileFormPage> createState() => _ProfileFormPageState();
}

class _ProfileFormPageState extends State<ProfileFormPage> {
  final _form = GlobalKey<FormState>();
  final _fields = {
    for (final key in [
      'display_name',
      'bio',
      'city',
      'avatar_url',
      'cover_url',
      'contact_value',
      'phone_number',
      'email',
    ])
      key: TextEditingController(),
  };
  late int _revision;
  OwnProfile? _original;
  String _contact = '';
  bool _busy = false,
      _loading = false,
      _removeAvatar = false,
      _removeCover = false;
  String? _error;
  Map<String, List<String>> _errors = {};
  bool get _changedSession =>
      widget.session.authenticationRevision != _revision;

  @override
  void initState() {
    super.initState();
    _revision = widget.session.authenticationRevision;
    widget.session.addListener(_sessionChanged);
    if (widget.edit) _load();
  }

  @override
  void didUpdateWidget(covariant ProfileFormPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.session, widget.session)) return;
    oldWidget.session.removeListener(_sessionChanged);
    widget.session.addListener(_sessionChanged);
    _revision = widget.session.authenticationRevision;
    for (final controller in _fields.values) {
      controller.clear();
    }
    _original = null;
    _contact = '';
    _removeAvatar = false;
    _removeCover = false;
    _errors = {};
    _error = null;
    _busy = false;
    _loading = false;
    if (widget.edit) _load();
  }

  void _sessionChanged() {
    if (!_changedSession || !mounted) return;
    for (final c in _fields.values) {
      c.clear();
    }
    setState(() {
      _original = null;
      _errors = {};
      _error = 'Sesi telah berubah. Silakan masuk kembali.';
    });
  }

  Future<void> _load() async {
    final session = widget.session;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final own = await ProfileService(session).fetchOwn();
      if (!mounted || !identical(session, widget.session) || _changedSession) {
        return;
      }
      _original = own;
      final values = ProfileInput.fromProfile(own).toCreateJson();
      for (final entry in _fields.entries) {
        entry.value.text = values[entry.key] as String;
      }
      _contact = own.contactType;
    } on ApiException catch (e) {
      if (mounted && identical(session, widget.session)) _error = e.message;
    } finally {
      if (mounted && identical(session, widget.session)) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _text(String key) => _fields[key]!.text.trim();
  ProfileInput _input() => ProfileInput(
    displayName: _text('display_name'),
    bio: _text('bio'),
    city: _text('city'),
    avatarUrl: widget.edit && _removeAvatar
        ? _original!.profile.avatarUrl
        : _text('avatar_url'),
    coverUrl: widget.edit && _removeCover
        ? _original!.profile.coverUrl
        : _text('cover_url'),
    contactType: _contact,
    contactValue: _normalizedContact(),
    phoneNumber: _phone(),
    email: _text('email'),
  );
  String _phone() {
    final value = _text('phone_number');
    return value.startsWith('08') ? '+62${value.substring(1)}' : value;
  }

  String _normalizedContact() {
    final value = _text('contact_value');
    if (_contact != 'instagram' || value.isEmpty) return value;
    final uri = Uri.tryParse(value);
    return (uri != null && uri.hasScheme
            ? uri.path.replaceAll(RegExp(r'^/|/$'), '')
            : value.replaceFirst(RegExp(r'^@'), ''))
        .toLowerCase();
  }

  Future<void> _save() async {
    final session = widget.session;
    if (_busy || _changedSession) return;
    setState(() => _errors = {});
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final service = ProfileService(session);
      if (widget.edit) {
        await service.update(
          _original!,
          _input(),
          removeAvatar: _removeAvatar,
          removeCover: _removeCover,
        );
      } else {
        await service.onboard(_input());
      }
      if (!mounted || !identical(session, widget.session) || _changedSession) {
        return;
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted && identical(session, widget.session)) {
        setState(() {
          _error = e.message;
          _errors = e.fieldErrors;
        });
      }
    } finally {
      if (mounted && identical(session, widget.session)) {
        setState(() => _busy = false);
      }
    }
  }

  // Sintaks saja, tanpa resolusi DNS. Backend tetap memvalidasi otoritatif.
  bool _externalHost(String host) {
    host = host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (!host.contains('.') ||
        ['.localhost', '.local', '.internal'].any(host.endsWith)) {
      return false;
    }
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.every((p) => p != null)) {
      final a = parts[0]!, b = parts[1]!;
      return parts.length == 4 &&
          parts.every((p) => p! >= 0 && p <= 255) &&
          a != 0 &&
          a != 10 &&
          a != 127 &&
          a < 224 &&
          !(a == 169 && b == 254) &&
          !(a == 172 && b >= 16 && b <= 31) &&
          !(a == 192 && (b == 168 || b == 0)) &&
          !(a == 100 && b >= 64 && b <= 127) &&
          !(a == 198 && [18, 19, 51].contains(b)) &&
          !(a == 203 && b == 0);
    }
    return true;
  }

  String? _validate(String key, String value, int max) {
    // Flag penghapusan menang atas URL, sesuai kontrak PATCH.
    if (widget.edit &&
        ((key == 'avatar_url' && _removeAvatar) ||
            (key == 'cover_url' && _removeCover))) {
      return null;
    }
    if (['city', 'contact_value'].contains(key) &&
        RegExp(
          r'\b(jalan|jl\.?|gang|gg\.?|nomor|no\.?|rt|rw)\s*\.?\s*\S+',
          caseSensitive: false,
        ).hasMatch(value)) {
      return 'Jangan cantumkan alamat rumah; gunakan kota/area umum atau kontak saja.';
    }
    if (key == 'display_name' && value.isEmpty) {
      return 'Nama tampilan wajib diisi.';
    }
    if (value.length > max) return 'Maksimal $max karakter.';
    if (value.isEmpty) {
      if (key == 'contact_value' && _contact.isNotEmpty) {
        return 'Isi nilai kontak atau batalkan metode kontak.';
      }
      return null;
    }
    if (key == 'avatar_url' || key == 'cover_url') {
      final uri = Uri.tryParse(value);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          !_externalHost(uri.host) ||
          !uri.host.contains('.')) {
        return 'Gunakan URL HTTPS eksternal yang valid.';
      }
    }
    if (key == 'phone_number' &&
        !RegExp(r'^\+[1-9][0-9]{1,14}$').hasMatch(_phone())) {
      return 'Gunakan + dan 2–15 digit, atau awalan 08.';
    }
    if ((key == 'email' || (key == 'contact_value' && _contact == 'email')) &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Masukkan email yang valid.';
    }
    if (key == 'contact_value') {
      if (_contact.isEmpty) return 'Pilih metode kontak.';
      if (_contact == 'instagram') {
        final uri = Uri.tryParse(value);
        if ((uri != null &&
                uri.hasScheme &&
                (!['instagram.com', 'www.instagram.com'].contains(uri.host) ||
                    !['http', 'https'].contains(uri.scheme) ||
                    uri.userInfo.isNotEmpty ||
                    uri.hasPort ||
                    uri.hasQuery ||
                    uri.hasFragment)) ||
            !RegExp(r'^[a-z0-9_](?:[a-z0-9_.]{0,28}[a-z0-9_])?$')
                .hasMatch(_normalizedContact()) ||
            _normalizedContact().contains('..') ||
            [
              'p',
              'reel',
              'reels',
              'stories',
              'explore',
              'accounts',
              'direct',
              'about',
              'developer',
              'legal',
              'web',
            ].contains(_normalizedContact())) {
          return 'Masukkan handle atau URL profil Instagram yang valid.';
        }
      }
      if (_contact == 'other') {
        final uri = Uri.tryParse(value);
        if (uri != null &&
            uri.hasScheme &&
            (!['http', 'https'].contains(uri.scheme) ||
                uri.host.isEmpty ||
                uri.userInfo.isNotEmpty)) {
          return 'URL kontak hanya boleh HTTP/HTTPS tanpa kredensial.';
        }
      }
    }
    return null;
  }

  Widget _field(
    String key,
    String label,
    int max, {
    String? helper,
    String? hint,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: TextFormField(
      key: Key(key),
      controller: _fields[key],
      enabled: !_busy,
      minLines: lines,
      maxLines: lines,
      textInputAction: TextInputAction.next,
      keyboardType: key.contains('url')
          ? TextInputType.url
          : key == 'phone_number'
          ? TextInputType.phone
          : key == 'email' || (key == 'contact_value' && _contact == 'email')
          ? TextInputType.emailAddress
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 4,
        errorMaxLines: 4,
        errorText: _errors[key]?.join('\n'),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (v) => _validate(key, v!.trim(), max),
      onChanged: (_) => setState(() {
        _errors.remove(key);
      }),
    ),
  );

  Widget _image(String key, String label, bool remove) {
    final url = _text(key);
    final uri = Uri.tryParse(url);
    final canPreview =
        !remove &&
        url.isNotEmpty &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        _validate(key, url, 2048) == null;
    final fallback = Center(
      child: Icon(
        key == 'avatar_url' ? Icons.person_outline : Icons.landscape_outlined,
        semanticLabel: 'Pratinjau $label tidak tersedia',
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 96,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F0E8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: canPreview
              ? Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => fallback,
                )
              : fallback,
        ),
        _field(key, '$label (URL)', 2048),
        if (widget.edit)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              key == 'avatar_url' ? 'Hapus foto profil' : 'Hapus foto sampul',
            ),
            value: remove,
            onChanged: _busy
                ? null
                : (v) => setState(() {
                    if (key == 'avatar_url') {
                      _removeAvatar = v!;
                    } else {
                      _removeCover = v!;
                    }
                  }),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: const Color(0xFFFBF8F3),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFBF8F3),
        title: const Text('Profil'),
        centerTitle: true,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back),
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _changedSession
          ? Center(child: Text(_error!))
          : widget.edit && _original == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error ?? 'Profil belum dimuat.'),
                  TextButton(onPressed: _load, child: const Text('Coba lagi')),
                ],
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Form(
                  key: _form,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!widget.edit)
                          Container(
                            padding: const EdgeInsets.all(16),
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBF2DC),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Satu langkah lagi',
                                  style: TextStyle(
                                    fontFamily: 'Fraunces',
                                    fontSize: 26,
                                    color: Color(0xFF8A6416),
                                  ),
                                ),
                                Text(
                                  'Isi nama tampilan untuk menjadi Member. Field lain opsional.',
                                ),
                              ],
                            ),
                          ),
                        _field('display_name', 'Nama tampilan', 150),
                        _field('bio', 'Bio (opsional)', 500, lines: 3),
                        _field(
                          'city',
                          'Kota umum',
                          100,
                          helper: 'Tampil di etalase. Isi kota/area umum, bukan alamat rumah.',
                        ),
                        _image('avatar_url', 'Foto profil', _removeAvatar),
                        _image('cover_url', 'Foto sampul', _removeCover),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 24),
                          child: Text(
                            'Gunakan URL HTTPS eksternal, bukan upload. Host gambar dapat menerima alamat IP pengguna. Menghapus URL tidak menghapus file di layanan eksternal.',
                          ),
                        ),
                        const Text(
                          'Kontak penjual',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 18,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final entry in {
                              'instagram': 'Instagram',
                              'email': 'Email',
                              'other': 'Lainnya',
                            }.entries)
                              ChoiceChip(
                                label: Text(entry.value),
                                selected: _contact == entry.key,
                                onSelected: _busy
                                    ? null
                                    : (selected) => setState(() {
                                        _contact = selected ? entry.key : '';
                                        _errors.remove('contact_type');
                                        _errors.remove('contact_value');
                                      }),
                              ),
                          ],
                        ),
                        if (_errors['contact_type'] case final errors?)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              errors.join('\n'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        _field(
                          'contact_value',
                          _contact == 'instagram'
                              ? 'Akun Instagram'
                              : _contact == 'email'
                              ? 'Email kontak penjual'
                              : 'Nilai kontak',
                          254,
                          hint: _contact == 'instagram'
                              ? '@nama.akun'
                              : _contact == 'email'
                              ? 'kontak@example.com'
                              : 'Teks atau URL HTTP/HTTPS aman',
                        ),
                        _field(
                          'phone_number',
                          'Nomor telepon (opsional)',
                          16,
                          helper: 'Opsional dan tidak diverifikasi. Awalan 08 dinormalisasi ke +62.',
                        ),
                        _field(
                          'email',
                          'Email akun (privat)',
                          254,
                          helper: 'Opsional, belum diverifikasi. Bukan email kontak penjual dan tidak disalin otomatis.',
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(_error!),
                            ),
                          ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFB04B25),
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _busy ? null : _save,
                          child: Text(_busy ? 'Menyimpan…' : 'Simpan profil'),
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
