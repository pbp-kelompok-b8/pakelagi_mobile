import 'package:flutter/material.dart';

import '../core/api_session.dart';
import '../profiles/services/account_deletion_recovery.dart';
import 'akun_guest_view.dart';

/// Tetap nonaktif tanpa adapter sesi Django yang sah.
class AccountDeletionPage extends StatefulWidget {
  const AccountDeletionPage({super.key, required this.session, this.adapter});
  final ApiSession session;
  final AccountDeletionAdapter? adapter;
  @override
  State<AccountDeletionPage> createState() => _AccountDeletionPageState();
}

class _AccountDeletionPageState extends State<AccountDeletionPage> {
  ApiSession get session => widget.session;
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _uncertain = false;
  String? _message;
  late int _revision;
  late final int _adapterRevision;

  @override
  void initState() {
    super.initState();
    _revision = session.authenticationRevision;
    _adapterRevision = _revision;
    session.addListener(_changed);
  }

  void _changed() {
    if (_revision == session.authenticationRevision) return;
    _revision = session.authenticationRevision;
    _username.clear();
    _password.clear();
  }

  @override
  void dispose() {
    session.removeListener(_changed);
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_adapterRevision != session.authenticationRevision ||
        _busy ||
        _uncertain ||
        widget.adapter == null ||
        !_form.currentState!.validate()) {
      return;
    }
    setState(() => _busy = true);
    final result = await AccountDeletionRecovery(
      session: session,
      adapter: widget.adapter!,
    ).submit(_username.text, _password.text);
    if (!mounted) return;
    _password.clear();
    if (result == DeletionOutcome.deleted ||
        result == DeletionOutcome.expired) {
      Navigator.of(context).pop(result);
      return;
    }
    setState(() {
      _busy = false;
      _uncertain =
          result == DeletionOutcome.uncertain ||
          result == DeletionOutcome.stale;
      _message = _uncertain
          ? 'Belum dapat memastikan penghapusan akun berhasil. Jangan mengulang penghapusan. Silakan masuk kembali untuk memeriksa akses akun.'
          : 'Konfirmasi ditolak atau percobaan dibatasi. Periksa username dan kata sandi, izin akun, atau tunggu sebelum mencoba lagi.';
    });
  }

  void _recover() {
    // Jangan hapus sesi pengganti dari layar yang sudah kedaluwarsa.
    if (_adapterRevision != session.authenticationRevision) {
      Navigator.of(context).pop();
      return;
    }
    AccountDeletionRecovery(
      session: session,
      adapter: widget.adapter!,
    ).clearForLogin();
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Masuk kembali')),
          body: AkunGuestView(session: session, onOpenJournal: () {}),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hapus akun')),
    body: ListenableBuilder(
      listenable: session,
      builder: (context, _) => !session.isLoggedIn
          ? const Center(child: Text('Silakan masuk terlebih dahulu.'))
          : SingleChildScrollView(
              key: ValueKey(session.authenticationRevision),
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Penghapusan akun bersifat permanen dan tidak dapat dibatalkan.',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Ini berbeda dari hapus data profil. API akun saat ini menjamin '
                      'penghapusan akun dan profil terkait serta pencabutan sesi aktif.',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Penghapusan listing, favorit, dan guide serta anonimisasi report '
                      'belum terintegrasi. Penghapusan file media eksternal tidak dijamin.',
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _username,
                      enabled: !_busy,
                      decoration: const InputDecoration(
                        labelText: 'Username saat ini',
                      ),
                      autocorrect: false,
                      enableSuggestions: false,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Username dan kata sandi saat ini wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
                      decoration: const InputDecoration(
                        labelText: 'Kata sandi saat ini',
                      ),
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: (value) => value == null || value.isEmpty
                          ? 'Username dan kata sandi saat ini wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 24),
                    if (widget.adapter == null)
                      const Text(
                        'Penghapusan akun belum tersedia di aplikasi mobile. '
                        'Tombol konfirmasi dinonaktifkan sampai integrasi API tersedia. '
                        'Data yang diisi tidak dikirim.',
                      ),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed:
                          widget.adapter == null ||
                              _busy ||
                              _uncertain ||
                              _adapterRevision != session.authenticationRevision
                          ? null
                          : _submit,
                      child: const Text('Hapus akun secara permanen'),
                    ),
                    if (_busy) const LinearProgressIndicator(),
                    if (_message != null) Text(_message!),
                    if (_uncertain)
                      TextButton(
                        onPressed: _recover,
                        child: const Text('Masuk kembali'),
                      ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ],
                ),
              ),
            ),
    ),
  );
}
