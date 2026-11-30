import 'package:flutter/material.dart';

import 'listing_style.dart';

/// Gambar listing dari `image_url`. URL datang dari penjual, jadi gambar yang
/// gagal dimuat atau URL kosong selalu diganti placeholder, tidak pernah crash.
class ListingImage extends StatelessWidget {
  const ListingImage({super.key, required this.url, this.radius = 20});

  final String url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url.trim());
    final valid =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(
        color: ListingColors.surface,
        child: valid
            ? Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const _Placeholder(loading: true),
                errorBuilder: (_, _, _) => const _Placeholder(),
              )
            : const _Placeholder(),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.loading = false});

  final bool loading;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: Center(
      child: loading
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ListingColors.subtle,
              ),
            )
          : const Icon(
              Icons.checkroom_rounded,
              size: 36,
              color: ListingColors.subtle,
            ),
    ),
  );
}
