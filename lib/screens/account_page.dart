import 'package:flutter/material.dart';

import '../core/api_session.dart';
import 'akun_guest_view.dart';
import '../profiles/screens/profile_form_page.dart';

/// Integrasi autentikasi saja; bukan implementasi penuh profil Member.
class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.session,
    required this.onOpenJournal,
  });
  final ApiSession session;
  final VoidCallback onOpenJournal;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _loggingOut = false;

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
            child: ListView(
              padding: const EdgeInsets.all(20),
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
                Text(widget.session.account!.username),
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
                else
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => ProfileFormPage(
                          session: widget.session,
                          edit: true,
                        ),
                      ),
                    ),
                    child: const Text('Edit profil'),
                  ),
                FilledButton(
                  onPressed: _loggingOut ? null : _logout,
                  child: Text(_loggingOut ? 'Mengakhiri sesi…' : 'Keluar'),
                ),
              ],
            ),
          ),
  );
}
