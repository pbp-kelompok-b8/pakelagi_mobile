import 'package:flutter/material.dart';

import '../models/listing.dart';
import '../utils/format.dart';
import 'listing_image.dart';
import 'listing_style.dart';

/// Kartu listing di grid katalog dan "Listing saya".
class ListingCard extends StatelessWidget {
  const ListingCard({
    super.key,
    required this.listing,
    required this.onTap,
    this.showStatus = false,
    this.favoriteButton,
  });

  final Listing listing;
  final VoidCallback onTap;

  /// Tampilkan label status di atas gambar (dipakai di "Listing saya").
  final bool showStatus;

  /// Tombol hati di pojok kanan atas gambar (modul Favorit), opsional.
  final Widget? favoriteButton;

  @override
  Widget build(BuildContext context) {
    final details = [
      listing.size,
      listing.condition,
    ].where((part) => part.isNotEmpty).join(' · ');
    return Semantics(
      button: true,
      label: '${listing.title}, ${formatRupiah(listing.price)}',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: ListingColors.brand.withValues(alpha: 0.12),
          highlightColor: ListingColors.brand.withValues(alpha: 0.06),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 0.8,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ListingImage(url: listing.imageUrl),
                    if (showStatus || !listing.isAvailable)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: ListingStatusBadge(
                          status: listing.status,
                          label: ListingChoices.statusLabel(listing.status),
                        ),
                      ),
                    if (favoriteButton != null)
                      Positioned(right: 8, top: 8, child: favoriteButton!),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatRupiah(listing.price),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.33,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      listing.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      listing.brand.isEmpty
                          ? details
                          : '${listing.brand} · $details',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: ListingColors.muted,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: ListingColors.subtle,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            listing.city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: ListingColors.subtle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tinggi tetap kartu untuk lebar tertentu, dipakai `SliverGrid`.
/// Bagian teks dikali skala teks perangkat supaya tidak overflow.
double listingCardExtent(double width, TextScaler scaler) =>
    width * 1.25 + scaler.scale(124);
