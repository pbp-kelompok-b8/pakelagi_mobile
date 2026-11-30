import 'package:flutter/material.dart';

import '../core/api_session.dart';
import '../listings/models/listing.dart';
import '../listings/models/listing_filter.dart';
import '../listings/screens/listing_detail_page.dart';
import '../listings/services/listing_service.dart';
import '../listings/utils/format.dart';
import '../listings/widgets/listing_image.dart';
import '../listings/widgets/listing_style.dart';

const _ink = Color(0xFF1D1A16);
const _brand = Color(0xFFB04B25);
const _muted = Color(0xFF645C52);
const _border = Color(0xFFDDD4C5);
const _green = Color(0xFF1F4535);

/// Kota untuk bagian "Pilihan di Bandung". Nilainya harus sama persis dengan
/// kolom `city` di backend karena filter kota memakai `iexact`.
const _featuredCity = 'Kota Bandung, Jawa Barat';
const _featuredCityLabel = 'Bandung';
const _categories = [
  'Semua',
  'Top',
  'Bottom',
  'Dress',
  'Outerwear',
  'Modest Wear',
];

/// Beranda. Listing, jumlah kategori, dan harga banner diambil dari API DRF
/// di PWS (`/api/v1/listings/` dan `/api/v1/categories/`). Tombol favorit
/// dan kartu jurnal masih lokal sampai modul Favorit dan Jurnal terhubung.
class BerandaPage extends StatefulWidget {
  const BerandaPage({
    super.key,
    required this.service,
    required this.onBrowse,
    required this.onOpenFavorites,
    required this.onOpenCatalog,
    required this.onOpenJournal,
    required this.onOpenSell,
  });

  final ListingService service;

  /// Buka tab Katalog dengan pencarian atau filter tertentu.
  final ValueChanged<ListingFilter> onBrowse;

  final VoidCallback onOpenFavorites;
  final VoidCallback onOpenCatalog;
  final VoidCallback onOpenJournal;
  final VoidCallback onOpenSell;

  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
  String _category = 'Semua';

  // Favorit masih lokal (belum tersambung ke modul Favorit), per id listing.
  final Set<int> _favourites = {};

  List<Listing> _latest = const [];
  bool _latestLoading = true;
  ApiException? _latestError;
  int _latestRequest = 0;

  List<Listing> _featured = const [];
  bool _featuredLoading = true;
  ApiException? _featuredError;

  Map<String, int> _categoryCounts = const {};
  int? _cheapestOuterwear;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() => Future.wait([
    _loadLatest(),
    _loadFeatured(),
    _loadCategoryCounts(),
    _loadCheapestOuterwear(),
  ]);

  String get _categoryValue => _category == 'Semua' ? '' : _category;

