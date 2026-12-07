import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../models/listing.dart';
import '../services/listing_service.dart';
import '../utils/format.dart';
import '../widgets/listing_image.dart';
import '../widgets/listing_style.dart';
import 'listing_detail_page.dart';
import 'report_moderation_tab.dart';

/// Tab status di halaman moderasi. Nilai kosong = semua status.
const _statusTabs = [
  ('', 'all', 'Semua'),
  (ListingChoices.statusAvailable, 'Available', 'Dijual'),
  (ListingChoices.statusSold, 'Sold', 'Terjual'),
  (ListingChoices.statusHidden, 'Hidden', 'Disembunyikan'),
];

/// Moderasi listing untuk moderator (superuser): lihat semua listing,
/// termasuk yang disembunyikan, lalu sembunyikan atau munculkan kembali.
class ModerationPage extends StatefulWidget {
  const ModerationPage({super.key, required this.service});

  final ListingService service;

  @override
  State<ModerationPage> createState() => _ModerationPageState();
}

class _ModerationPageState extends State<ModerationPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  String _status = '';
  String _query = '';
  final List<Listing> _items = [];
  Map<String, int> _counts = const {};
  int _page = 0;
  bool _hasNext = false;
  bool _loading = false;
  ApiException? _error;
  ApiException? _moreError;
  final Set<int> _busy = {};
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 500) _loadMore();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _moreError = null;
    });
    try {
      final page = await widget.service.fetchModeration(
        status: _status,
        query: _query,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.results);
        _counts = page.counts;
        _page = 1;
        _hasNext = page.hasNext;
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
      final page = await widget.service.fetchModeration(
        status: _status,
        query: _query,
        page: _page + 1,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        final shown = {for (final item in _items) item.id};
        _items.addAll(page.results.where((item) => !shown.contains(item.id)));
        _counts = page.counts;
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

  void _selectStatus(String status) {
    if (status == _status) return;
    _status = status;
    _reload();
  }

  void _submitSearch(String text) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (text.trim() == _query) return;
    _query = text.trim();
    _reload();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _moderate(Listing listing) async {
    final hide = !listing.isHidden;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(hide ? 'Sembunyikan listing?' : 'Munculkan listing?'),
        content: Text(
          hide
              ? '"${listing.title}" akan hilang dari katalog dan tidak bisa '
                    'dilihat orang lain selain penjualnya.'
              : '"${listing.title}" akan kembali berstatus Dijual dan muncul '
                    'lagi di katalog.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: hide
                  ? const Color(0xFF9A2E22)
                  : ListingColors.green,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(hide ? 'Sembunyikan' : 'Munculkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy.add(listing.id));
    try {
      final updated = await widget.service.moderate(
        listing.id,
        hide ? 'hide' : 'unhide',
      );
      if (!mounted) return;
      _toast(hide ? 'Listing disembunyikan.' : 'Listing dimunculkan kembali.');
      setState(() {
        final index = _items.indexWhere((item) => item.id == listing.id);
        final belongs = _status.isEmpty || _status == updated.status;
        if (index != -1) {
          if (belongs) {
            _items[index] = _withStatus(_items[index], updated.status);
          } else {
            _items.removeAt(index);
          }
        }
      });
      // Jumlah per status ikut berubah; muat ulang diam-diam di belakang.
      _refreshCounts();
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _busy.remove(listing.id));
    }
  }

  Future<void> _refreshCounts() async {
    try {
      final page = await widget.service.fetchModeration(status: _status);
      if (mounted) setState(() => _counts = page.counts);
    } on ApiException {
      // Jumlah lama dibiarkan.
    }
  }

  static Listing _withStatus(Listing listing, String status) => Listing(
    id: listing.id,
    title: listing.title,
    brand: listing.brand,
    category: listing.category,
    size: listing.size,
    condition: listing.condition,
    price: listing.price,
    imageUrl: listing.imageUrl,
    city: listing.city,
    status: status,
    sustainabilityTags: listing.sustainabilityTags,
    createdAt: listing.createdAt,
    updatedAt: DateTime.now(),
    soldAt: listing.soldAt,
    sellerName: listing.sellerName,
  );

  Future<void> _openDetail(Listing listing) async {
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
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Moderasi listing'),
          backgroundColor: const Color(0xFFFBF8F3),
          surfaceTintColor: Colors.transparent,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Listing'),
              Tab(text: 'Laporan'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _listingTab(),
            ReportModerationTab(service: widget.service),
          ],
        ),
      ),
    );
  }

  Widget _listingTab() {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header()),
                ..._results(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Hanya moderator yang bisa membuka halaman ini. Listing yang '
          'disembunyikan hilang dari katalog, tetapi tetap terlihat oleh '
          'penjualnya.',
          style: TextStyle(color: ListingColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onSubmitted: _submitSearch,
          decoration: InputDecoration(
            hintText: 'Cari judul, brand, atau penjual',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: const BorderSide(color: ListingColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: const BorderSide(color: ListingColors.border),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, countKey, label) in _statusTabs)
              ChoiceChip(
                label: Text(
                  _counts[countKey] == null
                      ? label
                      : '$label (${_counts[countKey]})',
                ),
                selected: _status == value,
                showCheckmark: false,
                selectedColor: ListingColors.ink,
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _status == value ? Colors.white : ListingColors.ink,
                ),
                side: BorderSide(
                  color: _status == value
                      ? ListingColors.ink
                      : ListingColors.border,
                ),
                shape: const StadiumBorder(),
                onSelected: (_) => _selectStatus(value),
              ),
          ],
        ),
      ],
    ),
  );

  List<Widget> _results() {
    if (_items.isEmpty) {
      final Widget child;
      if (_loading) {
        child = const Padding(
          padding: EdgeInsets.only(top: 48),
          child: Center(child: CircularProgressIndicator()),
        );
      } else if (_error != null) {
        final forbidden = _error!.statusCode == 403;
        child = ListingMessage(
          icon: forbidden ? Icons.lock_outline_rounded : Icons.wifi_off_rounded,
          title: forbidden ? 'Khusus moderator' : 'Daftar gagal dimuat',
          message: forbidden
              ? 'Akunmu tidak punya akses moderasi listing.'
              : _error!.message,
          actionLabel: forbidden ? null : 'Coba lagi',
          onAction: forbidden ? null : _reload,
        );
      } else {
        child = const ListingMessage(
          icon: Icons.inbox_outlined,
          title: 'Tidak ada listing',
          message: 'Tidak ada listing yang cocok dengan filter ini.',
        );
      }
      return [SliverToBoxAdapter(child: child)];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        sliver: SliverList.separated(
          itemCount: _items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) => _row(_items[index]),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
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

  Widget _row(Listing listing) {
    final busy = _busy.contains(listing.id);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: ListingColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(listing),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 72,
                child: ListingImage(url: listing.imageUrl, radius: 12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListingStatusBadge(
                      status: listing.status,
                      label: ListingChoices.statusLabel(listing.status),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      listing.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${formatRupiah(listing.price)} · '
                      '${listing.sellerName ?? 'Penjual'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: ListingColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: listing.isHidden
                            ? ListingColors.green
                            : const Color(0xFF9A2E22),
                      ),
                      onPressed: () => _moderate(listing),
                      child: Text(
                        listing.isHidden ? 'Munculkan' : 'Sembunyikan',
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
