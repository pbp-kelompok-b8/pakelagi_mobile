import 'package:flutter/material.dart';

import '../core/api_session.dart';
import '../profiles/services/account_deletion_recovery.dart';
import 'akun_guest_view.dart';

/// Konfirmasi destruktif memakai token sesi API bersama.
class AccountDeletionPage extends StatefulWidget {
  const AccountDeletionPage({super.key, required this.session, this.adapter});
  final ApiSession session;
  final AccountDeletionAdapter? adapter;
  @override
  State<AccountDeletionPage> createState() => _AccountDeletionPageState();
}

class _AccountDeletionPageState extends State<AccountDeletionPage> {
  ApiSession get session => widget.session;
  late final AccountDeletionAdapter _adapter;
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
    _adapter = widget.adapter ?? TokenAccountDeletionAdapter(session);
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
        !_form.currentState!.validate()) {
      return;
    }
    setState(() => _busy = true);
    final result = await AccountDeletionRecovery(
      session: session,
      adapter: _adapter,
    ).submit(_username.text, _password.text);
    if (!mounted) return;
    _username.clear();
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
    if (_adapterRevision != session.authenticationRevision &&
        session.isLoggedIn) {
      Navigator.of(context).pop();
      return;
    }
    if (session.isLoggedIn) {
      AccountDeletionRecovery(
        session: session,
        adapter: _adapter,
      ).clearForLogin();
    }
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
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_message ?? 'Silakan masuk terlebih dahulu.'),
                  if (_uncertain)
                    TextButton(
                      onPressed: _recover,
                      child: const Text('Masuk kembali'),
                    ),
                ],
              ),
            )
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
                      'Ini berbeda dari hapus data profil. Akun, email, profil, token login, '
                      'listing, favorit terkait, dan guide yang Anda tulis dihapus permanen. '
                      'Username dapat dipakai kembali oleh akun baru.',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Retensi anonim report dan catatan moderator belum terintegrasi; '
                      'jangan mengandalkan laporan tetap tersedia setelah penghapusan. '
                      'Penghapusan file media eksternal tidak dijamin.',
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

                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed:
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
