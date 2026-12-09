import 'package:flutter/material.dart';

import '../profiles/services/account_deletion_recovery.dart';

import '../favorites/screens/favorites_page.dart';
import '../listings/models/listing_filter.dart';
import '../listings/screens/listing_catalog_page.dart';
import '../listings/screens/my_listings_page.dart';
import '../listings/services/listing_service.dart';
import '../sustainable_guides/screens/jurnal_page.dart';
import '../reports/screens/my_report_page.dart';
import 'beranda_page.dart';
import '../account/account_page.dart';
import '../sustainable_guides/screens/my_drafts_page.dart';

enum _Tab { beranda, katalog, jual, jurnal, akun }

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.listingService, this.deletionAdapter});

  /// Hanya tersedia setelah adapter login sesi Django terintegrasi.
  final AccountDeletionAdapter? deletionAdapter;

  /// Bisa diganti di test supaya tidak memanggil server sungguhan.
  final ListingService? listingService;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  _Tab _tab = _Tab.beranda;
  late final ListingService _listings =
      widget.listingService ?? ListingService();

  /// Filter yang diminta Beranda untuk tab Katalog.
  final _catalogRequest = ValueNotifier<ListingFilter?>(null);

  @override
  void dispose() {
    _catalogRequest.dispose();
    super.dispose();
  }

  void _browse(ListingFilter filter) {
    _catalogRequest.value = filter;
    _select(_Tab.katalog);
  }

  void _select(_Tab tab) {
    if (tab == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() => _tab = tab);
  }

  void _openFavorites() {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FavoritesPage(listingService: _listings),
      ),
    );
  }

  void _openOwnReports() {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MyReportsPage(session: _listings.session),
      ),
    );
  }

  void _openDrafts() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MyDraftsPage(session: _listings.session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _tab == _Tab.beranda,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(_Tab.beranda);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab.index,
          children: [
            BerandaPage(
              service: _listings,
              onBrowse: _browse,
              onOpenFavorites: _openFavorites,
              onOpenCatalog: () => _select(_Tab.katalog),
              onOpenJournal: () => _select(_Tab.jurnal),
              onOpenSell: () => _select(_Tab.jual),
            ),
            ListingCatalogPage(service: _listings, request: _catalogRequest),
            MyListingsPage(service: _listings),
            const JurnalPage(),
            Column(
              children: [
                Expanded(
                  child: AccountPage(
                    session: _listings.session,
                    deletionAdapter: widget.deletionAdapter,
                    onAccountDeleted: () => _select(_Tab.beranda),
                    onOpenJournal: () => _select(_Tab.jurnal),
                    onOpenListings: () => _select(_Tab.jual),
                    onOpenFavorites: _openFavorites,
                    onOpenReports: _openOwnReports,
                    onOpenDrafts: _openDrafts,
                  ),
                ),
              ],
            ),
          ],
        ),
        bottomNavigationBar: ColoredBox(
          color: Colors.white,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: NavigationBar(
                height: 72,
                backgroundColor: Colors.white,
                selectedIndex: _tab.index,
                onDestinationSelected: (index) => _select(_Tab.values[index]),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Beranda',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.grid_view_outlined),
                    selectedIcon: Icon(Icons.grid_view_rounded),
                    label: 'Katalog',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.add_rounded),
                    label: 'Jual',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: 'Jurnal',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Akun',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
