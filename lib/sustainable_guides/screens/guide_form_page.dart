import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../models/guide.dart';
import '../services/guide_api.dart';


const _bgApp = Color(0xFFFBF8F3);
const _ink = Color(0xFF1D1A16);
const _brand = Color(0xFFB04B25);
const _muted = Color(0xFF645C52);
const _tertiary = Color(0xFF847B6F);
const _placeholder = Color(0xFFA49B8E);
const _border = Color(0xFFDDD4C5);
const _borderSubtle = Color(0xFFECE5D9);
const _subtleBg = Color(0xFFF5F0E8);
const _dangerText = Color(0xFFB93A2C);

// Halaman form untuk menulis draf baru ATAU mengubah draf yang masih berstatus PENDING.
class GuideFormPage extends StatefulWidget {
  const GuideFormPage({
    super.key,
    this.initialDraft,
    this.api,
  });

  // Jika `initialDraft` bernilai null -> mode Tulis draf baru (POST).
  // Jika `initialDraft` ada isinya    -> mode Ubah draf (PATCH).
  final Guide? initialDraft;
  final GuideApi? api;

  @override
  State<GuideFormPage> createState() => _GuideFormPageState();
}

class _GuideFormPageState extends State<GuideFormPage> {
  // Kunci untuk memicu validasi seluruh field di dalam widget `Form`.
  final _formKey = GlobalKey<FormState>();

  // Controller untuk masing-masing input teks agar mudah diisi nilai awal
  // (saat mode Ubah) dan dihitung jumlah karakternya.
  late final TextEditingController _titleController;
  late final TextEditingController _ringkasanController;
  late final TextEditingController _kontenController;
  late final TextEditingController _imageUrlController;

  late final GuideApi _api;

  // Kategori terpilih (menyimpan kode API seperti 'PERAWATAN', 'PERBAIKAN', dll.)
  late String _selectedCategory;

  bool _isSubmitting = false;

  // Menyimpan error validasi spesifik per field yang dikirim balik oleh DRF
  // (misal saat payload berisi tag HTML saja dan ditolak oleh serializer Django).
  Map<String, String> _serverFieldErrors = {};

  // Getter ringkas (arrow syntax `=>`) untuk mengecek apakah sedang mode edit.
  bool get _isEditMode => widget.initialDraft != null;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? GuideApi();

