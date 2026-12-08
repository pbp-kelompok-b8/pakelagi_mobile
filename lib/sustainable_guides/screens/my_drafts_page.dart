import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../models/guide.dart';
import '../services/guide_api.dart';
import 'guide_detail_page.dart';
import 'guide_form_page.dart';

// Palet warna sesuai token desain Figma "20 — Draf Jurnal Saya"
const _bgApp = Color(0xFFFBF8F3);
const _ink = Color(0xFF1D1A16);
const _brand = Color(0xFFB04B25);
const _muted = Color(0xFF645C52);
const _tertiary = Color(0xFF847B6F);
const _borderSubtle = Color(0xFFECE5D9);
const _subtleBg = Color(0xFFF5F0E8);

// Warna badge status
const _warningBg = Color(0xFFFBF2DC);
const _warningText = Color(0xFF8A6416);
const _successBg = Color(0xFFEAF2EC);
const _successText = Color(0xFF2F6A4F);
const _dangerBg = Color(0xFFFCEBE8);
const _dangerText = Color(0xFFB93A2C);

// Halaman daftar seluruh draf panduan milik user yang sedang login.
class MyDraftsPage extends StatefulWidget {
  const MyDraftsPage({super.key, this.api, this.session});

  final GuideApi? api;
  final ApiSession? session;

  @override
  State<MyDraftsPage> createState() => _MyDraftsPageState();
}

class _MyDraftsPageState extends State<MyDraftsPage> {
  late final ApiSession _session;
  late final GuideApi _api;

  // `Future<MySubmissionsResponse>?` dibuat nullable (`?`) karena kalau user
  // belum login, kita tidak perlu langsung menembak API.
  Future<MySubmissionsResponse>? _submissionsFuture;

  // `Set<int>` menyimpan ID draf yang sedang dalam proses penghapusan.
  // Kita pakai Set (bukan bool tunggal) agar jika ada banyak kartu,
  // hanya tombol Hapus di kartu yang diklik saja yang berubah jadi loading.
  final Set<int> _deletingIds = {};

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? ApiSession.instance;
    _api = widget.api ?? GuideApi(session: _session);

    // Dengarkan perubahan status login dari `ApiSession`.
    // Kalau user baru login/logout, `_onSessionChanged` otomatis dipanggil.
    _session.addListener(_onSessionChanged);

