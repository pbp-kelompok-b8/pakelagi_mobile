import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_config.dart';
import '../../core/api_session.dart';
import '../../favorites/widgets/favorite_button.dart';
import '../../profiles/models/profile.dart';
import '../../profiles/services/profile_service.dart';
import '../models/listing.dart';
import '../services/listing_service.dart';
import '../widgets/listing_card.dart';
import '../widgets/listing_login_sheet.dart';
import '../widgets/listing_style.dart';
import 'listing_detail_page.dart';

/// Etalase publik seorang penjual.
///
/// Listing dan jumlahnya dari `GET /api/v1/listings/sellers/<id>/` (Hidden
/// tidak pernah tampil). Bio dan kontak dari API profil
/// (`GET /api/v1/profiles/<id>/`), jadi kontak tetap mengikuti aturan akses
/// modul Profil: hanya dikirim ke akun yang sudah login dan profilnya lengkap.
class StorefrontPage extends StatefulWidget {
  const StorefrontPage({
    super.key,
    required this.service,
    required this.sellerId,
    this.sellerName,
    this.openLink,
  });

  final ListingService service;
  final int sellerId;

  /// Nama sementara sebelum data dari server tiba (misalnya dari detail listing).
  final String? sellerName;

  /// Untuk test; default membuka tautan dengan `url_launcher`.
  final Future<bool> Function(Uri)? openLink;

  @override
  State<StorefrontPage> createState() => _StorefrontPageState();
}

class _StorefrontPageState extends State<StorefrontPage> {
  final _scroll = ScrollController();

  String _tab = 'dijual';
  Storefront? _store;
  PublicProfile? _profile;
  final List<Listing> _items = [];
  int _page = 0;
  bool _hasNext = false;
  bool _loading = false;
  ApiException? _error;
  ApiException? _moreError;

