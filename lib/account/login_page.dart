import 'package:flutter/material.dart';

import '../core/api_session.dart';

const _ink = Color(0xFF1D1A16);
const _brand = Color(0xFFB04B25);
const _secondary = Color(0xFF645C52);

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.session,
    required this.onLoggedIn,
    required this.onRegister,
  });

  final ApiSession session;
  final VoidCallback onLoggedIn;
  final VoidCallback onRegister;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.login(_username.text.trim(), _password.text);
      if (!mounted) return;
      _password.clear();
      widget.onLoggedIn();
    } on ApiException catch (error) {
      if (!mounted) return;
      _password.clear();
      setState(
        () => _error = error.statusCode == 401
            ? 'Username atau kata sandi belum cocok. Coba lagi.'
            : error.message,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool password = false,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _secondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            height: 1.42,
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            enabled: !_busy,
            obscureText: password && _obscure,
            autocorrect: false,
            enableSuggestions: !password,
            autofillHints: [
              password ? AutofillHints.password : AutofillHints.username,
            ],
            textInputAction: password
                ? TextInputAction.done
                : TextInputAction.next,
            onFieldSubmitted: password ? (_) => _submit() : null,
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 16,
              color: _ink,
            ),
            validator: (v) =>
                (password ? (v ?? '').isEmpty : (v ?? '').trim().isEmpty)
                ? '$label wajib diisi.'
                : null,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              prefixIcon: Icon(
                password
                    ? Icons.lock_outline_rounded
                    : Icons.person_outline_rounded,
                size: 20,
                color: _secondary,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 46,
                minHeight: 52,
              ),
              suffixIcon: password
                  ? IconButton(
                      tooltip: _obscure
                          ? 'Tampilkan kata sandi'
                          : 'Sembunyikan kata sandi',
                      onPressed: _busy
                          ? null
                          : () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                        color: _secondary,
                      ),
                    )
                  : null,
              enabledBorder: border(const Color(0xFFDDD4C5)),
              disabledBorder: border(const Color(0xFFDDD4C5)),
              focusedBorder: border(_brand, 1.5),
              errorBorder: border(Theme.of(context).colorScheme.error),
              focusedErrorBorder: border(
                Theme.of(context).colorScheme.error,
                1.5,
              ),
              errorMaxLines: 3,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: const Color(0xFFFBF8F3),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: DefaultTextStyle.merge(
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                color: _ink,
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 56,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 20, right: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: 'pakelagi'),
                                TextSpan(
                                  text: '.',
                                  style: TextStyle(color: _brand),
                                ),
                              ],
                            ),
                            style: TextStyle(
                              fontFamily: 'Fraunces',
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              height: 1.17,
                              letterSpacing: -0.48,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tutup',
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFF5F0E8),
                              foregroundColor: _ink,
                            ),
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.close_rounded, size: 22),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (constraints.maxHeight - 40).clamp(
                              0,
                              double.infinity,
                            ),
                          ),
                          child: IntrinsicHeight(
                            child: Form(
                              key: _form,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(text: 'Selamat datang '),
                                        TextSpan(
                                          text: 'kembali',
                                          style: TextStyle(
                                            color: _brand,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                        TextSpan(text: '.'),
                                      ],
                                    ),
                                    style: TextStyle(
                                      fontFamily: 'Fraunces',
                                      fontSize: 32,
                                      fontWeight: FontWeight.w600,
                                      height: 1.19,
                                      letterSpacing: -0.48,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Masuk untuk menyimpan favorit, melihat kontak penjual, dan memasang iklan.',
                                    style: TextStyle(
                                      color: _secondary,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  _field('Username', _username),
                                  const SizedBox(height: 14),
                                  _field(
                                    'Kata sandi',
                                    _password,
                                    password: true,
                                  ),
                                  if (_error != null) ...[
                                    const SizedBox(height: 8),
                                    Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        _error!,
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                          fontSize: 12,
                                          height: 1.42,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 24),
                                  const Spacer(),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _ink,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(52),
                                      shape: const StadiumBorder(),
                                      textStyle: const TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: _busy ? null : _submit,
                                    child: _busy
                                        ? const SizedBox.square(
                                            dimension: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text('Masuk'),
                                  ),
                                  const SizedBox(height: 14),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 4,
                                    children: [
                                      const Text(
                                        'Belum punya akun?',
                                        style: TextStyle(
                                          color: _secondary,
                                          fontSize: 14,
                                        ),
                                      ),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor: _brand,
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : widget.onRegister,
                                        child: const Text('Daftar'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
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