  /// Empat listing terbaru, mengikuti chip kategori yang dipilih.
  Future<void> _loadLatest() async {
    final request = ++_latestRequest;
    setState(() {
      _latestLoading = true;
      _latestError = null;
    });
    try {
      final page = await widget.service.fetchCatalog(
        ListingFilter(category: _categoryValue),
      );
      if (!mounted || request != _latestRequest) return;
      setState(() {
        _latest = page.results.take(4).toList();
        _latestLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _latestRequest) return;
      setState(() {
        _latest = const [];
        _latestError = e;
        _latestLoading = false;
      });
    }
  }

  Future<void> _loadFeatured() async {
    setState(() {
      _featuredLoading = true;
      _featuredError = null;
    });
    try {
      final page = await widget.service.fetchCatalog(
        const ListingFilter(city: _featuredCity),
      );
      if (!mounted) return;
      setState(() {
        _featured = page.results.take(6).toList();
        _featuredLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _featured = const [];
        _featuredError = e;
        _featuredLoading = false;
      });
    }
  }

  // Dua data pelengkap di bawah ini boleh gagal diam-diam: tampilan cukup
  // jatuh ke teks tanpa angka.
  Future<void> _loadCategoryCounts() async {
    try {
      final categories = await widget.service.fetchCategories();
      if (!mounted) return;
      setState(
        () => _categoryCounts = {for (final c in categories) c.value: c.count},
      );
    } on ApiException {
      // Biarkan jumlah kosong.
    }
  }

  Future<void> _loadCheapestOuterwear() async {
    try {
      final page = await widget.service.fetchCatalog(
        const ListingFilter(
          category: 'Outerwear',
          sort: ListingSort.hargaTerendah,
        ),
      );
      if (!mounted || page.results.isEmpty) return;
      setState(() => _cheapestOuterwear = page.results.first.price);
    } on ApiException {
      // Banner memakai kalimat tanpa harga.
    }
  }

  void _selectCategory(String label) {
    if (label == _category) return;
    setState(() => _category = label);
    _loadLatest();
  }

  Future<void> _openListing(Listing listing) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailPage(listingId: listing.id, service: widget.service),
      ),
    );
    if (changed == true && mounted) _loadAll();
  }

  void _search(String text) {
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onBrowse(
      ListingFilter(query: text.trim(), category: _categoryValue),
    );
  }

  void _preview(String title) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$title — pratinjau tampilan saja.'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: RefreshIndicator(
            onRefresh: _loadAll,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header()),
                SliverToBoxAdapter(child: _hero()),
                SliverToBoxAdapter(child: _categoryChips()),
                SliverToBoxAdapter(child: _banner()),
                SliverToBoxAdapter(
                  child: _sectionHeading(
                    'Baru masuk',
                    subtitle: _category == 'Semua'
                        ? 'Listing terbaru dari penjual Pakelagi'
                        : 'Listing $_category terbaru',
                    onViewAll: () => widget.onBrowse(
                      ListingFilter(category: _categoryValue),
                    ),
                  ),
                ),
                if (_latest.isEmpty)
                  SliverToBoxAdapter(child: _latestStatus())
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final width = (constraints.crossAxisExtent - 16) / 2;
                        return SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 24,
                                mainAxisExtent: width * 1.25 + 164,
                              ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _productCard(_latest[index]),
                            childCount: _latest.length,
                          ),
                        );
                      },
                    ),
                  ),
                SliverToBoxAdapter(child: _exploreCategories()),
                SliverToBoxAdapter(child: _nearby()),
                SliverToBoxAdapter(child: _journal()),
                SliverToBoxAdapter(child: _sellBanner()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
    child: Row(
      children: [
        const Expanded(
          child: Text.rich(
            TextSpan(
              style: TextStyle(
                fontFamily: 'Fraunces',
                fontWeight: FontWeight.w600,
                fontSize: 24,
                letterSpacing: -0.48,
                color: _ink,
              ),
              children: [
                TextSpan(text: 'pakelagi'),
                TextSpan(
                  text: '.',
                  style: TextStyle(color: _brand),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'Favorit',
          onPressed: widget.onOpenFavorites,
          icon: const Icon(Icons.favorite_border_rounded, size: 22),
        ),
        IconButton(
          tooltip: 'Notifikasi',
          onPressed: () => _preview('Notifikasi'),
          icon: const Icon(Icons.notifications_none_rounded, size: 24),
        ),
      ],
    ),
  );

  Widget _hero() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text.rich(
          TextSpan(
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 32,
              fontWeight: FontWeight.w600,
              height: 1.19,
              letterSpacing: -0.48,
              color: _ink,
            ),
            children: [
              TextSpan(text: 'Dipakai lagi,\n'),
              TextSpan(
                text: 'dicintai lagi.',
                style: TextStyle(color: _brand, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          onSubmitted: _search,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Cari judul atau brand',
            hintStyle: const TextStyle(color: Color(0xFFA49B8E), fontSize: 14),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 22,
              color: _muted,
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(5),
              child: IconButton.filledTonal(
                tooltip: 'Filter',
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFF5F0E8),
                  minimumSize: const Size(38, 38),
                  padding: EdgeInsets.zero,
                ),
                onPressed: _showFilters,
                icon: const Icon(Icons.tune_rounded, size: 21, color: _ink),
              ),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: const BorderSide(color: _border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: const BorderSide(color: _border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: const BorderSide(color: _brand),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _categoryChips() => SizedBox(
    height: 36,
    child: ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      scrollDirection: Axis.horizontal,
      itemCount: _categories.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final label = _categories[index];
        final selected = label == _category;
        return _TapSurface(
          color: selected ? _ink : Colors.white,
          radius: 999,
          border: selected ? null : _border,
          onTap: () => _selectCategory(label),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : _ink,
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _banner() => Padding(
    padding: const EdgeInsets.all(20),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: ColoredBox(
        color: _green,
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: 25,
              bottom: -30,
              child: Transform.rotate(
                angle: 0.12,
                child: Opacity(
                  opacity: 0.85,
                  child: Image.asset(
                    'assets/images/coat.jpg',
                    width: 155,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
              child: FractionallySizedBox(
                widthFactor: 0.63,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MUSIM HUJAN 2026',
                      style: TextStyle(
                        color: Color(0xFFD9A23A),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.88,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _cheapestOuterwear == null
                          ? 'Outerwear hangat untuk musim hujan'
                          : 'Outerwear hangat, mulai '
                                '${formatRupiah(_cheapestOuterwear!)}',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 26,
                        height: 1.23,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: -0.26,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _TapSurface(
                      onTap: () => widget.onBrowse(
                        const ListingFilter(category: 'Outerwear'),
                      ),
                      color: Colors.white,
                      radius: 999,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Lihat koleksi',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _sectionHeading(
    String title, {
    String? subtitle,
    required VoidCallback onViewAll,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.09,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _muted,
                    height: 1.42,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        _TapSurface(
          onTap: onViewAll,
          radius: 8,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Lihat semua',
                  style: TextStyle(
                    color: _brand,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 16, color: _brand),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  /// Status grid "Baru masuk" saat belum ada kartu: loading, error, kosong.
  Widget _latestStatus() {
    if (_latestLoading) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_latestError != null) {
      return ListingMessage(
        icon: Icons.wifi_off_rounded,
        title: 'Listing gagal dimuat',
        message: _latestError!.message,
        actionLabel: 'Coba lagi',
        onAction: _loadLatest,
      );
    }
    return ListingMessage(
      icon: Icons.checkroom_outlined,
      title: _category == 'Semua'
          ? 'Belum ada listing'
          : 'Belum ada listing $_category',
      message: 'Listing baru akan muncul di sini begitu dipasang penjual.',
    );
  }

  /// Listing diunggah dalam 7 hari terakhir.
  static bool _isNew(Listing listing) {
    final created = listing.createdAt;
    if (created == null) return false;
    return DateTime.now().difference(created).inDays < 7;
  }

  Widget _productCard(Listing listing) {
    final saved = _favourites.contains(listing.id);
    final details = [
      listing.size,
      listing.condition,
    ].where((part) => part.isNotEmpty).join(' · ');
    return _TapSurface(
      radius: 20,
      onTap: () => _openListing(listing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 0.8,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ListingImage(url: listing.imageUrl),
                if (_isNew(listing))
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCEFE8),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Baru',
                        style: TextStyle(
                          color: _brand,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: SizedBox.square(
                    dimension: 34,
                    child: IconButton(
                      tooltip: saved ? 'Hapus favorit' : 'Simpan favorit',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () => setState(() {
                        saved
                            ? _favourites.remove(listing.id)
                            : _favourites.add(listing.id);
                      }),
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Icon(
                          saved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          key: ValueKey(saved),
                          size: 18,
                          color: saved ? _brand : _ink,
                        ),
                      ),
                    ),
                  ),
                ),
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
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 3),
                Text(
                  details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 12,
                      color: Color(0xFF847B6F),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        listing.city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF847B6F),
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
    );
  }

  Widget _exploreCategories() {
    const items = [
      ('Outerwear', 'coat'),
      ('Dress', 'dress'),
      ('Top', 'shirt'),
      ('Bottom', 'trousers'),
      ('Modest Wear', 'knit'),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        children: [
          _sectionHeading('Jelajahi kategori', onViewAll: widget.onOpenCatalog),
          const SizedBox(height: 16),
          SizedBox(
            height: 128,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final (name, image) = items[index];
                final count = _categoryCounts[name];
                return SizedBox(
                  width: 180,
                  child: _TapSurface(
                    radius: 20,
                    onTap: () => widget.onBrowse(ListingFilter(category: name)),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/$image.jpg',
                          fit: BoxFit.cover,
                        ),
                        Positioned(
                          left: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (count != null) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '$count item',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _muted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Aplikasi belum tahu lokasi pengguna, jadi bagian ini menampilkan listing
  // dari satu kota pilihan dan tidak mengaku "dekat kamu".
  Widget _nearby() => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      children: [
        _sectionHeading(
          'Pilihan di $_featuredCityLabel',
          subtitle: 'Serah terima lebih mudah di kota yang sama',
          onViewAll: () =>
              widget.onBrowse(const ListingFilter(city: _featuredCity)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 345,
          child: _featured.isEmpty
              ? Center(
                  child: _featuredLoading
                      ? const CircularProgressIndicator()
                      : Text(
                          _featuredError?.message ??
                              'Belum ada listing di $_featuredCityLabel.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted),
                        ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: _featured.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (context, index) => SizedBox(
                    width: 167,
                    child: _productCard(_featured[index]),
                  ),
                ),
        ),
      ],
    ),
  );

  Widget _journal() => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      children: [
        _sectionHeading(
          'Dari jurnal',
          subtitle: 'Merawat, memperbaiki, memakai ulang',
          onViewAll: widget.onOpenJournal,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: _TapSurface(
            radius: 24,
            color: Colors.white,
            border: _border,
            onTap: () => _preview('Merawat linen agar awet lebih lama'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.asset(
                  'assets/images/linen.jpg',
                  width: double.infinity,
                  height: 170,
                  fit: BoxFit.cover,
                ),
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Perawatan',
                        style: TextStyle(
                          color: _brand,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Merawat linen agar awet lebih lama',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Cara mencuci, menjemur, dan menyetrika linen supaya seratnya tetap kuat.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: _muted,
                        ),
                      ),
                      SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(Icons.schedule_rounded, size: 14, color: _muted),
                          SizedBox(width: 5),
                          Text(
                            '5 menit baca',
                            style: TextStyle(fontSize: 12, color: _muted),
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
      ],
    ),
  );

  Widget _sellBanner() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F0E8),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Lemarimu penuh cerita.',
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 26,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Pasang iklan gratis dalam dua menit: foto, harga, ukuran, kondisi, dan kota. Pembeli menghubungimu langsung.',
            style: TextStyle(fontSize: 13, color: _muted, height: 1.6),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _brand,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: widget.onOpenSell,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              'Pasang iklan',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );

  void _showFilters() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih kategori',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories
                    .map(
                      (label) => ActionChip(
                        label: Text(label),
                        backgroundColor: label == _category
                            ? const Color(0xFFFCEFE8)
                            : Colors.white,
                        onPressed: () {
                          Navigator.pop(context);
                          _selectCategory(label);
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A clipped Material surface keeps ripple feedback visible even over images.
class _TapSurface extends StatelessWidget {
  const _TapSurface({
    required this.child,
    required this.onTap,
    this.color = Colors.transparent,
    this.radius = 20,
    this.border,
  });

  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final double radius;
  final Color? border;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border == null ? BorderSide.none : BorderSide(color: border!),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      borderRadius: BorderRadius.circular(radius),
      onTap: onTap,
      splashColor: _brand.withValues(alpha: 0.12),
      highlightColor: _brand.withValues(alpha: 0.06),
      child: child,
    ),
  );
}