    // Operator `?.` (null-aware access): baca properti HANYA jika `draft` tidak null.
    // Digabung `?? ''`: kalau null, pakai string kosong sebagai nilai awal.
    final draft = widget.initialDraft;
    _titleController = TextEditingController(text: draft?.title ?? '');
    _ringkasanController = TextEditingController(text: draft?.ringkasan ?? '');
    _kontenController = TextEditingController(text: draft?.konten ?? '');
    _imageUrlController = TextEditingController(text: draft?.imageUrl ?? '');
    _selectedCategory = draft?.category ?? 'PERAWATAN';
  }

  @override
  void dispose() {
    // WAJIB dispose semua TextEditingController agar memori dilepas saat halaman ditutup.
    _titleController.dispose();
    _ringkasanController.dispose();
    _kontenController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  // Menghapus pesan error server pada satu field begitu user mulai memperbaiki ketikannya.
  void _clearServerError(String fieldName) {
    if (_serverFieldErrors.containsKey(fieldName)) {
      setState(() => _serverFieldErrors.remove(fieldName));
    }
  }

  // Fungsi utama saat tombol "Kirim untuk ditinjau" / "Simpan perubahan" ditekan.
  Future<void> _submit() async {
    // 1. Bersihkan error server lama terlebih dahulu sebelum validasi ulang.
    if (_serverFieldErrors.isNotEmpty) {
      setState(() => _serverFieldErrors = {});
    }

    // 2. Jalankan semua `validator` di dalam `Form`. Jika ada yang gagal, berhenti di sini.
    if (!_formKey.currentState!.validate()) return;

    // 3. Tutup keyboard HP agar pesan loading/snackbar tidak tertutup keyboard.
    FocusScope.of(context).unfocus();

    // 4. Rakit objek `Guide` dari isi form.
    final payload = Guide(
      id: widget.initialDraft?.id,
      category: _selectedCategory,
      title: _titleController.text.trim(),
      ringkasan: _ringkasanController.text.trim(),
      konten: _kontenController.text.trim(),
      imageUrl: _imageUrlController.text.trim(),
    );

    setState(() => _isSubmitting = true);

    try {
      if (_isEditMode) {
        // Mode Ubah: panggil PATCH `/api/v1/guides/<id>/`
        await _api.updateDraft(widget.initialDraft!.id!, payload);
      } else {
        // Mode Baru: panggil POST `/api/v1/guides/`
        await _api.createDraft(payload);
      }

      if (!mounted) return;

      // Tutup halaman form sambil mengembalikan nilai `true` ke halaman pemanggil (`MyDraftsPage`)
      // sebagai sinyal bahwa data baru berhasil disimpan dan daftar perlu di-refresh.
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;

      // Petakan error per field dari respons DRF (jika ada) ke Map `_serverFieldErrors`.
      final mappedErrors = <String, String>{};
      for (final field in ['title', 'category', 'ringkasan', 'konten', 'image_url']) {
        final msg = e.fieldError(field);
        if (msg != null) mappedErrors[field] = msg;
      }

      if (mappedErrors.isNotEmpty) {
        setState(() => _serverFieldErrors = mappedErrors);
      }

      // Tampilkan pesan ringkas lewat SnackBar.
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
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgApp,
      body: SafeArea(
        // `bottom: false` karena bar tombol bawah punya SafeArea sendiri di dalam Container putihnya.
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // 1. Header atas (tetap di atas, tidak ikut scroll)
                _topBar(),

                // 2. Area isi form yang bisa di-scroll
                Expanded(
                  child: SingleChildScrollView(
                    // Menutup keyboard otomatis jika user menggulir layar
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _headingSection(),
                          const SizedBox(height: 16),
                          _formCard(),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Panel tombol submit melayang di bagian bawah (sesuai Figma)
                _bottomSubmitBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Bar atas: tombol kembali di kiri, judul di tengah, spacer 40px di kanan agar judul benar-benar center.
  Widget _topBar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      children: [
        Tooltip(
          message: 'Kembali',
          child: Material(
            color: _subtleBg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSubmitting ? null : () => Navigator.maybePop(context),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(Icons.chevron_left_rounded, size: 22, color: _ink),
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            _isEditMode ? 'Ubah draf' : 'Tulis draf',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
        ),
        // Kotak kosong selebar tombol kiri (40px) supaya teks judul tepat di tengah layar.
        const SizedBox(width: 40),
      ],
    ),
  );

  // Judul besar serif + subjudul di atas kartu form.
  Widget _headingSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _isEditMode
            ? 'Sempurnakan draf panduanmu.'
            : 'Bagikan caramu merawat pakaian.',
        style: const TextStyle(
          fontFamily: 'Fraunces',
          fontSize: 26,
          fontWeight: FontWeight.w600,
          height: 1.23,
          letterSpacing: -0.26,
          color: _ink,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        _isEditMode
            ? 'Perubahan hanya dapat disimpan selama draf masih menunggu tinjauan.'
            : 'Draf ditinjau moderator sebelum tampil di Jurnal.',
        style: const TextStyle(
          fontSize: 14,
          height: 1.5,
          color: _muted,
        ),
      ),
    ],
  );

  // Kartu putih pembungkus semua field input.
  Widget _formCard() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: _borderSubtle),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // === 1. JUDUL ===
        _fieldLabel('Judul'),
        const SizedBox(height: 8),
        TextFormField(
          controller: _titleController,
          enabled: !_isSubmitting,
          maxLength: 255,
          textInputAction: TextInputAction.next,
          // `buildCounter: ... => null` menyembunyikan teks "0/255" bawaan Flutter di bawah kotak
          buildCounter: (_, {required currentLength, required isFocused, required maxLength}) =>
              null,
          onChanged: (_) => _clearServerError('title'),
          style: const TextStyle(fontSize: 15, color: _ink),
          decoration: _inputDecoration(
            hint: 'Cara merawat sepatu kanvas',
            errorText: _serverFieldErrors['title'],
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Judul panduan wajib diisi.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        // === 2. KATEGORI (CHIP PILIHAN) ===
        _fieldLabel('Kategori'),
        const SizedBox(height: 8),
        // `Wrap` otomatis menurunkan chip ke baris berikutnya bila lebar layar tidak cukup.
        Wrap(
          spacing: 8, // Jarak horizontal antar chip
          runSpacing: 8, // Jarak vertikal antar baris chip
          children: GuideCategory.formOptions.map((option) {
            final code = option.apiValue!;
            final selected = code == _selectedCategory;
            return Material(
              color: selected ? _ink : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: selected
                    ? BorderSide.none
                    : const BorderSide(color: _border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _isSubmitting
                    ? null
                    : () {
                        setState(() => _selectedCategory = code);
                        _clearServerError('category');
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Text(
                    option.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : _ink,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_serverFieldErrors['category'] != null) ...[
          const SizedBox(height: 6),
          Text(
            _serverFieldErrors['category']!,
            style: const TextStyle(fontSize: 12, color: _dangerText),
          ),
        ],
        const SizedBox(height: 16),

        // === 3. RINGKASAN (DENGAN COUNTER X / 300) ===
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: _fieldLabel('Ringkasan')),
            const SizedBox(width: 8),
            Text(
              '${_ringkasanController.text.length} / 300',
              style: const TextStyle(fontSize: 12, color: _tertiary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _ringkasanController,
          enabled: !_isSubmitting,
          maxLength: 300,
          minLines: 4,
          maxLines: 5,
          buildCounter: (_, {required currentLength, required isFocused, required maxLength}) =>
              null,
          onChanged: (_) {
            _clearServerError('ringkasan');
            // Panggil `setState` kosong agar angka penghitung "X / 300" ikut ter-update real-time.
            setState(() {});
          },
          style: const TextStyle(fontSize: 14, height: 1.5, color: _ink),
          decoration: _inputDecoration(
            hint:
                'Langkah sederhana agar sepatu kanvas tetap putih tanpa merusak lem dan jahitannya.',
            errorText: _serverFieldErrors['ringkasan'],
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Ringkasan wajib diisi.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        // === 4. ISI PANDUAN (MARKDOWN + COUNTER KARAKTER) ===
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: _fieldLabel('Isi panduan (Markdown)')),
            const SizedBox(width: 8),
            Text(
              '${_formatThousands(_kontenController.text.length)} karakter',
              style: const TextStyle(fontSize: 12, color: _tertiary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _kontenController,
          enabled: !_isSubmitting,
          minLines: 6,
          maxLines: 12,
          keyboardType: TextInputType.multiline,
          onChanged: (_) {
            _clearServerError('konten');
            setState(() {});
          },
          style: const TextStyle(fontSize: 14, height: 1.5, color: _ink),
          decoration: _inputDecoration(
            hint:
                '## 1. Lepas tali sepatu\nRendam terpisah dengan air sabun...\n\n## 2. Sikat lembut\nGunakan sikat gigi bekas...',
            errorText: _serverFieldErrors['konten'],
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Isi panduan wajib diisi.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),

        // === 5. URL THUMBNAIL (OPSIONAL, WAJIB HTTPS JIKA DIISI) ===
        _fieldLabel('URL thumbnail (opsional)'),
        const SizedBox(height: 8),
        TextFormField(
          controller: _imageUrlController,
          enabled: !_isSubmitting,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          onChanged: (_) => _clearServerError('image_url'),
          style: const TextStyle(fontSize: 15, color: _ink),
          decoration: _inputDecoration(
            hint: 'https://…',
            errorText: _serverFieldErrors['image_url'],
            prefixIcon: const Icon(
              Icons.link_rounded,
              size: 20,
              color: _tertiary,
            ),
          ),
          validator: (value) {
            final text = value?.trim() ?? '';
            // Boleh kosong karena sifatnya opsional
            if (text.isEmpty) return null;
            // Jika diisi, validasi format URL dan wajib skema https:// (selaras dengan backend Django)
            final uri = Uri.tryParse(text);
            if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
              return 'Tautan gambar harus berupa URL https:// yang valid.';
            }
            return null;
          },
        ),
      ],
    ),
  );

  // Panel putih menempel di bawah layar dengan sudut atas melengkung & bayangan lembut.
  Widget _bottomSubmitBar() => Container(
    width: double.infinity,
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      boxShadow: [
        BoxShadow(
          color: Color(0x231D1A15),
          blurRadius: 32,
          offset: Offset(0, -8),
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _ink,
              disabledBackgroundColor: _ink.withValues(alpha: 0.6),
              foregroundColor: Colors.white,
              shape: const StadiumBorder(), // Pil bulat penuh
            ),
            // Saat sedang mengirim (`_isSubmitting == true`), `onPressed` diisi `null` agar tombol tidak bisa diklik dobel.
            onPressed: _isSubmitting ? null : _submit,
            child: _isSubmitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isEditMode ? Icons.save_outlined : Icons.send_rounded,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _isEditMode
                              ? 'Simpan perubahan'
                              : 'Kirim untuk ditinjau',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );

  Widget _fieldLabel(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.42,
      color: _muted,
    ),
  );

  // Helper agar semua TextFormField punya bentuk border, warna fokus, dan gaya error yang seragam.
  InputDecoration _inputDecoration({
    required String hint,
    String? errorText,
    Widget? prefixIcon,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: _placeholder, fontSize: 14),
    errorText: errorText,
    errorMaxLines: 2,
    prefixIcon: prefixIcon,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _brand, width: 1.4),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _dangerText),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _dangerText, width: 1.4),
    ),
  );

  // Mengubah angka panjang karakter menjadi format ribuan bertitik, misal 1240 -> "1.240"
  // agar cocok dengan desain Figma ("1.240 karakter").
  static String _formatThousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}