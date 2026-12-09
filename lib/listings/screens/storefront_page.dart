import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../favorites/widgets/favorite_button.dart';
import '../../profiles/screens/public_profile_page.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';
import '../services/listing_service.dart';
import '../widgets/listing_card.dart';
import '../widgets/listing_style.dart';
import 'listing_detail_page.dart';

/// Etalase publik seorang penjual: tab Dijual/Terjual dari
/// `GET /api/v1/listings/sellers/<id>/`. Listing Hidden tidak pernah tampil,
/// dan kontak penjual dibuka lewat profil publik (aturan akses modul Profil).
class StorefrontPage extends StatefulWidget {
  const StorefrontPage({
    super.key,
    required this.service,
    required this.sellerId,
    this.sellerName,
  });

  final ListingService service;
  final int sellerId;

  /// Nama sementara sebelum data dari server tiba (misalnya dari detail listing).
  final String? sellerName;

  @override
  State<StorefrontPage> createState() => _StorefrontPageState();
}

class _StorefrontPageState extends State<StorefrontPage> {
  final _scroll = ScrollController();

  String _tab = 'dijual';
  ListingSort _sort = ListingSort.terbaru;
  Storefront? _store;
  final List<Listing> _items = [];
  int _page = 0;
  bool _hasNext = false;
  bool _loading = false;
  ApiException? _error;
  ApiException? _moreError;

  // Respons lama (tab/urutan sebelumnya) dibuang supaya tidak menimpa yang baru.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 600) _loadMore();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _moreError = null;
    });
    try {
      final store = await widget.service.fetchStorefront(
        widget.sellerId,
        tab: _tab,
        sort: _sort,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _store = store;
        _items
          ..clear()
          ..addAll(store.page.results);
        _page = 1;
        _hasNext = store.page.hasNext;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasNext || _moreError != null) return;
    final generation = _generation;
    setState(() => _loading = true);
    try {
      final store = await widget.service.fetchStorefront(
        widget.sellerId,
        tab: _tab,
        sort: _sort,
        page: _page + 1,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        final shown = {for (final item in _items) item.id};
        _items.addAll(store.page.results.where((i) => !shown.contains(i.id)));
        _page += 1;
        _hasNext = store.page.hasNext;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _moreError = e;
        _loading = false;
      });
    }
  }

  void _selectTab(String tab) {
    if (tab == _tab) return;
    _tab = tab;
    _reload();
  }

  void _selectSort(ListingSort sort) {
    if (sort == _sort) return;
    _sort = sort;
    _reload();
  }

  Future<void> _openDetail(Listing listing) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailPage(listingId: listing.id, service: widget.service),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PublicProfilePage(
          session: widget.service.session,
          userId: widget.sellerId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _store?.sellerName ?? widget.sellerName ?? 'Etalase';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Etalase $name',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
        actions: [
          PopupMenuButton<ListingSort>(
            tooltip: 'Urutkan',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: _selectSort,
            itemBuilder: (_) => [
              for (final sort in ListingSort.values)
                PopupMenuItem(value: sort, child: Text(sort.label)),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: _reload,
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (_store != null) SliverToBoxAdapter(child: _header()),
                  ..._results(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final store = _store!;
    final initial = store.sellerName.trim().isEmpty
        ? '?'
        : store.sellerName.trim()[0].toUpperCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: ListingColors.brandSoft,
                foregroundColor: ListingColors.brand,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.sellerName,
                      style: listingTitleStyle.copyWith(fontSize: 22),
                    ),
                    if (store.sellerCity.isNotEmpty)
                      Text(
                        store.sellerCity,
                        style: const TextStyle(color: ListingColors.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _openProfile,
            icon: const Icon(Icons.person_outline_rounded, size: 18),
            label: const Text('Lihat profil & kontak'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _tabChip('dijual', 'Dijual (${store.availableCount})'),
              _tabChip('terjual', 'Terjual (${store.soldCount})'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabChip(String value, String label) {
    final selected = _tab == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: ListingColors.ink,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : ListingColors.ink,
      ),
      side: BorderSide(
        color: selected ? ListingColors.ink : ListingColors.border,
      ),
      shape: const StadiumBorder(),
      onSelected: (_) => _selectTab(value),
    );
  }

  List<Widget> _results() {
    if (_items.isEmpty) {
      final Widget child;
      if (_loading) {
        child = const Padding(
          padding: EdgeInsets.only(top: 60),
          child: Center(child: CircularProgressIndicator()),
        );
      } else if (_error != null) {
        final missing = _error!.statusCode == 404;
        child = ListingMessage(
          icon: missing ? Icons.storefront_outlined : Icons.wifi_off_rounded,
          title: missing ? 'Etalase tidak ditemukan' : 'Etalase gagal dimuat',
          message: missing
              ? 'Penjual ini belum melengkapi profilnya.'
              : _error!.message,
          actionLabel: missing ? null : 'Coba lagi',
          onAction: missing ? null : _reload,
        );
      } else {
        child = ListingMessage(
          icon: Icons.checkroom_outlined,
          title: _tab == 'dijual'
              ? 'Belum ada barang yang dijual'
              : 'Belum ada barang terjual',
          message: 'Listing penjual ini akan tampil di sini.',
        );
      }
      return [SliverToBoxAdapter(child: child)];
    }

    final scaler = MediaQuery.textScalerOf(context);
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        sliver: SliverLayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.crossAxisExtent - 16) / 2;
            return SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 20,
                mainAxisExtent: listingCardExtent(width, scaler),
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => ListingCard(
                  listing: _items[index],
                  onTap: () => _openDetail(_items[index]),
                  favoriteButton: _items[index].isAvailable
                      ? FavoriteButton(
                          session: widget.service.session,
                          listingId: _items[index].id,
                          initial: _items[index].isFavorited,
                        )
                      : null,
                ),
                childCount: _items.length,
              ),
            );
          },
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Center(
            child: _moreError != null
                ? TextButton(
                    onPressed: () {
                      setState(() => _moreError = null);
                      _loadMore();
                    },
                    child: const Text('Gagal memuat. Coba lagi'),
                  )
                : _loading
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const SizedBox(height: 24),
          ),
        ),
      ),
    ];
  }
}
