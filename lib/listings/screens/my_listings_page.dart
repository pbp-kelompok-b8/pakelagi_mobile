import 'package:flutter/material.dart';

import '../../chats/screens/chat_list_page.dart';
import '../../chats/services/chat_service.dart';
import '../../core/api_session.dart';
import '../../orders/screens/cart_page.dart';
import '../../orders/screens/orders_page.dart';
import '../../orders/services/order_service.dart';
import '../models/listing.dart';
import '../services/listing_service.dart';
import '../widgets/listing_card.dart';
import '../widgets/listing_login_sheet.dart';
import '../widgets/listing_style.dart';
import 'listing_detail_page.dart';
import 'listing_form_page.dart';
import 'moderation_page.dart';

/// Tab Jual: pasang listing baru dan kelola "Listing saya".
/// Endpoint ini khusus member (login + profil lengkap), jadi tamu melihat
/// ajakan masuk dulu.
class MyListingsPage extends StatelessWidget {
  const MyListingsPage({super.key, required this.service});

  final ListingService service;

  @override
  Widget build(BuildContext context) {
    final session = service.session;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) {
              if (!session.isLoggedIn) return _GuestGate(session: session);
              if (!session.profileComplete) {
                return _ProfileGate(service: service);
              }
              return _MineView(
                key: ValueKey(session.account?.id),
                service: service,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 403 karena profil belum lengkap -> gerbang profil; selain itu sesi di
/// server sudah habis, jadi sesi lokal dihapus dan tampil ajakan masuk.
void _handleForbidden(ApiSession session, ApiException error) {
  if (error.isProfileIncomplete) {
    session.setProfileComplete(false);
  } else {
    session.logout();
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.subtitle, this.trailing});

  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pasang Listing', style: listingTitleStyle),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  color: ListingColors.muted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class _GuestGate extends StatelessWidget {
  const _GuestGate({required this.session});

  final ApiSession session;

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      const _Header(
        subtitle:
            'Jual pakaian yang sudah tidak kamu pakai, biar dipakai lagi.',
      ),
      ListingMessage(
        icon: Icons.storefront_outlined,
        title: 'Masuk untuk mulai berjualan',
        message:
            'Kamu perlu masuk dengan akun Pakelagi berprofil lengkap untuk '
            'memasang dan mengelola listing.',
        actionLabel: 'Masuk',
        onAction: () => showListingLoginSheet(context, session),
      ),
    ],
  );
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate({required this.service});

  final ListingService service;

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  bool _checking = false;

  // Profil dilengkapi di modul Akun atau web. Cek ulang lewat endpoint
  // listing saya: 200 berarti profil sudah lengkap, 403 berarti belum.
  Future<void> _check() async {
    setState(() => _checking = true);
    try {
      await widget.service.fetchMine();
      widget.service.session.setProfileComplete(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _checking = false);
      if (e.statusCode == 403 && !e.isProfileIncomplete) {
        // Sesi sudah tidak berlaku; kembali ke ajakan masuk.
        _handleForbidden(widget.service.session, e);
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              e.statusCode == 403 ? 'Profil kamu belum lengkap.' : e.message,
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      _Header(
        subtitle: 'Halo, ${widget.service.session.account?.username ?? ''}.',
        trailing: _LogoutButton(session: widget.service.session),
      ),
      ListingMessage(
        icon: Icons.badge_outlined,
        title: 'Lengkapi profil dulu',
        message:
            'Isi nama tampilan di profilmu (tab Akun atau situs web) sebelum '
            'memasang listing.',
        actionLabel: _checking ? 'Memeriksa...' : 'Sudah, cek lagi',
        onAction: _checking ? null : _check,
      ),
    ],
  );
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton({required this.session});

  final ApiSession session;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Menu akun',
    icon: const Icon(Icons.more_vert_rounded),
    onSelected: (_) => session.logout(),
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'logout', child: Text('Keluar')),
    ],
  );
}

class _MineView extends StatefulWidget {
  const _MineView({super.key, required this.service});

  final ListingService service;

  @override
  State<_MineView> createState() => _MineViewState();
}

