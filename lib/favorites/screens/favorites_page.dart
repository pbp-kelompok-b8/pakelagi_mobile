import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/screens/listing_detail_page.dart';
import '../../listings/services/listing_service.dart';
import '../../listings/utils/format.dart';
import '../../listings/widgets/listing_image.dart';
import '../../screens/member_gate.dart';
import '../../listings/widgets/listing_style.dart';
import '../favorites_store.dart';
import '../models/favorite.dart';
import '../widgets/favorite_note_sheet.dart';

/// Tab daftar favorit. Listing `Hidden` tidak pernah dikirim backend.
enum FavoriteTab {
  semua('Semua'),
  tersedia('Tersedia'),
  terjual('Terjual');

  const FavoriteTab(this.label);

  final String label;

  bool matches(Favorite favorite) => switch (this) {
    FavoriteTab.semua => true,
    FavoriteTab.tersedia => favorite.listing.isAvailable,
    FavoriteTab.terjual => favorite.listing.isSold,
  };
}

/// Halaman "Favorit saya" (Figma 08). Data dari `GET /api/v1/favorites/`;
/// semua halaman dimuat lalu difilter per tab di aplikasi.
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key, required this.listingService, this.store});

  /// Untuk membuka detail listing dari kartu favorit.
  final ListingService listingService;

  /// Default: store milik sesi [listingService].
  final FavoritesStore? store;

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  late final FavoritesStore _store =
      widget.store ?? FavoritesStore.of(widget.listingService.session);
  ApiSession get _session => _store.session;
  FavoriteTab _tab = FavoriteTab.semua;
  bool _wasMember = false;

  bool get _isMember => _session.isLoggedIn && _session.profileComplete;

  @override
  void initState() {
    super.initState();
    _wasMember = _isMember;
    _session.addListener(_onSessionChanged);
    // Selalu muat ulang saat dibuka supaya favorit dari situs web ikut tampil.
    if (_wasMember) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isMember) _store.refresh();
      });
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  /// Setelah masuk dari halaman ini, langsung muat favoritnya.
  void _onSessionChanged() {
    final member = _isMember;
    if (member && !_wasMember) _store.refresh();
    _wasMember = member;
  }

  Future<void> _refresh() async {
    await _store.refresh();
    final error = _store.error;
    if (error != null && _store.loaded && mounted) _toast(error.message);
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _editNote(Favorite favorite) async {
    final result = await showFavoriteNoteSheet(
      context,
      store: _store,
      favorite: favorite,
    );
    if (!mounted || result == null) return;
    _toast(
      result == FavoriteNoteResult.saved
          ? 'Catatan disimpan'
          : 'Dihapus dari favorit.',
    );
  }

  Future<void> _remove(Favorite favorite) async {
    if (!await confirmRemoveFavorite(context, favorite) || !mounted) return;
    try {
      await _store.remove(favorite);
      if (mounted) _toast('Dihapus dari favorit.');
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _openListing(Favorite favorite) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ListingDetailPage(
          listingId: favorite.listing.id,
          service: widget.listingService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Favorit saya',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          ListenableBuilder(
            listenable: _session,
            builder: (context, _) => _isMember
                ? PopupMenuButton<String>(
                    tooltip: 'Menu favorit',
                    icon: const Icon(Icons.more_horiz_rounded),
                    onSelected: (_) => _refresh(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'refresh',
                        child: Text('Muat ulang'),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListenableBuilder(
            listenable: Listenable.merge([_session, _store]),
            builder: (context, _) {
              if (!_session.isLoggedIn) return _guestGate();
              if (!_session.profileComplete) return _profileGate();
              return _content();
            },
          ),
        ),
      ),
    );
  }

  Widget _guestGate() => ListView(
    children: [
      ListingMessage(
        icon: Icons.favorite_border_rounded,
        title: 'Masuk untuk melihat favorit',
        message:
            'Simpan listing yang kamu incar, lalu lihat lagi kapan saja dari '
            'aplikasi maupun situs web Pakelagi.',
        actionLabel: 'Masuk',
        onAction: () => ensureMemberAccess(context, _session),
      ),
    ],
  );

  Widget _profileGate() => ListView(
    children: [
      ListingMessage(
        icon: Icons.badge_outlined,
        title: 'Lengkapi profil dulu',
        message: 'Isi nama tampilan di profilmu sebelum memakai favorit.',
        actionLabel: 'Lengkapi profil',
        onAction: () => ensureMemberAccess(context, _session),
      ),
    ],
  );

  Widget _content() {
    final items = _store.items;
    final counts = {
      for (final tab in FavoriteTab.values)
        tab: items.where(tab.matches).length,
    };
    final visible = items.where(_tab.matches).toList();

    final Widget list;
    if (!_store.loaded && _store.error == null) {
      list = const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (!_store.loaded) {
      list = SliverToBoxAdapter(
        child: ListingMessage(
          icon: Icons.wifi_off_rounded,
          title: 'Favorit gagal dimuat',
          message: _store.error!.message,
          actionLabel: 'Coba lagi',
          onAction: _store.isLoading ? null : _refresh,
        ),
      );
    } else if (visible.isEmpty) {
      list = SliverToBoxAdapter(child: _empty());
    } else {
      list = SliverList.separated(
        itemCount: visible.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          indent: 20,
          endIndent: 20,
          color: Color(0xFFEDE6DA),
        ),
        itemBuilder: (context, index) {
          final favorite = visible[index];
          return _FavoriteTile(
            key: ValueKey(favorite.id),
            favorite: favorite,
            onTap: () => _openListing(favorite),
            onEditNote: () => _editNote(favorite),
            onRemove: () => _remove(favorite),
          );
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: _PrivacyNote()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: _TabSwitcher(
                selected: _tab,
                counts: counts,
                onSelected: (tab) => setState(() => _tab = tab),
              ),
            ),
          ),
          list,
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  Widget _empty() => switch (_tab) {
    FavoriteTab.semua => const ListingMessage(
      icon: Icons.favorite_border_rounded,
      title: 'Belum ada favorit',
      message:
          'Ketuk ikon hati di kartu atau detail listing untuk menyimpannya '
          'di sini.',
    ),
    FavoriteTab.tersedia => const ListingMessage(
      icon: Icons.storefront_outlined,
      title: 'Tidak ada yang masih dijual',
      message: 'Favorit yang masih tersedia akan tampil di tab ini.',
    ),
    FavoriteTab.terjual => const ListingMessage(
      icon: Icons.sell_outlined,
      title: 'Belum ada yang terjual',
      message:
          'Listing favorit yang sudah laku tetap tersimpan di sini bersama '
          'catatanmu.',
    ),
  };
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: Row(
      children: [
        Icon(Icons.lock_outline_rounded, size: 15, color: ListingColors.subtle),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Privat — hanya kamu yang melihat daftar & catatan ini.',
            style: TextStyle(fontSize: 12, color: ListingColors.subtle),
          ),
        ),
      ],
    ),
  );
}

