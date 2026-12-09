import 'dart:math';

import 'package:flutter/material.dart';

import '../../account/login_page.dart';
import '../../account/register_page.dart';
import '../../core/api_session.dart';
import '../models/guide.dart';
import '../services/guide_api.dart';
import 'guide_detail_page.dart';
import 'my_drafts_page.dart';

const _ink = Color(0xFF1D1A16);
const _brand = Color(0xFFB04B25);
const _muted = Color(0xFF645C52);
const _tertiary = Color(0xFF847B6F);
const _border = Color(0xFFDDD4C5);
const _borderSubtle = Color(0xFFEBE4D8);
const _subtleBg = Color(0xFFF5F0E8);
const _green = Color(0xFF1F4535);
const _greenSubtle = Color(0xFFE7F0EA);

class JurnalPage extends StatefulWidget {
  const JurnalPage({super.key, this.api, this.session});

  final GuideApi? api;
  final ApiSession? session;

  @override
  State<JurnalPage> createState() => _JurnalPageState();
}

class _JurnalPageState extends State<JurnalPage> {
  late final ApiSession _session;
  late final GuideApi _api;
  late Future<List<Guide>> _guidesFuture;

  // Cache 3 panduan acak untuk bagian "Pilihan editor" agar urutannya stabil
  // saat widget rebuild (mis. ketika pengguna mengetik di kolom pencarian).
  List<Guide> _featuredGuides = const [];