class _MineViewState extends State<_MineView> {
  final _scroll = ScrollController();
  MineTab _tab = MineTab.semua;
  final List<Listing> _items = [];
  Map<String, int> _counts = const {};
  int _page = 0;
  bool _hasNext = false;
  bool _loading = false;
  ApiException? _error;
  ApiException? _moreError;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _reload();
    // Menu Moderasi hanya untuk moderator; cukup dicek sekali per sesi.
    widget.service.refreshModeratorStatus();
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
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
      final page = await widget.service.fetchMine(tab: _tab);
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScroll();
      });
    } on ApiException catch (e) {
      if (!mounted || generation != _generation) return;
      // Sesi habis atau profil berubah: kembalikan ke gerbang yang sesuai.
      if (e.statusCode == 403) {
        _handleForbidden(widget.service.session, e);
        return;
      }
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
      final page = await widget.service.fetchMine(tab: _tab, page: _page + 1);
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

  void _selectTab(MineTab tab) {
    if (tab == _tab) return;
    _tab = tab;
    _reload();
  }

  Future<void> _create() async {
    final created = await Navigator.of(context).push<ListingDetail>(
      MaterialPageRoute(
        builder: (_) => ListingFormPage(service: widget.service),
      ),
    );
    if (created == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${created.title}" sudah terbit di katalog.'),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Lihat',
            onPressed: () => _openDetail(created.id),
          ),
        ),
      );
    _reload();
  }

  Future<void> _openDetail(int id) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailPage(listingId: id, service: widget.service),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final username = widget.service.session.account?.username ?? '';
    return RefreshIndicator(
      onRefresh: _reload,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _Header(
              subtitle: 'Kelola listing milikmu, $username.',
              trailing: _LogoutButton(session: widget.service.session),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ListingColors.brand,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _create,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Pasang listing baru'),
              ),
            ),
          ),
          SliverToBoxAdapter(child: _shortcuts()),
          SliverToBoxAdapter(child: _tabs()),
          ..._results(),
        ],
      ),
    );
  }

  /// Pintasan ke fitur lain modul listing. Moderasi hanya untuk moderator.
  Widget _shortcuts() => ListenableBuilder(
    listenable: widget.service.session,
    builder: (context, _) {
      final orders = OrderService(widget.service.session);
      final items = <(IconData, String, VoidCallback)>[
        (
          Icons.shopping_bag_outlined,
          'Keranjang',
          () => _open(CartPage(service: orders)),
        ),
        (
          Icons.receipt_long_outlined,
          'Pesanan',
          () => _open(OrdersPage(service: orders)),
        ),
        (
          Icons.chat_bubble_outline_rounded,
          'Chat',
          () =>
              _open(ChatListPage(service: ChatService(widget.service.session))),
        ),
        if (widget.service.session.isModerator)
          (
            Icons.shield_outlined,
            'Moderasi',
            () => _open(ModerationPage(service: widget.service)),
          ),
      ];
      if (items.isEmpty) return const SizedBox.shrink();
      // Wrap (bukan list horizontal) supaya semua pintasan selalu terlihat.
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (icon, label, onTap) in items)
              ActionChip(
                avatar: Icon(icon, size: 18, color: ListingColors.ink),
                label: Text(label),
                backgroundColor: Colors.white,
                side: const BorderSide(color: ListingColors.border),
                shape: const StadiumBorder(),
                onPressed: onTap,
              ),
          ],
        ),
      );
    },
  );

  Widget _tabs() => SizedBox(
    height: 52,
    child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      scrollDirection: Axis.horizontal,
      itemCount: MineTab.values.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final tab = MineTab.values[index];
        final selected = tab == _tab;
        final count = _counts[tab.countKey];
        return ChoiceChip(
          label: Text(count == null ? tab.label : '${tab.label} ($count)'),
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
          onSelected: (_) => _selectTab(tab),
        );
      },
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
        child = ListingMessage(
          icon: Icons.wifi_off_rounded,
          title: 'Listing gagal dimuat',
          message: _error!.message,
          actionLabel: 'Coba lagi',
          onAction: _reload,
        );
      } else {
        child = ListingMessage(
          icon: Icons.checkroom_outlined,
          title: _tab == MineTab.semua
              ? 'Belum ada listing'
              : 'Tidak ada listing ${_tab.label.toLowerCase()}',
          message: _tab == MineTab.semua
              ? 'Pasang pakaian pertamamu supaya bisa dipakai lagi orang lain.'
              : 'Listing dengan status ini akan muncul di sini.',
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
                  showStatus: true,
                  onTap: () => _openDetail(_items[index].id),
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
                : const SizedBox.square(dimension: 24),
          ),
        ),
      ),
    ];
  }
}
