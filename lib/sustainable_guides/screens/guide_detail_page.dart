import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
// services.dart dibutuhkan untuk akses Clipboard (salin tautan saat tombol Share diklik)
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_config.dart';
import '../../core/api_session.dart';
import '../../profiles/screens/public_profile_page.dart';
import '../models/guide.dart';
import '../services/guide_api.dart';

// `const` = nilai konstan yang sudah pasti saat compile time (lebih hemat memori).
// Awalan `_` = private, hanya bisa dipakai di dalam file guide_detail_page.dart ini.
// Format warna Flutter: 0x + Opacity (FF = 100% solid) + Kode Hex RGB.
const _bgApp = Color(0xFFFBF8F3);
const _ink = Color(0xFF1D1A16);
const _brand = Color(0xFFB04B25);
const _brandSoft = Color(0xFFF7DCCD);
const _brandSubtle = Color(0xFFFCEFE8);
const _muted = Color(0xFF645C52);
const _tertiary = Color(0xFF847B6F);
const _borderSubtle = Color(0xFFECE5D9);
const _subtleBg = Color(0xFFF5F0E8);
const _greenText = Color(0xFF2F6A4F);
const _greenSubtle = Color(0xFFEAF2EC);

// StatefulWidget dipakai karena data di halaman ini bisa berubah setelah dibuka:
// - data artikel bisa diperbarui dari API (refresh)
// - status loading (_isRefreshing) berubah dari true ke false
class GuideDetailPage extends StatefulWidget {
  // Constructor widget:
  // - `required this.guide` = wajib dikirim saat membuka halaman ini
  // - `this.relatedGuides = const []` = opsional, kalau tidak dikirim default-nya list kosong
  // - `this.api` & `this.session` = opsional (nullable), mendukung dependency injection untuk unit test
  const GuideDetailPage({
    super.key,
    required this.guide,
    this.relatedGuides = const [],
    this.api,
    this.session,
  });

  // `final` = nilainya cuma diisi sekali di constructor dan tidak bisa diubah lagi.
  final Guide guide;
  final List<Guide> relatedGuides;
  // Tanda `?` setelah tipe (`GuideApi?`) artinya variabel ini boleh bernilai `null`.
  final GuideApi? api;
  final ApiSession? session;

  @override
  State<GuideDetailPage> createState() => _GuideDetailPageState();
}

// Kelas State inilah yang menyimpan data yang bisa berubah-ubah dan me-render UI.
class _GuideDetailPageState extends State<GuideDetailPage> {
  // `late` = variabel pasti diinisialisasi di initState sebelum digunakan.
  late final ApiSession _session;
  late final GuideApi _api;
  late Guide _guide;
  late List<Guide> _relatedGuides;
  bool _isRefreshing = false;
  String _authorAvatarUrl = '';

  // Akun admin ("Tim Pakelagi") tidak memiliki halaman profil publik, sehingga
  // navigasi profil hanya diaktifkan untuk penulis member yang memiliki ID.
  bool get _canOpenAuthorProfile =>
      _guide.author != null && _guide.authorName != 'Tim Pakelagi';

  // `initState()` dipanggil OTOMATIS tepat 1 kali saat halaman pertama kali dibuat.
  // Tempat yang tepat untuk menyiapkan data awal & memanggil API pertama kali.
  @override
  void initState() {
    super.initState();

    // `widget.xxx` digunakan untuk mengambil properti milik kelas `GuideDetailPage` di atas.
    // Operator `??`: kalau `widget.api` tidak null, pakai itu; kalau null, buat `GuideApi()` baru.
    _session = widget.session ?? ApiSession.instance;
    _api = widget.api ?? GuideApi(session: _session);
    _guide = widget.guide;

    // Filter daftar rekomendasi:
    // `.where(...)` -> saring semua item yang id-nya BUKAN artikel yang sedang dibaca
    // `.take(3)`    -> ambil maksimal 3 item saja
    // `.toList()`   -> ubah hasil Iterable menjadi List biasa
    _relatedGuides = widget.relatedGuides
        .where((item) => item.id != _guide.id)
        .take(3)
        .toList();

    // Langsung ambil versi terbaru dari server di background (tanpa bikin layar kosong dulu)
    _loadFreshDetail();
    _loadAuthorAvatar();
    // Kalau halaman ini dibuka tanpa kiriman daftar rekomendasi, ambil dari API
    if (_relatedGuides.isEmpty) {
      _loadRelatedGuides();
    }
  }

