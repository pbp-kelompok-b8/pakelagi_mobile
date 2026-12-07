import 'package:flutter/material.dart';

/// Warna modul listing, sama dengan palet Beranda.
class ListingColors {
  const ListingColors._();

  static const ink = Color(0xFF1D1A16);
  static const brand = Color(0xFFB04B25);
  static const brandSoft = Color(0xFFFCEFE8);
  static const muted = Color(0xFF645C52);
  static const subtle = Color(0xFF847B6F);
  static const border = Color(0xFFDDD4C5);
  static const surface = Color(0xFFF5F0E8);
  static const green = Color(0xFF1F4535);
  static const greenSoft = Color(0xFFE6EFE9);
}

const listingTitleStyle = TextStyle(
  fontFamily: 'Fraunces',
  fontWeight: FontWeight.w600,
  fontSize: 26,
  letterSpacing: -0.4,
  color: ListingColors.ink,
);

/// Kotak pesan untuk keadaan kosong atau error, dengan tombol opsional.
class ListingMessage extends StatelessWidget {
  const ListingMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 40, color: ListingColors.subtle),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: ListingColors.muted, height: 1.45),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    ),
  );
}

/// Label status kecil (Dijual / Terjual / Disembunyikan).
class ListingStatusBadge extends StatelessWidget {
  const ListingStatusBadge({
    super.key,
    required this.status,
    required this.label,
  });

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      'Sold' => (ListingColors.surface, ListingColors.muted),
      'Hidden' => (const Color(0xFFF7E4E1), const Color(0xFF9A2E22)),
      _ => (ListingColors.greenSoft, ListingColors.green),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