  // Respons lama (tab sebelumnya) dibuang supaya tidak menimpa yang baru.
  int _generation = 0;
  int _profileRequest = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _reload();
    _loadProfile();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 600) _loadMore();
  }

  /// Profil hanya pelengkap (bio dan kontak). Kalau gagal, etalase tetap tampil.
  Future<void> _loadProfile() async {
    final request = ++_profileRequest;
    try {
      final profile = await ProfileService(widget.service.session)
          .fetchPublic(widget.sellerId);
      if (mounted && request == _profileRequest) {
        setState(() => _profile = profile);
      }
    } on ApiException {
      // Biarkan kosong; kartu kontak menampilkan keadaan "tidak tersedia".
    }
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

  Future<void> _refresh() async {
    _loadProfile();
    await _reload();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasNext || _moreError != null) return;
    final generation = _generation;
    setState(() => _loading = true);
    try {
      final store = await widget.service.fetchStorefront(
        widget.sellerId,
        tab: _tab,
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

  Future<void> _openDetail(Listing listing) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailPage(listingId: listing.id, service: widget.service),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Bagikan = salin tautan etalase versi web.
  Future<void> _share() async {
    final url = Uri.parse(ApiConfig.baseUrl)
        .resolve('/profiles/${widget.sellerId}/')
        .toString();
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) _toast('Tautan etalase disalin.');
  }

  Future<void> _copyContact(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) _toast('Kontak disalin.');
  }

  Future<void> _login() async {
    final ok = await showListingLoginSheet(context, widget.service.session);
    if (ok == true && mounted) _loadProfile();
  }

  /// Hanya https (atau mailto polos) yang boleh dibuka, sama seperti profil publik.
  Uri? _contactUri(ProfileContact contact) {
    final uri = Uri.tryParse(contact.url ?? '');
    if (uri == null || uri.userInfo.isNotEmpty) return null;
    if (uri.scheme == 'https' && uri.host.isNotEmpty) return uri;
    if (uri.scheme == 'mailto' &&
        !uri.hasAuthority &&
        uri.path.isNotEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment) {
      return uri;
    }
    return null;
  }

  Future<void> _openContact(Uri uri) async {
    var opened = false;
    try {
      opened = await (widget.openLink?.call(uri) ?? launchUrl(uri));
    } catch (_) {
      // Jangan tampilkan exception platform atau URL kontak.
    }
    if (!opened && mounted) _toast('Tautan belum dapat dibuka.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBF8F3),
      appBar: AppBar(
        title: const Text(
          'Etalase',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Bagikan etalase',
            onPressed: _share,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: _refresh,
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
    final profile = _profile?.profile;
    final city = store.sellerCity.isNotEmpty
        ? store.sellerCity
        : (profile?.city.trim() ?? '');
    final bio = profile?.bio.trim() ?? '';
    final contact = _profile?.contact;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        children: [
          _Avatar(name: store.sellerName, url: store.sellerAvatarUrl),
          const SizedBox(height: 14),
          Text(
            store.sellerName,
            textAlign: TextAlign.center,
            style: listingTitleStyle.copyWith(fontSize: 26),
          ),
          if (city.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 15,
                  color: ListingColors.muted,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    city,
                    style: const TextStyle(
                      color: ListingColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              bio,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ListingColors.muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 16),
          _stats(store, contact),
          const SizedBox(height: 12),
          _contactCard(contact),
          const SizedBox(height: 16),
          _segmented(store),
        ],
      ),
    );
  }

  Widget _stats(Storefront store, ProfileContact? contact) {
    Widget cell(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: listingTitleStyle.copyWith(fontSize: 22),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: ListingColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
    Widget divider() =>
        Container(width: 1, height: 36, color: ListingColors.border);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: _cardDecoration,
      child: Row(
        children: [
          cell('${store.availableCount}', 'Dijual'),
          divider(),
          cell('${store.soldCount}', 'Terjual'),
          divider(),
          cell(_contactShort(contact), 'Kontak utama'),
        ],
      ),
    );
  }

  Widget _contactCard(ProfileContact? contact) {
    final session = widget.service.session;
    final value = (contact?.value ?? '').trim().isNotEmpty
        ? contact!.value!.trim()
        : (contact?.phoneNumber ?? '').trim();

    final Widget body;
    if (contact == null || value.isEmpty) {
      final needsLogin = !session.isLoggedIn || !session.profileComplete;
      body = Row(
        children: [
          _contactIcon(Icons.lock_outline_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              needsLogin
                  ? 'Masuk dan lengkapi profil untuk melihat kontak penjual.'
                  : 'Penjual belum mencantumkan kontak.',
              style: const TextStyle(
                color: ListingColors.muted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
          if (!session.isLoggedIn)
            TextButton(onPressed: _login, child: const Text('Masuk')),
        ],
      );
    } else {
      final uri = _contactUri(contact);
      body = Row(
        children: [
          _contactIcon(_contactIconData(contact)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kontak penjual · ${_contactLabel(contact)}',
                  style: const TextStyle(
                    color: ListingColors.muted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                InkWell(
                  onTap: uri == null ? null : () => _openContact(uri),
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Salin kontak',
            onPressed: () => _copyContact(value),
            icon: const Icon(Icons.copy_rounded, size: 20),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration,
      child: Column(
        children: [
          body,
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: ListingColors.greenSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 16,
                  color: ListingColors.green,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bertemu di tempat umum dan cek barang sebelum membayar.',
                    style: TextStyle(
                      color: ListingColors.green,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactIcon(IconData icon) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: ListingColors.brandSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: ListingColors.brand, size: 20),
  );

  static String _contactLabel(ProfileContact contact) => switch (contact.type) {
    'instagram' => 'Instagram',
    'email' => 'Email',
    _ when (contact.value ?? '').isEmpty => 'Telepon',
    _ => 'Lainnya',
  };

  static IconData _contactIconData(ProfileContact contact) =>
      switch (contact.type) {
        'instagram' => Icons.camera_alt_outlined,
        'email' => Icons.mail_outline_rounded,
        _ => Icons.chat_bubble_outline_rounded,
      };

  static String _contactShort(ProfileContact? contact) {
    if (contact == null) return '—';
    return switch (contact.type) {
      'instagram' => 'IG',
      'email' => 'Email',
      _ when (contact.value ?? '').isEmpty => 'Telp',
      _ => 'Lain',
    };
  }

  Widget _segmented(Storefront store) {
    Widget segment(String value, String label) {
      final selected = _tab == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _selectTab(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                boxShadow: selected
                    ? const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? ListingColors.ink : ListingColors.muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ListingColors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          segment('dijual', 'Dijual · ${store.availableCount}'),
          segment('terjual', 'Terjual · ${store.soldCount}'),
        ],
      ),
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
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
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

final _cardDecoration = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: ListingColors.border),
);

/// Foto profil bulat; kalau kosong atau gagal dimuat, tampil inisial (mis. "NA").
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.url});

  final String name;
  final String url;

  String get _initials {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final letters = words.take(2).map((w) => w[0].toUpperCase()).join();
    return letters.isEmpty ? '?' : letters;
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Text(
        _initials,
        style: listingTitleStyle.copyWith(
          fontSize: 30,
          color: ListingColors.brand,
        ),
      ),
    );
    final uri = Uri.tryParse(url);
    final safe = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
    return Container(
      width: 96,
      height: 96,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: ListingColors.brandSoft,
        shape: BoxShape.circle,
      ),
      child: safe
          ? Image.network(
              url,
              fit: BoxFit.cover,
              semanticLabel: 'Foto profil $name',
              errorBuilder: (_, _, _) => fallback,
            )
          : fallback,
    );
  }
}
