import 'package:flutter/material.dart';

import '../../chats/screens/chat_page.dart';
import '../../chats/services/chat_service.dart';
import '../../core/api_session.dart';
import '../../account/member_gate.dart';
import '../../profiles/screens/public_profile_page.dart';
import '../../favorites/favorites_store.dart';
import '../../favorites/widgets/favorite_button.dart';
import '../../orders/screens/cart_page.dart';
import '../../orders/services/order_service.dart';
import '../models/listing.dart';
import '../services/listing_service.dart';
import '../utils/format.dart';
import '../widgets/listing_image.dart';
import '../widgets/listing_login_sheet.dart';
import '../widgets/listing_style.dart';
import 'listing_form_page.dart';
import 'storefront_page.dart';

import '../../reports/models/report.dart';
import '../../reports/screens/report_form_page.dart';
import '../../reports/services/report_service.dart';

/// Halaman detail listing. Mengembalikan `true` lewat `Navigator.pop` kalau
/// listing diubah atau dihapus, supaya daftar sebelumnya bisa dimuat ulang.
class ListingDetailPage extends StatefulWidget {
  const ListingDetailPage({
    super.key,
    required this.listingId,
    required this.service,
  });

  final int listingId;
  final ListingService service;

  @override
  State<ListingDetailPage> createState() => _ListingDetailPageState();
}

class _ListingDetailPageState extends State<ListingDetailPage> {
  ListingDetail? _listing;
  ApiException? _error;
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  bool _buying = false;

  late final OrderService _orders = OrderService(widget.service.session);
  late final ChatService _chats = ChatService(widget.service.session);

  ApiSession get _session => widget.service.session;
  late int _revision;
  int _request = 0;

  void _sessionChanged() {
    if (_revision == widget.service.session.authenticationRevision) return;
    _revision = widget.service.session.authenticationRevision;
    _request++;
    setState(() {
      _listing = null;
      _loading = false;
      _error = const ApiException('Sesi berubah. Muat ulang detail listing.');
    });
  }

