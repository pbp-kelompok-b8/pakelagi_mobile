import 'package:flutter/material.dart';

import '../core/api_session.dart';
import '../favorites/screens/favorites_page.dart';
import '../listings/models/listing_filter.dart';
import '../listings/screens/listing_catalog_page.dart';
import '../listings/screens/my_listings_page.dart';
import '../listings/services/listing_service.dart';
import '../sustainable_guides/screens/jurnal_page.dart';
import 'beranda_page.dart';
import 'akun_guest_view.dart';

enum _Tab { beranda, katalog, jual, jurnal, akun }

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.listingService});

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

  void _openModule(String title, String description) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: _ModulePreview(description: description),
        ),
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
                  child: ListenableBuilder(
                    listenable: ApiSession.instance,
                    builder: (_, _) => ApiSession.instance.isLoggedIn
                        ? _ModulePreview(
                            title: 'Profil dan Akun',
                            description: ApiSession.instance.profileComplete
                                ? 'Informasi profil dan pengaturan akun akan tampil di sini.'
                                : 'Kamu sudah masuk. Lengkapi nama tampilan untuk menjadi Member. Form profil belum tersedia.',
                          )
                        : AkunGuestView(
                            onOpenJournal: () => _select(_Tab.jurnal),
                          ),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _openFavorites,
                      icon: const Icon(Icons.favorite_border_rounded),
                      label: const Text('Favorit'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openModule(
                        'Laporan dan Moderasi',
                        'Pelaporan listing dan status laporan akan tersedia di sini.',
                      ),
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Laporan'),
                    ),
                  ],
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

class _ModulePreview extends StatelessWidget {
  const _ModulePreview({this.title, required this.description});

  final String? title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null) ...[
                Text(
                  title!,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
              ],
              Text(description, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
