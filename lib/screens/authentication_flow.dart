import 'package:flutter/material.dart';

import '../core/api_session.dart';
import 'login_page.dart';
import 'register_page.dart';

/// Hanya tujuan lokal bertipe callback; tidak menavigasi ke URL `next` server.
Future<bool?> openAuthentication(
  BuildContext context,
  ApiSession session, {
  bool register = false,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute(
    builder: (_) => _AuthenticationFlow(session: session, register: register),
  ),
);

class _AuthenticationFlow extends StatefulWidget {
  const _AuthenticationFlow({required this.session, required this.register});
  final ApiSession session;
  final bool register;

  @override
  State<_AuthenticationFlow> createState() => _AuthenticationFlowState();
}

class _AuthenticationFlowState extends State<_AuthenticationFlow> {
  late bool _register = widget.register;

  void _complete() {
    if (widget.session.profileComplete) {
      Navigator.of(context).pop(true);
    } else {
      _onboard();
    }
  }

  Future<void> _onboard() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileOnboardingNotice()),
    );
    if (!mounted) return;
    Navigator.of(context)
        .pop(widget.session.isLoggedIn && widget.session.profileComplete);
  }

  @override
  Widget build(BuildContext context) => _register
      ? RegisterPage(
          session: widget.session,
          onRegistered: _complete,
          onLogin: () => setState(() => _register = false),
        )
      : LoginPage(
          session: widget.session,
          onLoggedIn: _complete,
          onRegister: () => setState(() => _register = true),
        );
}

/// Penghubung sampai form profil tersedia; tidak memberikan akses Member.
class ProfileOnboardingNotice extends StatelessWidget {
  const ProfileOnboardingNotice({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lengkapi profil')),
    body: const Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'Kamu sudah masuk. Lengkapi nama tampilan untuk menjadi Member. Form profil belum tersedia; kamu tetap masuk jika meninggalkan halaman ini.',
      ),
    ),
  );
}
