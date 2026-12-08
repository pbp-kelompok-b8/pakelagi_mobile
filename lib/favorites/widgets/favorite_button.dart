import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../profiles/screens/profile_form_page.dart';
import '../../listings/widgets/listing_login_sheet.dart';
import '../../listings/widgets/listing_style.dart';
import '../favorites_store.dart';

/// Pastikan pengguna boleh memakai favorit: guest diminta masuk dulu, akun
/// tanpa profil lengkap diberi tahu. Mengembalikan `true` kalau boleh lanjut.
Future<bool> ensureFavoriteAccess(
  BuildContext context,
  ApiSession session,
) async {
  if (!session.isLoggedIn) {
    final ready = await showListingLoginSheet(context, session);
    if (!context.mounted || ready != true || !session.isLoggedIn) return false;
  }
  if (!session.profileComplete) {
    if (!context.mounted) return false;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ProfileFormPage(session: session)),
    );
    return context.mounted && session.isLoggedIn && session.profileComplete;
  }
  return true;
}

/// Simpan atau hapus favorit untuk [listingId], lalu tampilkan hasilnya.
Future<void> toggleFavorite(
  BuildContext context,
  ApiSession session,
  int listingId, {
  bool initial = false,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (!await ensureFavoriteAccess(context, session)) return;
  try {
    final saved = await FavoritesStore.of(session)
        .toggle(listingId, fallback: initial);
    _toast(messenger, saved ? 'Disimpan ke favorit.' : 'Dihapus dari favorit.');
  } on ApiException catch (e) {
    _toast(messenger, e.message);
  }
}

void _toast(ScaffoldMessengerState? messenger, String message) {
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

/// Tombol hati bulat putih untuk kartu dan detail listing.
///
/// [initial] adalah `is_favorited` dari API listing, dipakai sampai daftar
/// favorit dimuat. Guest selalu melihat hati kosong.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.session,
    required this.listingId,
    this.initial = false,
    this.dimension = 34,
    this.iconSize = 18,
  });

  final ApiSession session;
  final int listingId;
  final bool initial;
  final double dimension;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final store = FavoritesStore.of(session);
    return ListenableBuilder(
      listenable: Listenable.merge([store, session]),
      builder: (context, _) {
        final saved =
            session.isLoggedIn &&
            store.isFavorited(listingId, fallback: initial);
        final busy = store.isBusy(listingId);
        return SizedBox.square(
          dimension: dimension,
          child: IconButton(
            tooltip: saved ? 'Hapus dari favorit' : 'Simpan ke favorit',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              disabledBackgroundColor: Colors.white,
              padding: EdgeInsets.zero,
            ),
            onPressed: busy
                ? null
                : () => toggleFavorite(
                    context,
                    session,
                    listingId,
                    initial: initial,
                  ),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(saved),
                size: iconSize,
                color: saved ? ListingColors.brand : ListingColors.ink,
              ),
            ),
          ),
        );
      },
    );
  }
}