  @override
  void dispose() {
    widget.service.session.removeListener(_sessionChanged);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _revision = widget.service.session.authenticationRevision;
    widget.service.session.addListener(_sessionChanged);
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final listing = await widget.service.fetchDetail(widget.listingId);
      if (!mounted || request != _request) return;
      setState(() {
        _listing = listing;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e;
        _loading = false;
      });
      // Saat refresh, data lama tetap tampil; cukup beri tahu errornya.
      if (_listing != null) _toast(e.message);
    }
  }

  void _close() => Navigator.of(context).pop(_changed);

  /// Tamu diminta masuk dulu; setelah berhasil, detail dimuat ulang supaya
  /// field khusus viewer (cart_item_id, chat_id) ikut terisi.
  Future<bool> _ensureLoggedIn() async {
    if (_session.isLoggedIn) return true;
    final ok = await showListingLoginSheet(context, _session);
    if (ok == true && mounted) await _load();
    return ok == true && mounted;
  }

  Future<void> _addToCart(ListingDetail listing) async {
    if (!await _ensureLoggedIn()) return;
    setState(() => _buying = true);
    try {
      final itemId = await _orders.addToCart(listing.id);
      if (!mounted) return;
      setState(() => _listing = _listing?.copyWith(cartItemId: () => itemId));
      _toast('Ditambahkan ke keranjang.');
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  /// Buka chat dengan penjual: pakai percakapan lama bila ada (`chat_id`),
  /// kalau belum, buat lewat `POST chats/`.
  Future<void> _openChat(ListingDetail listing) async {
    if (!await _ensureLoggedIn()) return;
    final current = _listing ?? listing;
    if (current.isOwner) return; // tidak bisa chat listing sendiri
    var chatId = current.chatId;
    if (chatId == null) {
      setState(() => _buying = true);
      try {
        chatId = (await _chats.start(current.id)).id;
        if (!mounted) return;
        setState(() => _listing = _listing?.copyWith(chatId: () => chatId));
      } on ApiException catch (e) {
        if (mounted) _toast(e.message);
        return;
      } finally {
        if (mounted) setState(() => _buying = false);
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(
          service: _chats,
          conversationId: chatId!,
          title: '${current.seller.displayName} · ${current.title}',
        ),
      ),
    );
  }

  Future<void> _openCart() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => CartPage(service: _orders)));
    if (mounted)
      _load(); // status listing/keranjang bisa berubah setelah checkout
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _setStatus(String status) async {
    final listing = _listing;
    if (listing == null || _busy) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.service.setStatus(listing.id, status);
      if (!mounted) return;
      setState(() {
        _listing = updated;
        _changed = true;
      });
      _toast(
        updated.isSold
            ? 'Listing ditandai terjual.'
            : 'Listing kembali dijual.',
      );
    } on ApiException catch (e) {
      if (mounted) _actionError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final listing = _listing;
    if (listing == null || _busy) return;
    final updated = await Navigator.of(context).push<ListingDetail>(
      MaterialPageRoute(
        builder: (_) =>
            ListingFormPage(service: widget.service, initial: listing),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _listing = updated;
      _changed = true;
    });
    _toast('Perubahan listing disimpan.');
  }

  Future<void> _delete() async {
    final listing = _listing;
    if (listing == null || _busy) return;
    final revision = widget.service.session.authenticationRevision;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus listing?'),
        content: Text(
          '"${listing.title}" akan dihapus permanen dan tidak bisa '
          'dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF9A2E22),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (revision != widget.service.session.authenticationRevision) {
      await _load();
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.service.delete(listing.id);
      if (!mounted) return;
      _toast('Listing dihapus.');
      _changed = true;
      _close();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _actionError(e);
    }
  }

  void _actionError(ApiException error) {
    if (!showMemberAccessRecovery(
      context,
      widget.service.session,
      error,
      onReady: _load,
    )) {
      _toast(error.message);
    } else {
      // Discard owner-only controls until a fresh server read after recovery.
      setState(() => _listing = null);
    }
  }

  Future<void> _report() async {
    final listing = _listing;
    if (listing == null || _busy) return;
    final created = await Navigator.of(context).push<Report>(
      MaterialPageRoute(
        builder: (_) => ReportFormPage(
          listingId: listing.id,
          listingTitle: listing.title,
          service: ReportService(session: widget.service.session),
        ),
      ),
    );
    if (created != null && mounted) {
      _toast(
        'Laporan berhasil dikirim. Terima kasih telah membantu menjaga komunitas.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(body: _body()),
    );
  }

  Widget _body() {
    final listing = _listing;
    if (_loading && listing == null) {
      return const _Bare(child: Center(child: CircularProgressIndicator()));
    }
    if (listing == null) {
      final notFound = _error?.statusCode == 404;
      return _Bare(
        child: Center(
          child: ListingMessage(
            icon: notFound ? Icons.search_off_rounded : Icons.wifi_off_rounded,
            title: notFound
                ? 'Listing tidak ditemukan'
                : 'Gagal memuat listing',
            message: notFound
                ? 'Listing ini mungkin sudah dihapus atau disembunyikan.'
                : _error?.message ?? 'Terjadi kesalahan.',
            actionLabel: notFound ? null : 'Coba lagi',
            onAction: notFound ? null : _load,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight:
                MediaQuery.sizeOf(context).width.clamp(0.0, 600.0) * 1.05,
            backgroundColor: const Color(0xFFFBF8F3),
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton.filled(
                tooltip: 'Kembali',
                style: IconButton.styleFrom(backgroundColor: Colors.white),
                onPressed: _close,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: ListingColors.ink,
                ),
              ),
            ),
            actions: [
              // Backend hanya menerima favorit untuk listing Available milik
              // orang lain; favorit lama tetap bisa dihapus setelah terjual.
              if (!listing.isOwner &&
                  (listing.isAvailable ||
                      FavoritesStore.of(
                        widget.service.session,
                      ).isFavorited(listing.id, fallback: listing.isFavorited)))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FavoriteButton(
                    session: widget.service.session,
                    listingId: listing.id,
                    initial: listing.isFavorited,
                    dimension: 40,
                    iconSize: 22,
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: ListingImage(url: listing.imageUrl, radius: 0),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  child: _content(listing),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(ListingDetail listing) {
    final posted = formatRelativeTime(listing.createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!listing.isAvailable) ...[
          ListingStatusBadge(
            status: listing.status,
            label: ListingChoices.statusLabel(listing.status),
          ),
          const SizedBox(height: 10),
        ],
        Text(
          formatRupiah(listing.price),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(listing.title, style: listingTitleStyle.copyWith(fontSize: 24)),
        if (listing.brand.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            listing.brand,
            style: const TextStyle(
              color: ListingColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _InfoChip(label: 'Kategori', value: listing.category),
            _InfoChip(label: 'Ukuran', value: listing.size),
            _InfoChip(label: 'Kondisi', value: listing.condition),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 16,
              color: ListingColors.subtle,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                listing.city,
                style: const TextStyle(color: ListingColors.muted),
              ),
            ),
          ],
        ),
        if (posted.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 16,
                color: ListingColors.subtle,
              ),
              const SizedBox(width: 6),
              Text(
                'Diunggah $posted',
                style: const TextStyle(color: ListingColors.muted),
              ),
            ],
          ),
        ],
        if (listing.isOwner) ...[
          const SizedBox(height: 20),
          _ownerPanel(listing),
        ] else ...[
          const SizedBox(height: 20),
          _buyerPanel(listing),
        ],
        if (listing.sustainabilityTags.isNotEmpty) ...[
          const SizedBox(height: 24),
          const _Heading('Keberlanjutan'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in listing.sustainabilityTags)
                Chip(
                  avatar: const Icon(
                    Icons.eco_outlined,
                    size: 16,
                    color: ListingColors.green,
                  ),
                  label: Text(tag),
                  labelStyle: const TextStyle(
                    color: ListingColors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  backgroundColor: ListingColors.greenSoft,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        const _Heading('Deskripsi'),
        const SizedBox(height: 8),
        Text(
          listing.description.isEmpty ? '-' : listing.description,
          style: const TextStyle(height: 1.55),
        ),
        const SizedBox(height: 24),
        const _Heading('Penjual'),
        const SizedBox(height: 10),
        _sellerCard(listing.seller),
        if (!listing.isOwner) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF9A2E22),
              ),
              onPressed: _report,
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Laporkan listing ini'),
            ),
          ),
        ],
      ],
    );
  }

  /// Aksi pembeli: keranjang dan chat. Tidak tampil untuk pemilik; listing
  /// yang sudah terjual tidak bisa masuk keranjang atau memulai chat baru.
  Widget _buyerPanel(ListingDetail listing) {
    final inCart = listing.cartItemId != null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (listing.isAvailable && !inCart)
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: ListingColors.brand),
            onPressed: _buying ? null : () => _addToCart(listing),
            icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
            label: const Text('Tambah ke keranjang'),
          ),
        if (inCart)
          OutlinedButton.icon(
            onPressed: _openCart,
            icon: const Icon(Icons.shopping_bag_outlined, size: 18),
            label: const Text('Lihat keranjang'),
          ),
        if (listing.isAvailable || listing.chatId != null)
          OutlinedButton.icon(
            onPressed: _buying ? null : () => _openChat(listing),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
            label: const Text('Chat penjual'),
          ),
        if (!listing.isAvailable)
          const Text(
            'Listing ini sudah tidak dijual.',
            style: TextStyle(color: ListingColors.muted),
          ),
      ],
    );
  }

  Widget _ownerPanel(ListingDetail listing) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ListingColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Listing milikmu',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            listing.isHidden
                ? 'Listing ini disembunyikan moderator, jadi statusnya tidak '
                      'bisa diubah.'
                : 'Tandai terjual setelah barang laku supaya tidak muncul '
                      'lagi di katalog.',
            style: const TextStyle(color: ListingColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!listing.isHidden)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ListingColors.ink,
                  ),
                  onPressed: _busy
                      ? null
                      : () => _setStatus(
                          listing.isSold
                              ? ListingChoices.statusAvailable
                              : ListingChoices.statusSold,
                        ),
                  icon: Icon(
                    listing.isSold
                        ? Icons.replay_rounded
                        : Icons.check_circle_outline,
                    size: 18,
                  ),
                  label: Text(listing.isSold ? 'Jual lagi' : 'Tandai terjual'),
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _edit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Ubah'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF9A2E22),
                ),
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Hapus'),
              ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 2),
          ],
        ],
      ),
    );
  }

  Widget _sellerCard(ListingSeller seller) {
    final initial = seller.displayName.trim().isEmpty
        ? '?'
        : seller.displayName.trim()[0].toUpperCase();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ListingColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: ListingColors.brandSoft,
                foregroundColor: ListingColors.brand,
                child: Text(
                  initial,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seller.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${seller.activeListings} listing aktif',
                      style: const TextStyle(
                        color: ListingColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => StorefrontPage(
                      service: widget.service,
                      sellerId: seller.id,
                      sellerName: seller.displayName,
                    ),
                  ),
                ),
                icon: const Icon(Icons.storefront_outlined, size: 18),
                label: const Text('Lihat etalase'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => PublicProfilePage(
                      session: widget.service.session,
                      userId: seller.id,
                    ),
                  ),
                ),
                child: const Text('Lihat profil penjual'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Pakelagi adalah platform listing. Hubungi penjual lewat profilnya; '
            'pembayaran dan serah terima dilakukan di luar aplikasi.',
            style: TextStyle(
              color: ListingColors.muted,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// Scaffold sederhana dengan tombol kembali, untuk keadaan loading/error.
class _Bare extends StatelessWidget {
  const _Bare({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            tooltip: 'Kembali',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        Expanded(child: child),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
  );
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: ListingColors.surface,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: ListingColors.muted),
        ),
        Text(
          value.isEmpty ? '-' : value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
