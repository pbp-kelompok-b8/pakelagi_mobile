import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../favorites/widgets/favorite_button.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';
import '../services/listing_service.dart';
import '../widgets/listing_card.dart';
import '../widgets/listing_filter_sheet.dart';
import '../widgets/listing_style.dart';
import 'listing_detail_page.dart';

/// Tab Katalog: daftar listing `Available` dari `GET /api/v1/listings/`
/// dengan pencarian, filter, pengurutan, dan infinite scroll.
class ListingCatalogPage extends StatefulWidget {
  const ListingCatalogPage({super.key, required this.service, this.request});

  final ListingService service;

  /// Filter yang diminta halaman lain (misalnya kategori dari Beranda).
  /// Setiap nilai baru langsung diterapkan ke katalog.
  final ValueListenable<ListingFilter?>? request;

  @override
  State<ListingCatalogPage> createState() => _ListingCatalogPageState();
}

class _ListingCatalogPageState extends State<ListingCatalogPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  ListingFilter _filter = const ListingFilter();
  final List<Listing> _items = [];
  int _count = 0;
  int _page = 0;
  bool _hasNext = false;
  bool _loading = false;
  ApiException? _error;
  ApiException? _moreError;

  // Naik setiap kali filter berubah. Respons dari request lama dibuang supaya
  // hasil filter sebelumnya tidak menimpa hasil yang terbaru.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    widget.request?.addListener(_onRequest);
    final requested = widget.request?.value;
    if (requested != null) {
      _filter = requested;
      _search.text = requested.query;
    }
    _reload();
  }

  void _onRequest() {
    final requested = widget.request?.value;
    if (requested == null || !mounted) return;
    _search.text = requested.query;
    _applyFilter(requested);
  }

  @override
  void dispose() {
    widget.request?.removeListener(_onRequest);
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) _loadMore();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _moreError = null;
    });
    try {
      final page = await widget.service.fetchCatalog(_filter);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.results);
        _count = page.count;
        _page = 1;
        _hasNext = page.hasNext;
        _loading = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      // Layar besar bisa memuat semua kartu tanpa perlu scroll.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScroll();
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
      final page = await widget.service.fetchCatalog(_filter, page: _page + 1);
      if (!mounted || generation != _generation) return;
      setState(() {
        // Listing baru bisa menggeser halaman; buang yang sudah tampil.
        final shown = {for (final item in _items) item.id};
        _items.addAll(page.results.where((item) => !shown.contains(item.id)));
        _count = page.count;
        _page += 1;
        _hasNext = page.hasNext;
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

  void _retryMore() {
    setState(() => _moreError = null);
    _loadMore();
  }

  void _applyFilter(ListingFilter filter) {
    _filter = filter;
    _reload();
  }

  void _submitSearch(String text) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (text.trim() == _filter.query) return;
    _applyFilter(_filter.copyWith(query: text.trim()));
  }

  void _clearSearch() {
    _search.clear();
    if (_filter.query.isNotEmpty) _applyFilter(_filter.copyWith(query: ''));
  }

  Future<void> _openFilters() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showListingFilterSheet(context, _filter);
    if (result != null && mounted) _applyFilter(result);
  }

  void _resetAll() {
    _search.clear();
    _applyFilter(const ListingFilter());
  }

  Future<void> _openDetail(Listing listing) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailPage(listingId: listing.id, service: widget.service),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(child: _header()),
                SliverToBoxAdapter(child: _searchField()),
                SliverToBoxAdapter(child: _categoryChips()),
                SliverToBoxAdapter(child: _summary()),
                ..._results(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => const Padding(
    padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Katalog Pakaian', style: listingTitleStyle),
        SizedBox(height: 4),
        Text(
          'Pakaian preloved yang masih tersedia dari penjual di seluruh Indonesia.',
          style: TextStyle(color: ListingColors.muted, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _searchField() {
    final activeFilters = _filter.sheetFilterCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _search,
              builder: (context, value, _) => TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: _submitSearch,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Cari judul atau brand',
                  hintStyle: const TextStyle(
                    color: Color(0xFFA49B8E),
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: ListingColors.muted,
                  ),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                  border: _pill(ListingColors.border),
                  enabledBorder: _pill(ListingColors.border),
                  focusedBorder: _pill(ListingColors.brand),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Badge(
            isLabelVisible: activeFilters > 0,
            label: Text('$activeFilters'),
            backgroundColor: ListingColors.brand,
            child: IconButton.filledTonal(
              tooltip: 'Filter',
              style: IconButton.styleFrom(
                backgroundColor: activeFilters > 0
                    ? ListingColors.ink
                    : ListingColors.surface,
                minimumSize: const Size(48, 48),
              ),
              onPressed: _openFilters,
              icon: Icon(
                Icons.tune_rounded,
                color: activeFilters > 0 ? Colors.white : ListingColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static OutlineInputBorder _pill(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(999),
    borderSide: BorderSide(color: color),
  );

  Widget _categoryChips() {
    const options = ['', ...ListingChoices.categories];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = options[index];
          final selected = value == _filter.category;
          return ChoiceChip(
            label: Text(value.isEmpty ? 'Semua' : value),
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
            onSelected: (_) {
              if (!selected) _applyFilter(_filter.copyWith(category: value));
            },
          );
        },
      ),
    );
  }

  Widget _summary() {
    final showCount = _error == null && !(_loading && _items.isEmpty);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              showCount ? '$_count pakaian · ${_filter.sort.label}' : ' ',
              style: const TextStyle(
                color: ListingColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_filter.isFiltered)
            TextButton(onPressed: _resetAll, child: const Text('Hapus filter')),
        ],
      ),
    );
  }

  List<Widget> _results() {
    if (_items.isEmpty) {
      Widget child;
      if (_loading) {
        child = const Padding(
          padding: EdgeInsets.only(top: 60),
          child: Center(child: CircularProgressIndicator()),
        );
      } else if (_error != null) {
        child = ListingMessage(
          icon: Icons.wifi_off_rounded,
          title: 'Katalog gagal dimuat',
          message: _error!.message,
          actionLabel: 'Coba lagi',
          onAction: _reload,
        );
      } else {
        child = ListingMessage(
          icon: Icons.search_off_rounded,
          title: 'Belum ada pakaian yang cocok',
          message: _filter.isFiltered
              ? 'Coba kata kunci lain atau longgarkan filter.'
              : 'Belum ada listing yang tersedia saat ini.',
          actionLabel: _filter.isFiltered ? 'Hapus filter' : null,
          onAction: _filter.isFiltered ? _resetAll : null,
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
                  favoriteButton: FavoriteButton(
                    session: widget.service.session,
                    listingId: _items[index].id,
                    initial: _items[index].isFavorited,
                  ),
                ),
                childCount: _items.length,
              ),
            );
          },
        ),
      ),
      SliverToBoxAdapter(child: _footer()),
    ];
  }

  Widget _footer() {
    if (_moreError != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          children: [
            Text(
              _moreError!.message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: ListingColors.muted),
            ),
            TextButton(onPressed: _retryMore, child: const Text('Muat lagi')),
          ],
        ),
      );
    }
    // Spinner hanya saat memuat. Animasi yang berputar terus (walau tidak ada
    // request) membuang baterai dan membuat pumpAndSettle di test macet.
    if (_hasNext && !_loading) return const SizedBox(height: 72);
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Text(
        'Sudah semua. Cek lagi nanti untuk listing baru.',
        textAlign: TextAlign.center,
        style: TextStyle(color: ListingColors.subtle, fontSize: 12),
      ),
    );
  }
}