  // `Future<void>` + `async` menandakan fungsi ini berjalan asinkron (menunggu respon jaringan).
  Future<void> _loadFreshDetail() async {
    final id = _guide.id;
    // Guard clause: kalau artikel tidak punya id (null), langsung berhenti.
    if (id == null) return;

    // `setState(...)` memberi tahu Flutter untuk merender ulang UI.
    setState(() => _isRefreshing = true);
    try {
      // `await` = tunggu sampai request ke server selesai baru lanjut ke baris berikutnya.
      final fresh = await _api.getGuideDetail(id);

      // Pastikan State masih terpasang di widget tree setelah `await` sebelum memanggil `setState`.
      if (!mounted) return;
      setState(() => _guide = fresh);
    } on ApiException {
      // `on ApiException` hanya menangkap error dari API (bukan bug kode lain).
      // Di sini sengaja tidak ditampilkan error penuh karena data awal `_guide` sudah tampil.
    } finally {
      // Blok `finally` SELALU dijalankan, baik try berhasil maupun masuk catch/on.
      // Cocok untuk mematikan indikator loading.
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _loadAuthorAvatar() async {
    final authorId = _guide.author;
    // Admin ("Tim Pakelagi") memang sengaja pakai inisial "TP" & biasanya tidak punya Profile.
    if (authorId == null || _guide.authorName == 'Tim Pakelagi') return;

    try {
      final url = await _api.getAuthorAvatarUrl(authorId);
      // Cek `mounted` karena proses melewati `await`.
      if (!mounted) return;
      // Hanya gambar ulang UI jika URL-nya berbeda dari state saat ini.
      if (url != _authorAvatarUrl) {
        setState(() => _authorAvatarUrl = url);
      }
    } on ApiException {
      // Jika 404 (penulis belum melengkapi profil) atau jaringan error,
      // biarkan `_authorAvatarUrl` tetap kosong agar otomatis menampilkan inisial.
    }
  }

  Future<void> _loadRelatedGuides() async {
    try {
      final all = await _api.getPublishedGuides();
      if (!mounted) return;
      setState(() {
        _relatedGuides = all
            .where((item) => item.id != _guide.id)
            .take(3)
            .toList();
      });
    } on ApiException {
      // Abaikan diam-diam jika gagal memuat bagian "Baca juga".
    }
  }

  // Dipanggil oleh RefreshIndicator ketika user menarik layar ke bawah (pull-to-refresh).
  Future<void> _reload() async {
    await Future.wait([
      _loadFreshDetail(),
      _loadAuthorAvatar(),
      if (_relatedGuides.isEmpty) _loadRelatedGuides(),
    ]);
  }

  Future<void> _shareGuide() async {
    final id = _guide.id;
    // Ternary operator `? :`:
    // Jika `id != null` -> pakai URL detail `/guides/$id/`, selain itu pakai `/guides/`.
    final url = id != null
        ? '${ApiConfig.baseUrl}/guides/$id/'
        : '${ApiConfig.baseUrl}/guides/';

    // Menyalin teks ke clipboard HP/browser
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;

    // Cascade operator `..`:
    // Ambil objek ScaffoldMessenger sekali saja, lalu panggil hideCurrentSnackBar()
    // DAN langsung panggil showSnackBar() pada objek yang sama.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Tautan panduan disalin ke clipboard.'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
  }

  // Membuka halaman profil publik penulis di modul `profiles`.
  void _openAuthorProfile() {
    if (!_canOpenAuthorProfile) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicProfilePage(
          session: _session,
          userId: _guide.author!,
        ),
      ),
    );
  }

