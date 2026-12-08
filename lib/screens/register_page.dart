import 'package:flutter/material.dart';

import '../core/api_session.dart';

const _ink = Color(0xFF1D1A16);
const _brand = Color(0xFFB04B25);
const _secondary = Color(0xFF645C52);
const _subtle = Color(0xFFF5F0E8);

/// Form Guest; pemanggil menentukan tujuan onboarding dan Masuk.
class RegisterPage extends StatefulWidget {
  const RegisterPage({
    super.key,
    required this.session,
    required this.onRegistered,
    required this.onLogin,
  });

  final ApiSession session;
  final VoidCallback onRegistered;
  final VoidCallback onLogin;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  bool _obscurePassword = true;
  ApiException? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _clearError(String field) {
    if (_error == null) return;
    final fields = Map<String, List<String>>.from(_error!.fieldErrors)
      ..remove(field);
    setState(
      () => _error = ApiException(
        'Periksa kembali data yang dikirim.',
        fieldErrors: fields,
      ),
    );
  }

  Future<void> _submit() async {
    if (_busy || widget.session.isLoggedIn || !_form.currentState!.validate()) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.register(
        _username.text.trim(),
        _password.text,
        _confirmation.text,
      );
      if (!mounted) return;
      _password.clear();
      _confirmation.clear();
      widget.onRegistered();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      // Label visual berada di luar kotak; hint menjaga nama input bagi autofill.
      hintText: label == 'Username' ? 'Username kamu' : null,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      prefixIcon: Icon(icon, size: 20, color: const Color(0xFF847B6F)),
      prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 52),
      suffixIcon: suffix,
      enabledBorder: border(const Color(0xFFDDD4C5)),
      disabledBorder: border(const Color(0xFFDDD4C5)),
      focusedBorder: border(_brand, 1.5),
      errorBorder: border(Theme.of(context).colorScheme.error),
      focusedErrorBorder: border(Theme.of(context).colorScheme.error, 1.5),
      errorMaxLines: 4,
    );
  }

  Widget _field({
    required String label,
    required Widget input,
    String? helper,
  }) => Column(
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
      Semantics(label: label, child: input),
      if (helper != null) ...[
        const SizedBox(height: 8),
        Text(
          helper,
          style: const TextStyle(
            color: Color(0xFF847B6F),
            fontSize: 12,
            height: 1.42,
          ),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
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
                            backgroundColor: _subtle,
                            foregroundColor: _ink,
                          ),
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.close_rounded, size: 22),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: widget.session,
                    builder: (_, _) => widget.session.isLoggedIn && !_busy
                        ? const Center(child: Text('Kamu sudah masuk.'))
                        : LayoutBuilder(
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(text: 'Mulai pakai '),
                                              TextSpan(
                                                text: 'lagi',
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
                                            color: _ink,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w600,
                                            height: 1.19,
                                            letterSpacing: -0.48,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Buat akun gratis. Setelah itu, lengkapi nama tampilan agar jadi member.',
                                          style: TextStyle(
                                            color: _secondary,
                                            fontSize: 14,
                                            height: 1.5,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        _field(
                                          label: 'Username',
                                          helper: 'Huruf, angka, dan @/./+/-/_ saja.',
                                          input: TextFormField(
                                            controller: _username,
                                            enabled: !_busy,
                                            style: const TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 16,
                                              color: _ink,
                                            ),
                                            onChanged: (_) =>
                                                _clearError('username'),
                                            decoration:
                                                _decoration(
                                                  'Username',
                                                  Icons.person_outline_rounded,
                                                ).copyWith(
                                                  errorText: _error?.fieldError(
                                                    'username',
                                                  ),
                                                ),
                                            autofillHints: const [
                                              AutofillHints.newUsername,
                                            ],
                                            textInputAction:
                                                TextInputAction.next,
                                            validator: (v) =>
                                                (v ?? '').trim().isEmpty
                                                ? 'Username wajib diisi.'
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        _field(
                                          label: 'Kata sandi',
                                          input: TextFormField(
                                            controller: _password,
                                            obscureText: _obscurePassword,
                                            autocorrect: false,
                                            enableSuggestions: false,
                                            autofillHints: const [
                                              AutofillHints.newPassword,
                                            ],
                                            textInputAction:
                                                TextInputAction.next,
                                            enabled: !_busy,
                                            style: const TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 16,
                                              color: _ink,
                                            ),
                                            onChanged: (_) =>
                                                _clearError('password'),
                                            decoration:
                                                _decoration(
                                                  'Kata sandi',
                                                  Icons.lock_outline_rounded,
                                                  suffix: IconButton(
                                                    tooltip: _obscurePassword
                                                        ? 'Tampilkan kata sandi'
                                                        : 'Sembunyikan kata sandi',
                                                    onPressed: _busy
                                                        ? null
                                                        : () => setState(
                                                            () => _obscurePassword =
                                                                !_obscurePassword,
                                                          ),
                                                    icon: Icon(
                                                      _obscurePassword
                                                          ? Icons
                                                                .visibility_outlined
                                                          : Icons
                                                                .visibility_off_outlined,
                                                      size: 18,
                                                      color: _secondary,
                                                    ),
                                                  ),
                                                ).copyWith(
                                                  errorText: _error?.fieldError(
                                                    'password',
                                                  ),
                                                ),
                                            validator: (v) => (v ?? '').isEmpty
                                                ? 'Kata sandi wajib diisi.'
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        _field(
                                          label: 'Ulangi kata sandi',
                                          input: TextFormField(
                                            controller: _confirmation,
                                            obscureText: true,
                                            autocorrect: false,
                                            enableSuggestions: false,
                                            autofillHints: const [
                                              AutofillHints.newPassword,
                                            ],
                                            textInputAction:
                                                TextInputAction.done,
                                            onFieldSubmitted: (_) => _submit(),
                                            enabled: !_busy,
                                            style: const TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 16,
                                              color: _ink,
                                            ),
                                            onChanged: (_) => _clearError(
                                              'password_confirmation',
                                            ),
                                            decoration:
                                                _decoration(
                                                  'Ulangi kata sandi',
                                                  Icons.lock_outline_rounded,
                                                ).copyWith(
                                                  errorText: _error?.fieldError(
                                                    'password_confirmation',
                                                  ),
                                                ),
                                            validator: (v) => (v ?? '').isEmpty
                                                ? 'Ulangi kata sandi.'
                                                : v != _password.text
                                                ? 'Konfirmasi kata sandi belum cocok.'
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _subtle,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          child: const Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Icon(
                                                Icons.info_outline_rounded,
                                                size: 18,
                                                color: _secondary,
                                              ),
                                              SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  'Email akun bersifat privat dan tidak otomatis menjadi kontak penjual.',
                                                  style: TextStyle(
                                                    color: _secondary,
                                                    fontSize: 12,
                                                    height: 1.42,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        const Spacer(),
                                        if (_error != null) ...[
                                          Semantics(
                                            liveRegion: true,
                                            child: Text(
                                              _error!.message,
                                              style: TextStyle(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .error,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                        ],
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: _ink,
                                            foregroundColor: Colors.white,
                                            minimumSize: const Size.fromHeight(
                                              52,
                                            ),
                                            shape: const StadiumBorder(),
                                            textStyle: const TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              height: 1.33,
                                            ),
                                          ),
                                          onPressed: _busy ? null : _submit,
                                          child: _busy
                                              ? const SizedBox.square(
                                                  dimension: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                      ),
                                                )
                                              : const Text('Buat akun'),
                                        ),
                                        const SizedBox(height: 14),
                                        Wrap(
                                          alignment: WrapAlignment.center,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 4,
                                          children: [
                                            const Text(
                                              'Sudah punya akun?',
                                              style: TextStyle(
                                                color: _secondary,
                                                fontSize: 14,
                                                height: 1.5,
                                              ),
                                            ),
                                            TextButton(
                                              style: TextButton.styleFrom(
                                                foregroundColor: _brand,
                                                textStyle: const TextStyle(
                                                  fontFamily:
                                                      'Plus Jakarta Sans',
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.38,
                                                ),
                                              ),
                                              onPressed: _busy
                                                  ? null
                                                  : widget.onLogin,
                                              child: const Text('Masuk'),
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
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