    // Hanya panggil API jika user sudah login.
    if (_session.isLoggedIn) {
      _submissionsFuture = _api.getMySubmissions();
    }
  }

  @override
  void dispose() {
    // WAJIB lepas listener saat halaman ditutup agar tidak terjadi memory leak.
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  // Dipanggil otomatis ketika `ApiSession` memanggil `notifyListeners()`.
  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {
      _submissionsFuture = _session.isLoggedIn
          ? _api.getMySubmissions()
          : null;
    });
  }

  // Fungsi refresh untuk `RefreshIndicator` dan tombol "Coba lagi".
  Future<void> _reload() async {
    if (!_session.isLoggedIn) return;
    final future = _api.getMySubmissions();
    setState(() {
      _submissionsFuture = future;
    });
    // `try/catch` kosong di sini agar `RefreshIndicator` berhenti berputar
    // dengan rapi; pesan error-nya sudah ditangani oleh `FutureBuilder`.
    try {
      await future;
    } catch (_) {}
  }

  // Membuka dialog login sementara agar kamu bisa menguji endpoint API
  // sambil menunggu halaman Akun/Login dari temanmu selesai.
  Future<void> _openQuickLogin() async {
    // `showDialog<bool>` menunggu sampai dialog ditutup via `Navigator.pop`.
    final loggedIn = await showDialog<bool>(
      context: context,
      builder: (_) => _QuickLoginDialog(session: _session),
    );
    if (!mounted || loggedIn != true) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Berhasil masuk sebagai ${_session.account?.username ?? "member"}.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    // Data akan otomatis termuat karena `_session.login()` memanggil `notifyListeners()`.
  }

  // Placeholder navigasi ke Halaman 21 (Tulis / Ubah Draf).
  // Parameter `draft` opsional: null = buat draf baru, ada isi = mode ubah draf.
  // Membuka Halaman 21 (Tulis atau Ubah Draf) dan menunggu hasilnya.
  Future<void> _openForm({Guide? draft}) async {
    // `Navigator.push<bool>` mengembalikan `true` jika form berhasil disubmit.
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => GuideFormPage(initialDraft: draft, api: _api),
      ),
    );

    // Jika user cuma menekan tombol Back (`saved` adalah `null`), tidak perlu refresh.
    if (!mounted || saved != true) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            draft == null
                ? 'Draf berhasil dikirim dan menunggu tinjauan moderator.'
                : 'Perubahan draf berhasil disimpan.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    // Ambil ulang daftar draf terbaru dari server.
    await _reload();
  }

  // Menampilkan dialog konfirmasi sebelum benar-benar menghapus draf di server.
  Future<void> _confirmAndDelete(Guide draft) async {
    final id = draft.id;
    if (id == null || _deletingIds.contains(id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Hapus draf ini?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        content: Text(
          'Draf "${draft.title}" akan dihapus permanen dan tidak bisa dikembalikan.',
          style: const TextStyle(fontSize: 14, height: 1.45, color: _muted),
        ),
        actions: [
          TextButton(
            // Mengembalikan `false` saat user menekan Batal
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal', style: TextStyle(color: _muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _dangerText,
              foregroundColor: Colors.white,
            ),
            // Mengembalikan `true` saat user mengonfirmasi Hapus
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    // Jika user batal atau halaman keburu ditutup, hentikan proses.
    if (!mounted || confirmed != true) return;

    // Tandai ID ini sedang dihapus agar tombolnya berubah jadi spinner.
    setState(() => _deletingIds.add(id));
    try {
      await _api.deleteDraft(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Draf "${draft.title}" berhasil dihapus.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      // Ambil ulang daftar terbaru dari server setelah hapus berhasil.
      await _reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: _dangerText,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      // Lepas ID dari daftar loading baik berhasil maupun gagal.
      if (mounted) setState(() => _deletingIds.remove(id));
    }
  }

  void _openPublishedDetail(Guide guide) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GuideDetailPage(guide: guide, api: _api),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgApp,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // Header atas tetap diam (tidak ikut ter-scroll)
                _topBar(),
                // `Expanded` membuat area daftar mengisi seluruh sisa tinggi layar
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Bar atas sesuai Figma: tombol Back kiri, judul "Draf jurnal" di tengah, tombol `+` kanan.
  Widget _topBar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      children: [
        _circleButton(
          icon: Icons.chevron_left_rounded,
          tooltip: 'Kembali',
          onTap: () => Navigator.maybePop(context),
        ),
        const Expanded(
          child: Text(
            'Draf jurnal',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
        ),
        _circleButton(
          icon: Icons.add_rounded,
          tooltip: 'Tulis draf baru',
          onTap: () {
            // Kalau belum login, arahkan ke login dulu; kalau sudah, buka form
            if (!_session.isLoggedIn) {
              _openQuickLogin();
            } else {
              _openForm();
            }
          },
        ),
      ],
    ),
  );

  Widget _circleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) => Tooltip(
    message: tooltip,
    child: Material(
      color: _subtleBg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 22, color: _ink),
        ),
      ),
    ),
  );

  Widget _buildBody() {
    // 1. Jika belum login, tampilkan kartu ajakan masuk (tidak perlu panggil API dulu)
    if (!_session.isLoggedIn || _submissionsFuture == null) {
      return _loginRequiredState();
    }

    // 2. Jika sudah login, tampilkan data dari API lewat `FutureBuilder` + `RefreshIndicator`
    return RefreshIndicator(
      color: _brand,
      onRefresh: _reload,
      child: FutureBuilder<MySubmissionsResponse>(
        future: _submissionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _brand),
            );
          }

          if (snapshot.hasError) {
            final err = snapshot.error;
            final isUnauthorized =
                err is ApiException &&
                (err.statusCode == 401 || err.statusCode == 403);
            final message = err is ApiException
                ? err.message
                : 'Gagal memuat daftar draf.';
            return _errorState(message, showLoginButton: isUnauthorized);
          }

          final drafts = snapshot.data?.results ?? const <Guide>[];

          // `ListView` dipakai agar kartu-kartu bisa di-scroll sekaligus mendukung
          // `AlwaysScrollableScrollPhysics` untuk pull-to-refresh meski daftar masih kosong.
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              if (drafts.isEmpty)
                _emptyState()
              else
                // Spread operator `...` membongkar setiap kartu draf ke dalam ListView
                ...drafts.map(
                  (draft) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _draftCard(draft),
                  ),
                ),

              // Kotak catatan aturan di bagian bawah sesuai Figma
              _rulesInfoBox(),
            ],
          );
        },
      ),
    );
  }

  // Kartu untuk 1 item draf. Tampilannya otomatis menyesuaikan 4 status:
  // 1) PENDING -> badge kuning + tombol Ubah & Hapus + menu titik tiga
  // 2) DISETUJUI (belum terbit / terjadwal) -> badge hijau "Disetujui"
  // 3) DISETUJUI & sudah terbit -> badge hijau "Terbit" (bisa diketuk untuk baca)
  // 4) DITOLAK -> badge merah "Ditolak" + kotak Catatan moderator
  Widget _draftCard(Guide draft) {
    final isPending = draft.status == 'PENDING';
    final isRejected = draft.status == 'DITOLAK';
    final isPublishedNow =
        draft.status == 'DISETUJUI' && draft.isPublished && !draft.isScheduled;
    final isDeleting = draft.id != null && _deletingIds.contains(draft.id);

    // Tentukan warna badge, ikon, label, dan baris subtitle berdasarkan status
    final _DraftStatusStyle style;
    final String subtitle;

    if (isPending) {
      style = const _DraftStatusStyle(
        label: 'Menunggu tinjauan',
        bgColor: _warningBg,
        textColor: _warningText,
        icon: Icons.schedule_rounded,
      );
      final sent = _formatRelativeOrDate(draft.dateSubmitted);
      subtitle = sent.isNotEmpty
          ? '${draft.displayCategory} · dikirim $sent'
          : draft.displayCategory;
    } else if (isPublishedNow) {
      style = const _DraftStatusStyle(
        label: 'Terbit',
        bgColor: _successBg,
        textColor: _successText,
        icon: Icons.check_circle_outline_rounded,
      );
      final pubDate = _formatDate(draft.datePublished);
      subtitle = pubDate.isNotEmpty
          ? '${draft.displayCategory} · terbit $pubDate'
          : '${draft.displayCategory} · sudah terbit';
    } else if (draft.status == 'DISETUJUI') {
      style = const _DraftStatusStyle(
        label: 'Disetujui',
        bgColor: _successBg,
        textColor: _successText,
        icon: Icons.check_circle_outline_rounded,
      );
      final schedDate = _formatDate(draft.datePublished);
      subtitle = (draft.isScheduled && schedDate.isNotEmpty)
          ? '${draft.displayCategory} · dijadwalkan terbit $schedDate'
          : '${draft.displayCategory} · menunggu dijadwalkan terbit';
    } else {
      style = const _DraftStatusStyle(
        label: 'Ditolak',
        bgColor: _dangerBg,
        textColor: _dangerText,
        icon: Icons.cancel_outlined,
      );
      final sent = _formatDate(draft.dateSubmitted);
      subtitle = sent.isNotEmpty
          ? '${draft.displayCategory} · dikirim $sent'
          : draft.displayCategory;
    }

    // Konten isi kartu
    final cardContent = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris atas kartu: Badge status di kiri, menu `...` di kanan (khusus PENDING)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _statusBadge(style),
              if (isPending)
                PopupMenuButton<String>(
                  tooltip: 'Opsi draf',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: _muted,
                  ),
                  color: Colors.white,
                  onSelected: (value) {
                    if (value == 'edit') _openForm(draft: draft);
                    if (value == 'delete') _confirmAndDelete(draft);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Ubah draf')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Hapus draf',
                        style: TextStyle(color: _dangerText),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Judul draf
          Text(
            draft.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.38,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),

          // Subtitle kategori & tanggal/status publikasi
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              height: 1.42,
              color: _tertiary,
            ),
          ),

          // Tombol aksi Ubah & Hapus — HANYA tampil untuk draf PENDING
          if (isPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                _actionPill(
                  label: 'Ubah',
                  icon: Icons.edit_outlined,
                  bgColor: _subtleBg,
                  textColor: _ink,
                  // Saat sedang menghapus, nonaktifkan tombol dengan mengirim `null`
                  onTap: isDeleting ? null : () => _openForm(draft: draft),
                ),
                const SizedBox(width: 8),
                _actionPill(
                  label: isDeleting ? 'Menghapus...' : 'Hapus',
                  icon: Icons.delete_outline_rounded,
                  bgColor: _dangerBg,
                  textColor: _dangerText,
                  isLoading: isDeleting,
                  onTap: isDeleting ? null : () => _confirmAndDelete(draft),
                ),
              ],
            ),
          ],

          // Kotak catatan moderator — HANYA tampil untuk draf DITOLAK
          if (isRejected) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _dangerBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Catatan moderator',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.42,
                      color: _dangerText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    // Operator `??`: kalau `rejectedNotes` null, tampilkan teks cadangan
                    draft.rejectedNotes ?? 'Tidak ada catatan tambahan.',
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.42,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    // Pembungkus kartu putih bulat (radius 28 sesuai Figma).
    // Jika artikel sudah `Terbit`, seluruh kartu bisa diketuk untuk membuka `GuideDetailPage`.
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: _borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: isPublishedNow
          ? InkWell(
              onTap: () => _openPublishedDetail(draft),
              child: cardContent,
            )
          : cardContent,
    );
  }

  Widget _statusBadge(_DraftStatusStyle style) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: style.bgColor,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(style.icon, size: 12, color: style.textColor),
        const SizedBox(width: 4),
        Text(
          style.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.27,
            color: style.textColor,
          ),
        ),
      ],
    ),
  );

  // Tombol berbentuk pil kecil ("Ubah" / "Hapus").
  // `VoidCallback?` bersifat nullable: jika bernilai `null`, `InkWell` otomatis nonaktif.
  Widget _actionPill({
    required String label,
    required IconData icon,
    required Color bgColor,
    required Color textColor,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) => Material(
    color: bgColor,
    borderRadius: BorderRadius.circular(999),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: textColor,
                ),
              )
            else
              Icon(icon, size: 15, color: textColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // Kotak info abu-krem di bagian bawah daftar (sesuai Figma).
  Widget _rulesInfoBox() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: _subtleBg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(Icons.info_outline_rounded, size: 18, color: _muted),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hanya draf Menunggu yang bisa diubah',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  color: _ink,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Disetujui belum tentu langsung terbit — moderator yang menentukan jadwalnya.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.42,
                  color: _muted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  // Tampilan saat user sudah login tapi belum pernah mengirim draf satu pun.
  Widget _emptyState() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      children: [
        const Icon(Icons.edit_note_rounded, size: 44, color: _tertiary),
        const SizedBox(height: 12),
        const Text(
          'Belum ada draf panduan',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Bagikan tips merawat atau memperbaiki pakaianmu ke komunitas Pakelagi.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, height: 1.45, color: _muted),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _ink,
            foregroundColor: Colors.white,
          ),
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Tulis draf pertama'),
        ),
      ],
    ),
  );

  // Tampilan saat user belum login.
  Widget _loginRequiredState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: _subtleBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.lock_outline_rounded,
              size: 26,
              color: _ink,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Masuk untuk mengelola draf',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Draf panduan terhubung dengan akunmu. Masuk terlebih dahulu untuk melihat status tinjauan atau menulis panduan baru.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, height: 1.5, color: _muted),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _ink,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: const StadiumBorder(),
            ),
            onPressed: _openQuickLogin,
            child: const Text(
              'Masuk ke akun',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _errorState(String message, {required bool showLoginButton}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 36, color: _tertiary),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, height: 1.45, color: _muted),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _ink,
              foregroundColor: Colors.white,
            ),
            onPressed: showLoginButton ? _openQuickLogin : _reload,
            icon: Icon(
              showLoginButton ? Icons.login_rounded : Icons.refresh_rounded,
              size: 18,
            ),
            label: Text(showLoginButton ? 'Masuk ulang' : 'Coba lagi'),
          ),
        ],
      ),
    ),
  );

  // Format tanggal absolut: "3 Sep 2026"
  static String _formatDate(DateTime? date) {
    if (date == null) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // Format relatif untuk draf baru ("hari ini", "2 hari lalu"), dan tanggal penuh jika >= 7 hari.
  static String _formatRelativeOrDate(DateTime? date) {
    if (date == null) return '';
    final diff = DateTime.now().difference(date);
    if (diff.inDays <= 0) return 'hari ini';
    if (diff.inDays == 1) return 'kemarin';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return _formatDate(date);
  }
}