  void _openRelated(Guide target) {
    // Spread operator `...`:
    // Membongkar hasil `.where(...)` agar langsung menjadi elemen-elemen di dalam list `nextRelated`
    // bersama `_guide` (artikel saat ini) di posisi pertama.
    final nextRelated = [
      _guide,
      ..._relatedGuides.where((g) => g.id != target.id),
    ];

    // `Navigator.push` menumpuk halaman detail baru di atas halaman saat ini.
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GuideDetailPage(
          guide: target,
          relatedGuides: nextRelated,
          api: _api,
          session: _session,
        ),
      ),
    );
  }

  // `build()` adalah method yang dipanggil setiap kali Flutter perlu menggambar UI halaman.
  @override
  Widget build(BuildContext context) {
    final hasImage = _guide.imageUrl.trim().isNotEmpty;

    // `Scaffold` menyediakan kerangka dasar satu layar penuh (background, snackbar, dll).
    return Scaffold(
      backgroundColor: _bgApp,
      // `Center` + `ConstrainedBox(maxWidth: 600)` menjaga tampilan tetap rapi dan tidak
      // terlalu melebar saat dibuka di layar besar (Chrome/tablet).
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          // `RefreshIndicator` memberi fitur tarik-ke-bawah untuk refresh.
          child: RefreshIndicator(
            color: _brand,
            onRefresh: _reload,
            // `CustomScrollView` dipakai supaya semua bagian halaman bisa di-scroll mulus.
            // `AlwaysScrollableScrollPhysics` memastikan layar tetap bisa ditarik untuk refresh
            // meskipun isi artikelnya pendek.
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Anak dari CustomScrollView harus berupa "Sliver".
              // `SliverToBoxAdapter` adalah pembungkus agar widget biasa bisa masuk ke CustomScrollView.
              slivers: [
                SliverToBoxAdapter(child: _heroHeader(hasImage: hasImage)),

                // Collection `if`: garis loading tipis di bawah gambar hanya dirender saat `_isRefreshing == true`.
                if (_isRefreshing)
                  const SliverToBoxAdapter(
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      color: _brand,
                      backgroundColor: Colors.transparent,
                    ),
                  ),

                SliverToBoxAdapter(child: _articleBody()),

                // Bagian "Baca juga" hanya muncul jika ada artikel lain.
                if (_relatedGuides.isNotEmpty)
                  SliverToBoxAdapter(child: _relatedSection()),

                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Bagian gambar atas (Hero) beserta tombol Back & Share yang melayang di atasnya.
  Widget _heroHeader({required bool hasImage}) {
    // Mengambil tinggi status bar HP (jam, sinyal, notch) supaya tombol melayang tidak tertutup notch.
    final topPadding = MediaQuery.paddingOf(context).top;
    // Ternary `? :`: kalau ada gambar tingginya 320, kalau tidak ada cukup 120 + tinggi status bar.
    final headerHeight = hasImage ? 320.0 : 120.0 + topPadding;

    return SizedBox(
      height: headerHeight,
      width: double.infinity,
      // `Stack` menumpuk widget dari belakang ke depan (elemen pertama di paling bawah).
      child: Stack(
        fit: StackFit.expand, // Paksa child non-Positioned mengisi penuh ukuran SizedBox
        children: [
          // Lapisan 1 (paling belakang): Gambar dari internet atau placeholder
          if (hasImage)
            Image.network(
              _guide.imageUrl,
              fit: BoxFit.cover, // Potong proporsional agar penuh tanpa gepeng
              // `loadingBuilder` dipanggil selama gambar masih diunduh
              loadingBuilder: (context, child, progress) {
                // Jika `progress == null`, artinya gambar sudah selesai dimuat -> tampilkan `child` (gambarnya)
                if (progress == null) return child;
                return Container(
                  color: _borderSubtle,
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _brand,
                  ),
                );
              },
              // `errorBuilder` dipanggil jika URL gambar rusak / gagal dimuat.
              // `(_, _, _)` mengabaikan 3 parameter (context, error, stackTrace) karena tidak dipakai.
              errorBuilder: (_, _, _) => _heroPlaceholder(),
            )
          else
            _heroPlaceholder(),

          // Lapisan 2: Gradasi gelap tipis di bagian atas agar tombol putih tetap kontras
          if (hasImage)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topPadding + 72,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x401D1A16), Colors.transparent],
                  ),
                ),
              ),
            ),

          // Lapisan 3 (paling depan): Tombol Back di kiri & Share di kanan
          Positioned(
            top: topPadding + 12,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _floatingActionButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Kembali',
                  // `maybePop` aman dipanggil bahkan kalau tidak ada halaman sebelumnya di stack
                  onTap: () => Navigator.maybePop(context),
                ),
                _floatingActionButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Bagikan panduan',
                  onTap: _shareGuide,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Arrow syntax `=>`: fungsi 1 baris yang langsung mengembalikan widget Container.
  Widget _heroPlaceholder() => Container(
    color: _borderSubtle,
    alignment: Alignment.center,
    child: const Icon(
      Icons.menu_book_outlined,
      size: 48,
      color: _tertiary,
    ),
  );

  // Tombol bulat putih dengan efek bayangan dan ripple sentuh (`InkWell`).
  Widget _floatingActionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) => Tooltip(
    message: tooltip,
    // `InkWell` butuh pembungkus `Material` agar animasi ripple-nya terlihat.
    child: Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: const Color(0x261D1A15),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20, color: _ink),
        ),
      ),
    ),
  );

  // Bagian inti artikel: badge kategori, judul, info penulis, kotak ringkasan, dan isi Markdown.
  Widget _articleBody() {
    // Pakai `datePublished`; jika null (mis. melihat draf belum terbit), jatuh ke `dateSubmitted` via `??`.
    final dateText = _formatDate(_guide.datePublished ?? _guide.dateSubmitted);
    // Ternary `? :`: gabungkan tanggal + waktu baca kalau tanggalnya ada.
    final metaLine = dateText != null
        ? '$dateText · ${_guide.readTimeLabel}'
        : _guide.readTimeLabel;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, // Rata kiri semua elemen di dalam Column
        children: [
          // 1. Badge kategori (pill hijau lembut)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _greenSubtle,
              borderRadius: BorderRadius.circular(999), // 999 bikin ujungnya bulat penuh (pill)
            ),
            child: Row(
              // `MainAxisSize.min` membuat Row hanya selebar isinya, bukan selebar layar.
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.eco_outlined, size: 12, color: _greenText),
                const SizedBox(width: 4),
                Text(
                  _guide.displayCategory,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _greenText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Judul besar artikel
          Text(
            _guide.title,
            style: const TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 30,
              fontWeight: FontWeight.w600,
              height: 1.19,
              letterSpacing: -0.4,
              color: _ink,
            ),
          ),
          const SizedBox(height: 10),

          // 3. Baris identitas penulis (avatar + nama + tanggal & waktu baca).
          // Dapat diketuk untuk membuka `PublicProfilePage` khusus penulis member.
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _canOpenAuthorProfile ? _openAuthorProfile : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    _authorAvatar(),
                    const SizedBox(width: 10),
                    // `Expanded` membuat Column teks mengambil sisa lebar Row agar tidak overflow jika nama panjang.
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _guide.authorName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                              color: _ink,
                            ),
                          ),
                          Text(
                            metaLine,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: _tertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_canOpenAuthorProfile)
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: _tertiary,
                      ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Kotak ringkasan.
          // Menyisipkan jarak dan Container sekaligus saat ringkasan tidak kosong.
          if (_guide.ringkasan.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: _brandSubtle,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _guide.ringkasan,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: _ink,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),

          // 5. Isi panduan hasil parsing Markdown (kelas custom di bawah file ini)
          _GuideMarkdownBody(markdown: _guide.konten),
        ],
      ),
    );
  }

  // Menampilkan foto profil bulat jika `_authorAvatarUrl` tersedia.
  // Jika kosong, masih mengunduh, atau link gambar error -> fallback ke lingkaran inisial.
  Widget _authorAvatar() {
    // Nested function (fungsi di dalam fungsi) supaya widget lingkaran inisial
    // tidak perlu ditulis berulang di 3 kondisi berbeda.
    Widget initialsFallback() => Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: _brandSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        _initials(_guide.authorName),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _brand,
        ),
      ),
    );

    // Kalau belum ada URL foto profil, langsung tampilkan inisial.
    if (_authorAvatarUrl.isEmpty) {
      return initialsFallback();
    }

    // `ClipOval` memotong widget kotak (`Image.network`) menjadi lingkaran sempurna.
    return ClipOval(
      child: Image.network(
        _authorAvatarUrl,
        width: 32,
        height: 32,
        fit: BoxFit.cover,
        // Ternary `? :`:
        // - `progress == null` artinya unduhan selesai -> tampilkan `child` (fotonya).
        // - Selain itu (masih mengunduh) -> tampilkan inisial dulu biar tidak kosong.
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : initialsFallback(),
        // Jika URL gambar rusak / gagal diakses -> mundur ke inisial huruf.
        errorBuilder: (_, _, _) => initialsFallback(),
      ),
    );
  }

  // Bagian "Baca juga" di bawah artikel.
  Widget _relatedSection() => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: _borderSubtle)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Baca juga',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
            color: _ink,
          ),
        ),
        const SizedBox(height: 6),

        // Spread operator `...` membongkar list widget hasil `List.generate`
        // agar setiap baris rekomendasi menjadi child langsung dari Column.
        ...List.generate(_relatedGuides.length, (index) {
          final article = _relatedGuides[index];
          final isLast = index == _relatedGuides.length - 1;

          return Container(
            decoration: BoxDecoration(
              // Ternary `? :`: item terakhir tidak perlu garis pemisah di bawahnya (`null`).
              border: isLast
                  ? null
                  : const Border(bottom: BorderSide(color: _borderSubtle)),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openRelated(article),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      // `ClipRRect` memotong sudut gambar menjadi melengkung (rounded)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _thumbnail(article.imageUrl),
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
                                letterSpacing: 0.8,
                                color: _greenText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              article.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis, // Tampilkan "..." jika lebih dari 2 baris
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              article.readTimeLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _tertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    ),
  );

  Widget _thumbnail(String url) {
    if (url.trim().isEmpty) {
      return Container(
        width: 80,
        height: 80,
        color: _subtleBg,
        alignment: Alignment.center,
        child: const Icon(Icons.menu_book_outlined, color: _tertiary),
      );
    }
    return Image.network(
      url,
      width: 80,
      height: 80,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        width: 80,
        height: 80,
        color: _subtleBg,
        alignment: Alignment.center,
        child: const Icon(Icons.menu_book_outlined, color: _tertiary),
      ),
    );
  }

  // `static` = helper murni yang tidak butuh mengakses `this` atau state widget.
  // Mengambil 2 huruf inisial dari nama penulis (contoh: "Rafif A." -> "RA", "Burhan" -> "BU").
  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+')) // Pecah berdasarkan spasi (termasuk spasi ganda)
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'TP';
    if (parts.length == 1) {
      final word = parts.first;
      return word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  // Mengubah DateTime menjadi format singkat Indonesia, misal: "12 Okt 2026".
  static String? _formatDate(DateTime? date) {
    if (date == null) return null;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    // `date.month` dimulai dari 1 (Januari), sedangkan index List dimulai dari 0 -> pakai `date.month - 1`.
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

/// Renderer Markdown native Flutter yang diselaraskan dengan
/// `sustainableguides/rendering.py` di backend Django (heading, nl2br,
/// blockquote, list, garis pemisah, fenced code block, tabel, gambar, serta
/// format inline termasuk tautan aktif dengan allowlist http/https/mailto).
/// Menggunakan widget `Text`/`TextSpan` tanpa eksekusi HTML sehingga aman dari XSS.
class _GuideMarkdownBody extends StatefulWidget {
  const _GuideMarkdownBody({required this.markdown});

  final String markdown;

  @override
  State<_GuideMarkdownBody> createState() => _GuideMarkdownBodyState();
}

class _GuideMarkdownBodyState extends State<_GuideMarkdownBody> {
  // Menyimpan seluruh TapGestureRecognizer yang dibuat selama build agar
  // dibersihkan saat rebuild maupun dispose untuk mencegah memory leak.
  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  /// Membuka tautan Markdown dengan allowlist skema yang identik dengan
  /// sanitasi `nh3` di backend (`http`, `https`, dan `mailto`).
  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.userInfo.isNotEmpty) return;

    final isAllowedHttp =
        (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty;
    final isAllowedMailto = uri.scheme == 'mailto' && uri.path.isNotEmpty;
    if (!isAllowedHttp && !isAllowedMailto) return;

    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}

    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Tautan tidak dapat dibuka.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();

    final widgets = _parseBlocks(widget.markdown);
    if (widgets.isEmpty) {
      return const Text(
        'Belum ada isi panduan.',
        style: TextStyle(fontSize: 15, color: _muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  // Memecah teks Markdown baris demi baris menjadi blok: code block, garis pemisah,
  // heading, gambar, tabel, quote, list, dan paragraf.
  List<Widget> _parseBlocks(String raw) {
    // Samakan line-ending Windows (\r\n) ke Unix (\n) lalu pecah per baris.
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];
    var i = 0;

    while (i < lines.length) {
      final trimmed = lines[i].trim();

      // Lewati baris kosong
      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // 1. Fenced code block (``` ... ```) — padanan tag <pre><code>
      if (trimmed.startsWith('```')) {
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        widgets.add(_buildCodeBlock(codeLines.join('\n')));
        continue;
      }

      // 2. Garis pemisah horizontal (`---`, `***`, `___`)
      if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
        widgets.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: _borderSubtle),
          ),
        );
        i++;
        continue;
      }

      // 3. Heading (`# Judul`, `## Subjudul`, dst.)
      final headingMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(trimmed);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length;
        final text = headingMatch.group(2)!.trim();

        // Skala ukuran heading: h1 -> 22.0, h2 -> 18.0, h3..h6 -> 16.0.
        final fontSize = level == 1
            ? 22.0
            : level == 2
            ? 18.0
            : 16.0;

        widgets.add(
          Padding(
            padding: EdgeInsets.only(top: widgets.isEmpty ? 0 : 12, bottom: 8),
            child: Text(
              text,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                height: 1.33,
                letterSpacing: -0.1,
                color: _ink,
              ),
            ),
          ),
        );
        i++;
        continue;
      }

      // 4. Gambar berdiri sendiri (`![alt](url)`) — padanan tag <img>
      final imageMatch = RegExp(
        r'^!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)$',
      ).firstMatch(trimmed);
      if (imageMatch != null) {
        widgets.add(
          _buildMarkdownImage(
            alt: imageMatch.group(1) ?? '',
            url: imageMatch.group(2) ?? '',
          ),
        );
        i++;
        continue;
      }

      // 5. Tabel Markdown (padanan ekstensi `tables` di backend):
      // dikenali jika baris memiliki `|` dan diikuti baris pemisah `| --- | --- |`.
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1].trim())) {
        final headers = _splitTableRow(trimmed);
        i += 2;
        final rows = <List<String>>[];
        while (i < lines.length &&
            lines[i].trim().isNotEmpty &&
            lines[i].trim().contains('|')) {
          rows.add(_splitTableRow(lines[i].trim()));
          i++;
        }
        widgets.add(_buildTable(headers, rows));
        continue;
      }

      // 6. Blockquote (`> teks`) -> kumpulkan semua baris `>` yang berurutan menjadi 1 kotak tips hijau
      if (trimmed.startsWith('>')) {
        final quoteLines = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          // Hapus tanda `>` dan 1 spasi opsional di awal baris
          quoteLines.add(lines[i].trim().replaceFirst(RegExp(r'^>\s?'), ''));
          i++;
        }
        widgets.add(_buildCallout(quoteLines));
        continue;
      }

      // 7. Unordered / Bullet list (`- item` atau `* item`)
      if (RegExp(r'^[-*]\s+').hasMatch(trimmed)) {
        final items = <String>[];
        while (i < lines.length &&
            RegExp(r'^[-*]\s+').hasMatch(lines[i].trim())) {
          items.add(lines[i].trim().replaceFirst(RegExp(r'^[-*]\s+'), ''));
          i++;
        }
        widgets.add(_buildList(items, ordered: false));
        continue;
      }

      // 8. Ordered / Numbered list (`1. item`, `2. item`)
      if (RegExp(r'^\d+\.\s+').hasMatch(trimmed)) {
        final items = <String>[];
        while (i < lines.length &&
            RegExp(r'^\d+\.\s+').hasMatch(lines[i].trim())) {
          items.add(lines[i].trim().replaceFirst(RegExp(r'^\d+\.\s+'), ''));
          i++;
        }
        widgets.add(_buildList(items, ordered: true));
        continue;
      }

      // 9. Paragraf biasa (mempertahankan newline layaknya ekstensi `nl2br`):
      // gabungkan baris berurutan sampai ketemu baris kosong atau sintaks blok lain.
      final paraLines = <String>[];
      while (i < lines.length) {
        final current = lines[i].trim();
        if (current.isEmpty ||
            current.startsWith('#') ||
            current.startsWith('>') ||
            current.startsWith('```') ||
            RegExp(r'^!\[[^\]]*\]\([^)]+\)$').hasMatch(current) ||
            RegExp(r'^[-*]\s+').hasMatch(current) ||
            RegExp(r'^\d+\.\s+').hasMatch(current) ||
            RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(current) ||
            (current.contains('|') &&
                i + 1 < lines.length &&
                _isTableSeparator(lines[i + 1].trim()))) {
          break;
        }
        paraLines.add(current);
        i++;
      }

      // `Text.rich` memungkinkan pencampuran gaya teks (biasa, tebal, miring, kode, tautan) dalam 1 paragraf.
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text.rich(
            TextSpan(
              style: const TextStyle(
                fontSize: 15.5,
                height: 1.55,
                color: _muted,
              ),
              children: _parseInline(paraLines.join('\n')),
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  bool _isTableSeparator(String line) =>
      RegExp(r'^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?$').hasMatch(line);

  List<String> _splitTableRow(String line) {
    var cleaned = line.trim();
    if (cleaned.startsWith('|')) cleaned = cleaned.substring(1);
    if (cleaned.endsWith('|')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned.split('|').map((cell) => cell.trim()).toList();
  }

  // Merender blok kode dengan scroll horizontal agar baris panjang tidak overflow.
  Widget _buildCodeBlock(String code) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderSubtle),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text(
          code,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            height: 1.5,
            color: _ink,
          ),
        ),
      ),
    ),
  );

  // Merender gambar Markdown dengan validasi skema URL http/https.
  Widget _buildMarkdownImage({required String alt, required String url}) {
    final uri = Uri.tryParse(url);
    final isValid =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    if (!isValid) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.network(
              url,
              width: double.infinity,
              fit: BoxFit.cover,
              semanticLabel: alt.isNotEmpty ? alt : null,
              errorBuilder: (_, _, _) => Container(
                height: 120,
                width: double.infinity,
                color: _subtleBg,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.broken_image_outlined,
                  color: _tertiary,
                ),
              ),
            ),
          ),
          if (alt.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              alt.trim(),
              style: const TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: _tertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Merender tabel Markdown dengan normalisasi jumlah sel per baris dan scroll horizontal.
  Widget _buildTable(List<String> headers, List<List<String>> rows) {
    final colCount = headers.length;
    if (colCount == 0) return const SizedBox.shrink();

    List<String> normalize(List<String> cells) => List.generate(
      colCount,
      (idx) => idx < cells.length ? cells[idx] : '',
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: const TableBorder.symmetric(
              inside: BorderSide(color: _borderSubtle),
            ),
            children: [
              TableRow(
                decoration: const BoxDecoration(color: _subtleBg),
                children: normalize(headers)
                    .map(
                      (cell) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Text.rich(
                          TextSpan(
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                            children: _parseInline(cell),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...rows.map(
                (row) => TableRow(
                  children: normalize(row)
                      .map(
                        (cell) => Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          child: Text.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: _muted,
                              ),
                              children: _parseInline(cell),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Merender blockquote menjadi kotak "Tips dari komunitas" berwarna hijau lembut seperti di Figma.
  Widget _buildCallout(List<String> lines) {
    final cleaned = lines.where((l) => l.isNotEmpty).toList();
    // Kalau quote punya lebih dari 1 baris, baris pertama dijadikan judul callout.
    final hasTitle = cleaned.length > 1;
    final title = hasTitle ? cleaned.first.replaceAll('**', '') : null;
    final body = hasTitle ? cleaned.skip(1).join('\n') : cleaned.join('\n');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _greenSubtle,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.tips_and_updates_outlined,
                size: 18,
                color: _greenText,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) ...[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: _greenText,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: _muted,
                      ),
                      children: _parseInline(body),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Merender daftar bernomor (1., 2.) atau bullet (•).
  Widget _buildList(List<String> items, {required bool ordered}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(items.length, (index) {
        final marker = ordered ? '${index + 1}.' : '•';
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: ordered ? 24 : 16,
                child: Text(
                  marker,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                    color: _ink,
                  ),
                ),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontSize: 15.5,
                      height: 1.5,
                      color: _muted,
                    ),
                    children: _parseInline(items[index]),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    ),
  );

  // Mem-parsing format inline di dalam teks: **bold**, __bold__, *italic*, `code`, dan [teks](url).
  List<InlineSpan> _parseInline(String text) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'(\*\*(.+?)\*\*|__(.+?)__|\*(.+?)\*|`([^`]+)`|\[([^\]]+)\]\(([^)]+)\))',
    );
    var lastEnd = 0;

    for (final match in pattern.allMatches(text)) {
      // Tambahkan teks biasa yang berada sebelum bagian yang terformat
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      if (match.group(2) != null || match.group(3) != null) {
        // Grup 2 = **tebal**, Grup 3 = __tebal__
        spans.add(
          TextSpan(
            text: match.group(2) ?? match.group(3),
            style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
          ),
        );
      } else if (match.group(4) != null) {
        // Grup 4 = *miring*
        spans.add(
          TextSpan(
            text: match.group(4),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else if (match.group(5) != null) {
        // Grup 5 = `kode`
        spans.add(
          TextSpan(
            text: match.group(5),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13.5,
              backgroundColor: _subtleBg,
              color: _ink,
            ),
          ),
        );
      } else if (match.group(6) != null && match.group(7) != null) {
        // Grup 6 = label tautan, Grup 7 = URL tujuan
        final url = match.group(7)!;
        final recognizer = TapGestureRecognizer()
          ..onTap = () => _openUrl(url);
        _recognizers.add(recognizer);

        spans.add(
          TextSpan(
            text: match.group(6),
            recognizer: recognizer,
            style: const TextStyle(
              color: _brand,
              decoration: TextDecoration.underline,
            ),
          ),
        );
      }
      lastEnd = match.end;
    }

    // Tambahkan sisa teks biasa setelah format terakhir (kalau masih ada)
    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }
    return spans;
  }
}