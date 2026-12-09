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
  late int _profileRevision;
  late bool _edit = widget.edit;
  OwnProfile? _original;
  String _contact = '';
  bool _busy = false,
      _loading = false,
      _removeAvatar = false,
      _removeCover = false;
  String? _error;
  bool _saveUncertain = false;
  Map<String, List<String>> _errors = {};
  bool get _changedSession =>
      widget.session.authenticationRevision != _revision;
  bool get _staleForm =>
      _changedSession || widget.session.profileRevision != _profileRevision;

  @override
  void initState() {
    super.initState();
    _revision = widget.session.authenticationRevision;
    _profileRevision = widget.session.profileRevision;
    widget.session.addListener(_sessionChanged);
    _fields['email']!.text = widget.session.account?.email ?? '';
    if (_edit) _load();
  }

  @override
  void didUpdateWidget(covariant ProfileFormPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.session, widget.session)) return;
    oldWidget.session.removeListener(_sessionChanged);
    widget.session.addListener(_sessionChanged);
    _revision = widget.session.authenticationRevision;
    _profileRevision = widget.session.profileRevision;
    _edit = widget.edit;
    for (final controller in _fields.values) {
      controller.clear();
    }
    _original = null;
    _contact = '';
    _removeAvatar = false;
    _removeCover = false;
    _errors = {};
    _error = null;
    _saveUncertain = false;
    _busy = false;
    _loading = false;
    _fields['email']!.text = widget.session.account?.email ?? '';
    if (_edit) _load();
  }

  void _sessionChanged() {
    if (!_staleForm || !mounted) return;
    for (final c in _fields.values) {
      c.clear();
    }
    setState(() {
      _original = null;
      _contact = '';
      _removeAvatar = false;
      _removeCover = false;
      _errors = {};
      _saveUncertain = false;
      _busy = false;
      _loading = false;
      _error = _changedSession
          ? 'Sesi telah berubah. Silakan masuk kembali.'
          : 'Profil telah berubah. Buka kembali formulir untuk melanjutkan.';
    });
  }

  Future<void> _load({bool preserveDraft = false}) async {
    final session = widget.session;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final own = await ProfileService(session).fetchOwn();
      if (!mounted || !identical(session, widget.session) || _staleForm) {
        return;
      }
      _original = own;
      if (!preserveDraft) {
        final values = ProfileInput.fromProfile(own).toCreateJson();
        for (final entry in _fields.entries) {
          entry.value.text = values[entry.key] as String;
        }
        _contact = own.contactType;
        _removeAvatar = false;
        _removeCover = false;
      }
      _edit = true;
      _saveUncertain = false;
      _errors = {};
      if (preserveDraft) {
        _error = 'Data tersimpan telah diperiksa. Draf tetap dipertahankan; tinjau sebelum menyimpan lagi.';
      }
    } on ApiException catch (e) {
      if (mounted && identical(session, widget.session) && !_staleForm) {
        if (e.isProfileIncomplete) {
          _edit = false;
          _original = null;
          _saveUncertain = false;
          _error = null;
        } else {
          _error = e.message;
        }
      }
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
    avatarUrl: _edit && _removeAvatar
        ? _original!.profile.avatarUrl
        : _text('avatar_url'),
    coverUrl: _edit && _removeCover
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
    if (_busy || _staleForm) return;
    setState(() => _errors = {});
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final service = ProfileService(session);
      if (_edit) {
        await service.update(
          _original!,
          _input(),
          removeAvatar: _removeAvatar,
          removeCover: _removeCover,
        );
      } else {
        await service.onboard(_input());
      }
      if (!mounted || !identical(session, widget.session) || _staleForm) {
        return;
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted && identical(session, widget.session) && !_staleForm) {
        if (!_edit &&
            e.statusCode == 409 &&
            e.code == 'profile_already_complete') {
          _edit = true;
          await _load();
          return;
        }
        setState(() {
          if (e.isProfileIncomplete) {
            _edit = false;
            _original = null;
            _removeAvatar = false;
            _removeCover = false;
          }
          _saveUncertain = e.isNetworkError || (e.statusCode ?? 0) >= 500;
          _error = _saveUncertain
              ? 'Hasil penyimpanan belum diketahui. Periksa data tersimpan sebelum mengirim ulang.'
              : e.message;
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
    if (_edit &&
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
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF645C52),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (key == 'bio')
              Text(
                '${_fields[key]!.text.length} / $max',
                style: const TextStyle(color: Color(0xFF847B6F), fontSize: 12),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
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
              : key == 'email' ||
                    (key == 'contact_value' && _contact == 'email')
              ? TextInputType.emailAddress
              : TextInputType.text,
          decoration: InputDecoration(
            hintText: hint,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            helperStyle: const TextStyle(
              color: Color(0xFF847B6F),
              fontSize: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFDDD4C5)),
            ),
            helperText: helper,
            helperMaxLines: 4,
            errorMaxLines: 4,
            errorText: _errors[key]?.join('\n'),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          validator: (v) => _validate(key, v!.trim(), max),
          onChanged: (_) => setState(() {
            _errors.remove(key);
          }),
        ),
      ],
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
    final names = _text('display_name')
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2);
    final initials = names.map((s) => s.characters.first).join().toUpperCase();
    final fallback = Center(
      child: key == 'avatar_url' && initials.isNotEmpty
          ? Text(
              initials,
              style: const TextStyle(
                fontFamily: 'Fraunces',
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: Color(0xFFB04B25),
              ),
            )
          : Icon(
              key == 'avatar_url'
                  ? Icons.person_outline
                  : Icons.landscape_outlined,
              color: const Color(0xFFB04B25),
              semanticLabel: 'Pratinjau $label tidak tersedia',
            ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          child: Container(
            width: key == 'avatar_url' ? 96 : double.infinity,
            height: 96,
            margin: const EdgeInsets.only(bottom: 12),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: key == 'avatar_url'
                  ? const Color(0xFFF7DCCD)
                  : const Color(0xFFF5F0E8),
              borderRadius: BorderRadius.circular(
                key == 'avatar_url' ? 999 : 14,
              ),
            ),
            child: canPreview
                ? Image.network(
                    url,
                    fit: BoxFit.cover,
                    semanticLabel: 'Pratinjau $label',
                    errorBuilder: (_, _, _) => fallback,
                  )
                : fallback,
          ),
        ),
        _field(key, '$label (URL)', 2048),
        if (_edit)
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

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: const Color(0xFFECE5D9)),
    ),
    child: Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: const Color(0xFFFBF8F3),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Profil',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        leadingWidth: 64,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF5F0E8),
            ),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.arrow_back, size: 22),
            onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      bottomNavigationBar:
          _loading || _staleForm || (_edit && _original == null)
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x231D1A15),
                    blurRadius: 32,
                    offset: Offset(0, -8),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1D1A16),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: _busy ? null : _save,
                        child: Text(_busy ? 'Menyimpan…' : 'Simpan profil'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _staleForm
          ? Center(child: Text(_error!))
          : _edit && _original == null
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
                        Text(
                          'Username: ${_original?.account.username ?? widget.session.account?.username ?? ''}',
                        ),
                        if (!_edit)
                          Container(
                            padding: const EdgeInsets.all(14),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBF2DC),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Satu langkah lagi',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF8A6416),
                                  ),
                                ),
                                Text(
                                  'Isi nama tampilan untuk menjadi Member. Field lain opsional.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF645C52),
                                    height: 1.42,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        _image('avatar_url', 'Foto profil', _removeAvatar),
                        const SizedBox(height: 16),
                        _card([
                          _field('display_name', 'Nama tampilan', 150),
                          _field('bio', 'Bio (opsional)', 500, lines: 3),
                          _field(
                            'city',
                            'Kota umum',
                            100,
                            helper: 'Tampil di etalase. Isi kota/area umum, bukan alamat rumah.',
                          ),
                        ]),
                        _card([
                          _image('cover_url', 'Foto sampul', _removeCover),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 24),
                            child: Text(
                              'Gunakan URL HTTPS eksternal, bukan upload. Host gambar dapat menerima alamat IP pengguna. Menghapus URL tidak menghapus file di layanan eksternal.',
                            ),
                          ),
                        ]),
                        _card([
                          const Text(
                            'Kontak penjual',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Hanya terlihat oleh member yang sudah login, bukan guest.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF847B6F),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Metode utama',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF645C52),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final entry in {
                                'instagram': 'Instagram',
                                'email': 'Email',
                                'other': 'Lainnya',
                              }.entries)
                                ChoiceChip(
                                  showCheckmark: false,
                                  selectedColor: const Color(0xFF1D1A16),
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: Color(0xFFDDD4C5),
                                  ),
                                  shape: const StadiumBorder(),
                                  labelStyle: TextStyle(
                                    color: _contact == entry.key
                                        ? Colors.white
                                        : const Color(0xFF1D1A16),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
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
                        ]),
                        if (_saveUncertain)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _load(preserveDraft: true),
                            child: const Text('Periksa data tersimpan'),
                          ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(_error!),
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
