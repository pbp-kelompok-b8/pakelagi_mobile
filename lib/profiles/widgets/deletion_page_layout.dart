import 'package:flutter/material.dart';

/// Bahasa visual halaman Profil, tanpa mengatur aksi atau navigasi penghapusan.
class DeletionPageLayout extends StatelessWidget {
  const DeletionPageLayout({
    super.key,
    required this.title,
    required this.icon,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final IconData icon;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF1D1A16);
    const muted = Color(0xFF645C52);
    const border = Color(0xFFDDD4C5);
    const danger = Color(0xFFAB3C32);
    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          labelStyle: const TextStyle(color: muted, fontSize: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: ink, width: 1.5),
          ),
          errorMaxLines: 4,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: danger,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: muted,
            minimumSize: const Size(48, 48),
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFBF8F3),
        appBar: AppBar(
          backgroundColor: const Color(0xFFFBF8F3),
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          title: Text(
            title,
            style: const TextStyle(
              color: ink,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          leadingWidth: 72,
          leading: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: IconButton(
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFF5F0E8),
              ),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.arrow_back, size: 22, color: ink),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (constraints.maxHeight > 400 &&
                        MediaQuery.textScalerOf(context).scale(14) < 24)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF7E9E4),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Icon(icon, color: danger, size: 26),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                subtitle,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: const Color(0xFFECE5D9)),
                        ),
                        child: DefaultTextStyle.merge(
                          style: const TextStyle(
                            color: muted,
                            fontSize: 14,
                            height: 1.6,
                          ),
                          child: child,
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
}