/// Kelas data sederhana (value object) untuk mengelompokkan gaya badge status
/// supaya kode di `_draftCard` lebih rapi dan mudah dibaca.
class _DraftStatusStyle {
  const _DraftStatusStyle({
    required this.label,
    required this.bgColor,
    required this.textColor,
    required this.icon,
  });

  final String label;
  final Color bgColor;
  final Color textColor;
  final IconData icon;
}

/// Dialog login ringan yang langsung terhubung ke `ApiSession.login(...)`.
/// Nanti ketika halaman Akun dari temanmu sudah jadi, tombol login bisa
/// diarahkan ke halaman tersebut tanpa perlu mengubah logika draf di atas.
class _QuickLoginDialog extends StatefulWidget {
  const _QuickLoginDialog({required this.session});

  final ApiSession session;

  @override
  State<_QuickLoginDialog> createState() => _QuickLoginDialogState();
}

class _QuickLoginDialogState extends State<_QuickLoginDialog> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    // Setiap `TextEditingController` wajib di-dispose saat widget hancur.
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // `.validate()` menjalankan seluruh fungsi `validator` di dalam `Form`.
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.session.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );
      if (!mounted) return;
      // Tutup dialog sambil mengembalikan `true` (tanda login berhasil).
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        'Masuk ke Pakelagi',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: _ink,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _usernameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Username',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) =>
                  (value == null || value.trim().isEmpty)
                      ? 'Username wajib diisi.'
                      : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordController,
              obscureText: true, // Sembunyikan karakter password dengan titik
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) =>
                  (value == null || value.isEmpty)
                      ? 'Password wajib diisi.'
                      : null,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 12, color: _dangerText),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context, false),
          child: const Text('Batal', style: TextStyle(color: _muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _ink,
            foregroundColor: Colors.white,
          ),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Masuk'),
        ),
      ],
    );
  }
}