  GuideCategory _selectedCategory = GuideCategory.all;
  bool _isSearching = false;
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? ApiSession.instance;
    _api = widget.api ?? GuideApi(session: _session);
    _guidesFuture = _fetchGuides();
  }

  /// Mengambil daftar panduan terbit sesuai kategori aktif sekaligus memilih
  /// 3 panduan secara acak untuk carousel "Pilihan editor" pada tab "Semua".
  Future<List<Guide>> _fetchGuides() async {
    final guides = await _api.getPublishedGuides(
      category: _selectedCategory.apiValue,
    );

    if (_selectedCategory.apiValue == null && guides.isNotEmpty) {
      // Salin list sebelum diacak agar urutan terbaru dari backend tidak berubah.
      final pool = List<Guide>.of(guides)..shuffle(Random());
      _featuredGuides = pool.take(3).toList();
    } else {
      _featuredGuides = const [];
    }

    return guides;
  }

  Future<void> _reload() async {
    final future = _fetchGuides();
    setState(() {
      _guidesFuture = future;
    });
    // Tangkap error di sini agar RefreshIndicator selesai normal; state error
    // tetap ditangani oleh FutureBuilder.
    try {
      await future;
    } catch (_) {}
  }

  void _selectCategory(GuideCategory category) {
    if (category.label == _selectedCategory.label) return;
    setState(() {
      _selectedCategory = category;
      _guidesFuture = _fetchGuides();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Guide> _applySearchFilter(List<Guide> guides) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return guides;
    return guides.where((guide) {
      return guide.title.toLowerCase().contains(q) ||
          guide.ringkasan.toLowerCase().contains(q) ||
          guide.displayCategory.toLowerCase().contains(q);
    }).toList();
  }

  void _openDetail(Guide guide, List<Guide> allGuides) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GuideDetailPage(
          guide: guide,
          relatedGuides: allGuides,
          api: _api,
          session: _session,
        ),
      ),
    );
  }

  /// Membuka halaman draf pengguna. Jika sesi belum login, arahkan terlebih
  /// dahulu ke `LoginPage` (dengan opsi pindah ke `RegisterPage`) lalu lanjut
  /// ke `MyDraftsPage` setelah autentikasi sukses.
  Future<void> _openDrafts() async {
    if (!_session.isLoggedIn) {
      final loggedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (loginContext) => LoginPage(
            session: _session,
            onLoggedIn: () => Navigator.pop(loginContext, true),
            onRegister: () async {
              final registered = await Navigator.push<bool>(
                loginContext,
                MaterialPageRoute(
                  builder: (registerContext) => RegisterPage(
                    session: _session,
                    onRegistered: () => Navigator.pop(registerContext, true),
                    onLogin: () => Navigator.pop(registerContext, false),
                  ),
                ),
              );
              if (loginContext.mounted && registered == true) {
                Navigator.pop(loginContext, true);
              }
            },
          ),
        ),
      );
      if (!mounted || loggedIn != true) return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MyDraftsPage(api: _api, session: _session),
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
            color: _brand,
            onRefresh: _reload,
            child: FutureBuilder<List<Guide>>(
              future: _guidesFuture,
              builder: (context, snapshot) {
                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(child: _header()),
                    if (_isSearching) SliverToBoxAdapter(child: _searchBar()),
                    SliverToBoxAdapter(child: _subtitle()),
                    SliverToBoxAdapter(child: _categoryChips()),
                    ..._buildContentSlivers(snapshot),
                    SliverToBoxAdapter(child: _contributeBanner()),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildContentSlivers(AsyncSnapshot<List<Guide>> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 64),
            child: Center(child: CircularProgressIndicator(color: _brand)),
          ),
        ),
      ];
    }

    if (snapshot.hasError) {
      final err = snapshot.error;
      final message = err is ApiException
          ? err.message
          : 'Gagal memuat panduan. Silakan coba lagi.';
      return [SliverToBoxAdapter(child: _errorState(message))];
    }

    final allGuides = snapshot.data ?? const <Guide>[];
    final filtered = _applySearchFilter(allGuides);

    // Tampilkan 3 artikel acak di "Pilihan editor" saat melihat tab "Semua"
    // tanpa kata kunci pencarian. Bagian "Terbaru" tetap memuat daftar penuh
    // urut terbaru agar tidak kosong saat total artikel <= 3.
    final showFeatured =
        _query.trim().isEmpty &&
        _selectedCategory.apiValue == null &&
        _featuredGuides.isNotEmpty;

    return [
      if (showFeatured)
        SliverToBoxAdapter(
          child: _featuredSection(_featuredGuides, allGuides),
        ),
      SliverToBoxAdapter(child: _latestSection(filtered, allGuides)),
    ];
  }

  Widget _errorState(String message) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 48),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_rounded, size: 36, color: _tertiary),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.45,
            color: _muted,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _ink,
            foregroundColor: Colors.white,
          ),
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Jurnal',
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 26,
              fontWeight: FontWeight.w600,
              height: 1.25,
              color: _ink,
            ),
          ),
        ),
        IconButton.filledTonal(
          tooltip: _isSearching ? 'Tutup pencarian' : 'Cari panduan',
          style: IconButton.styleFrom(
            backgroundColor: _subtleBg,
            minimumSize: const Size(40, 40),
          ),
          onPressed: () {
            setState(() {
              _isSearching = !_isSearching;
              if (!_isSearching) {
                _query = '';
                _searchController.clear();
              }
            });
          },
          icon: Icon(
            _isSearching ? Icons.close_rounded : Icons.search_rounded,
            size: 20,
            color: _ink,
          ),
        ),
      ],
    ),
  );

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: TextField(
      controller: _searchController,
      autofocus: true,
      onChanged: (value) => setState(() => _query = value),
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        hintText: 'Cari panduan perawatan atau perbaikan...',
        hintStyle: const TextStyle(color: Color(0xFFA49B8E), fontSize: 14),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        prefixIcon: const Icon(Icons.search_rounded, size: 20, color: _muted),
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
  );

  Widget _subtitle() => const Padding(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
    child: Text(
      'Panduan merawat, memperbaiki, dan memakai ulang pakaian — dari komunitas, dikurasi moderator.',
      style: TextStyle(fontSize: 14, height: 1.45, color: _muted),
    ),
  );

  Widget _categoryChips() => SizedBox(
    height: 36,
    child: ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      scrollDirection: Axis.horizontal,
      itemCount: GuideCategory.filterOptions.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final option = GuideCategory.filterOptions[index];
        final selected = option.label == _selectedCategory.label;
        return _TapSurface(
          color: selected ? _ink : Colors.white,
          radius: 999,
          border: selected ? null : _border,
          onTap: () => _selectCategory(option),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                option.label,
                style: TextStyle(
                  fontSize: 12,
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

  Widget _featuredSection(List<Guide> articles, List<Guide> allGuides) =>
      Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Pilihan editor',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 332,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: articles.length,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (context, index) =>
                    _featuredCard(articles[index], allGuides),
              ),
            ),
          ],
        ),
      );

  Widget _featuredCard(Guide article, List<Guide> allGuides) => SizedBox(
    width: 288,
    child: _TapSurface(
      radius: 20,
      onTap: () => _openDetail(article, allGuides),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _guideImage(article.imageUrl, width: 288, height: 192),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _greenSubtle,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              article.displayCategory,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _green,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            article.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.3,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            article.ringkasan,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 13, color: _tertiary),
              const SizedBox(width: 4),
              Text(
                article.readTimeLabel,
                style: const TextStyle(fontSize: 12, color: _tertiary),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _latestSection(List<Guide> articles, List<Guide> allGuides) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Terbaru',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        const SizedBox(height: 4),
        if (articles.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'Belum ada panduan untuk kategori atau pencarian ini.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: _muted),
              ),
            ),
          )
        else
          ...List.generate(articles.length, (index) {
            final isLast = index == articles.length - 1;
            return _compactArticleRow(
              articles[index],
              allGuides,
              showDivider: !isLast,
            );
          }),
      ],
    ),
  );

  Widget _compactArticleRow(
    Guide article,
    List<Guide> allGuides, {
    required bool showDivider,
  }) => Container(
    decoration: BoxDecoration(
      border: showDivider
          ? const Border(bottom: BorderSide(color: _borderSubtle))
          : null,
    ),
    child: _TapSurface(
      radius: 12,
      onTap: () => _openDetail(article, allGuides),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _guideImage(article.imageUrl, width: 80, height: 80),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    article.displayCategory.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: _green,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    article.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    article.readTimeLabel,
                    style: const TextStyle(fontSize: 12, color: _tertiary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _contributeBanner() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      decoration: BoxDecoration(
        color: _green,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Punya tips merawat pakaian?',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kirim draf, moderator meninjaunya.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _TapSurface(
            color: Colors.white,
            border: _border,
            radius: 999,
            onTap: _openDrafts,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_outlined, size: 15, color: _ink),
                  SizedBox(width: 6),
                  Text(
                    'Tulis',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _guideImage(
    String imageUrl, {
    required double width,
    required double height,
  }) {
    if (imageUrl.trim().isEmpty) {
      return _imagePlaceholder(width: width, height: height);
    }
    return Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          width: width,
          height: height,
          color: _subtleBg,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: _brand),
          ),
        );
      },
      errorBuilder: (_, _, _) =>
          _imagePlaceholder(width: width, height: height),
    );
  }

  Widget _imagePlaceholder({required double width, required double height}) =>
      Container(
        width: width,
        height: height,
        color: _subtleBg,
        alignment: Alignment.center,
        child: const Icon(Icons.menu_book_outlined, color: _tertiary),
      );
}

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