/// Segmented control "Semua · n / Tersedia · n / Terjual · n".
class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final FavoriteTab selected;
  final Map<FavoriteTab, int> counts;
  final ValueChanged<FavoriteTab> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0xFFEDE6DA),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      children: [
        for (final tab in FavoriteTab.values)
          Expanded(
            child: Semantics(
              selected: tab == selected,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(tab),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: tab == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${tab.label} · ${counts[tab] ?? 0}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: tab == selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: tab == selected
                          ? ListingColors.ink
                          : ListingColors.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

enum _TileAction { note, view, remove }

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({
    super.key,
    required this.favorite,
    required this.onTap,
    required this.onEditNote,
    required this.onRemove,
  });

  final Favorite favorite;
  final VoidCallback onTap;
  final VoidCallback onEditNote;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final listing = favorite.listing;
    final faded = !listing.isAvailable;
    final textColor = faded ? ListingColors.subtle : ListingColors.ink;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 80,
              height: 100,
              child: Opacity(
                opacity: faded ? 0.7 : 1,
                child: ListingImage(url: listing.imageUrl, radius: 14),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatRupiah(listing.price),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                      _StatusPill(listing: listing),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: textColor),
                  ),
                  if (listing.details.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      listing.details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: ListingColors.muted,
                      ),
                    ),
                  ],
                  if (favorite.hasNote) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBF1D9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        favorite.note,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<_TileAction>(
              tooltip: 'Aksi favorit',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (action) => switch (action) {
                _TileAction.note => onEditNote(),
                _TileAction.view => onTap(),
                _TileAction.remove => onRemove(),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _TileAction.note,
                  child: Text(
                    favorite.hasNote ? 'Ubah catatan' : 'Tambah catatan',
                  ),
                ),
                const PopupMenuItem(
                  value: _TileAction.view,
                  child: Text('Lihat listing'),
                ),
                const PopupMenuItem(
                  value: _TileAction.remove,
                  child: Text(
                    'Hapus dari favorit',
                    style: TextStyle(color: Color(0xFF9A2E22)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.listing});

  final FavoriteListing listing;

  @override
  Widget build(BuildContext context) {
    final sold = listing.isSold;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: sold ? ListingColors.ink : ListingColors.greenSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        sold ? 'Terjual' : (listing.isAvailable ? 'Tersedia' : listing.status),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: sold ? Colors.white : ListingColors.green,
        ),
      ),
    );
  }
}
