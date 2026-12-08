import 'package:flutter/material.dart';

import '../core/api_session.dart';

/// Konfirmasi UI saja; belum mengirim permintaan penghapusan akun.
class AccountDeletionPage extends StatelessWidget {
  const AccountDeletionPage({super.key, required this.session});

  final ApiSession session;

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Penghapusan akun bersifat permanen dan tidak dapat dibatalkan.',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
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
                    decoration: const InputDecoration(
                      labelText: 'Username saat ini',
                    ),
                    autocorrect: false,
                    enableSuggestions: false,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Username dan kata sandi saat ini wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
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
                    onPressed: null,
                    child: const Text('Hapus akun secara permanen'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            ),
    ),
  );
}
