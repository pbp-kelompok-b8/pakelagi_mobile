# Desain: Profil, Favorit, Jurnal, Laporan & Moderasi (mobile + API)

Tanggal: 30 November 2026 · Tenggat PAS: 9 Desember 2026 23.59 WIB

## 1. Tujuan dan alasan

Pengumpulan akhir Proyek Akhir Semester mensyaratkan semua modul terintegrasi dalam satu aplikasi Flutter, mengambil dan mengirim data lewat Django REST Framework (DRF) di PWS, dan **fungsionalitasnya sesuai rancangan Figma**. Modul Clothing Listings sudah selesai (branch `feat/listings`). Empat modul sisanya masih kerangka atau data lokal:

| Modul | Kondisi mobile sekarang |
|---|---|
| User Profiles | Tab Akun berisi placeholder; login hanya lewat sheet di tab Jual. Branch `feat/profile` berisi tampilan guest mock. |
| Saved Favorites | Ikon hati Beranda membuka placeholder. |
| Sustainable Guides | `jurnal_page.dart` memakai data contoh lokal. |
| Reports & Moderation | Akun → Laporan membuka placeholder. |

Pemilik proyek memilih **opsi A**: lengkapi mobile **dan** tambah endpoint DRF yang belum ada di backend (terutama moderasi admin), supaya semua layar Figma 07–28 benar-benar berfungsi.

## 2. Sasaran, bukan sasaran, anti-sasaran

**Sasaran**
- Layar Figma 07–28 berjalan di aplikasi dan memakai data dari API.
- Backend mendapat endpoint DRF untuk moderasi laporan dan jurnal, plus beberapa tambahan kecil yang dibutuhkan layar Figma.
- Semua test backend lama dan baru lulus; `flutter analyze` bersih dan `flutter test` lulus.
- Aplikasi tetap stabil bila PWS belum di-redeploy (field baru bersifat opsional di sisi mobile).

**Bukan sasaran**
- Mengubah Beranda dari data contoh ke API (di luar empat modul ini).
- Upload gambar (backend hanya menerima URL HTTPS).
- Ganti/reset kata sandi, verifikasi email/telepon, token/JWT.
- Menyimpan sesi login setelah aplikasi ditutup (sesi tetap in-memory seperti sekarang).
- Fitur "Bagikan tautan" dan pencarian di header moderasi/jurnal (ikon boleh ada tetapi tidak wajib berfungsi; lihat §6).

**Anti-sasaran** (gagal walaupun secara teknis jalan)
- Mengubah perilaku atau URL halaman web yang sudah ada, atau membuat test web lama gagal.
- Mobile menampilkan data yang tidak boleh dilihat peran tersebut (kontak penjual ke guest, laporan orang lain ke member, catatan moderator ke pelapor).
- Moderasi lewat API lebih longgar dari aturan web (misalnya bisa membuka ulang laporan yang sudah selesai).
- Aplikasi crash saat offline, saat server PWS versi lama, atau saat respons tidak sesuai harapan.

## 3. Batasan

- Backend: Django + DRF, session authentication + CSRF (alur yang sudah dipakai `ApiSession`). Admin moderasi = `is_superuser` (sama seperti `moderations.views.is_admin`).
- Mobile: Flutter Material 3, font Plus Jakarta Sans & Fraunces, palet `ListingColors`. Pola yang sudah ada: service per modul di atas `ApiSession.instance`, test memakai backend palsu (`MockClient`), tanpa state-management package.
- Git (aturan pemilik proyek): branch dari `origin/dev`/branch fitur, commit gaya `feat(scope): ...`, **tanpa trailer Co-Authored-By Claude**, PR hanya ke `dev`, tidak pernah ke `main`. Verifikasi (`flutter analyze` + `flutter test`, `python manage.py test`) sebelum tiap commit.
- PWS: workflow `.github/workflows/deploy.yml` di backend otomatis deploy ke PWS setiap ada push ke `main`. PR backend ditujukan ke `dev`; endpoint baru aktif di PWS setelah tim me-merge `dev` → `main`. Demo dinilai memakai PWS, jadi backend dikerjakan **lebih dulu** dan PR-nya dibuka secepat mungkin.
- Layar Figma 14–16 (Listing saya, Aksi listing, Pasang iklan) milik modul Clothing Listings yang sudah selesai, jadi di luar cakupan dokumen ini. Layar 01–06 juga milik Jelajah/Listing.

## 4. Pendekatan yang dipertimbangkan

| Pendekatan | Untung | Rugi |
|---|---|---|
| **A. Mobile + tambah endpoint DRF (dipilih)** | Semua layar Figma berfungsi; memenuhi syarat "API wajib DRF" untuk moderasi. | Perlu PR ke repo `pakelagi` dan redeploy PWS sebelum demo. |
| B. Mobile saja, pakai API yang ada | Lebih cepat, tanpa redeploy. | Moderasi hanya tautan ke web; favorit tanpa ukuran/kota; etalase tanpa listing → tidak sesuai desain. |
| C. Mobile memanggil view HTML moderasi (`/moderation/...`) langsung | Tanpa ubah backend. | Melanggar syarat DRF, rapuh (parse redirect/HTML), dan sulit diuji. |

Pemilik proyek memilih **A**.

## 5. Desain backend (repo `pbp-kelompok-b8/pakelagi`)

Branch `feat/moderation-rest` dari `origin/dev`. Semua perubahan **aditif**: halaman web dan endpoint lama tidak berubah perilakunya.

### 5.1 API moderasi — app `moderations`, prefix `/api/v1/moderation/`

File baru `moderations/api.py`, `moderations/api_urls.py`, `moderations/serializers.py`, `moderations/services.py`, `moderations/test_api.py`. Semua view: `SessionAuthentication`, renderer JSON, permission `IsModerator` (login + `is_superuser`; selain itu `403`). View web **tidak diubah**; aturan bisnisnya disalin ke `services.py` dan dipakai API (keputusan: risiko terkecil untuk web teman sebelum demo).

| Metode dan path | Isi |
|---|---|
| `GET summary/` | Hitungan laporan `open`, `reviewing`, `resolved`, `rejected`; jurnal `pending`, `approved` (disetujui, belum terbit/terjadwal), `published`, `rejected`; plus `latest_reports` (maks 3 laporan `open` terbaru). |
| `GET reports/?status=open\|reviewing\|resolved\|rejected&page=` | Paginasi 20, default `open`, urut `created_at` naik (terlama dulu, sesuai "Mulai dari yang terlama"). Item: `id`, `reason`, `description`, `status`, `created_at`, `updated_at`, `reporter` (`id`, `username`, `display_name`), `listing` (`id`, `title`, `price`, `image_url`, `status`, `city`, `seller_name`) atau `null`, `listing_title`, `notes_count`. |
| `GET reports/<uuid>/` | Detail seperti item di atas + `notes` (`id`, `note`, `moderator_name`, `created_at`, terbaru dulu). |
| `POST reports/<uuid>/review/` | Body `{"status": "...", "moderator_note": "..."}`. Aturan sama dengan web: status harus valid; laporan `resolved`/`rejected` tidak bisa kembali ke `open`/`reviewing` (`409`); `rejected` wajib catatan (`400`); catatan dipotong 1.000 karakter dan, bila ada, disimpan sebagai `ReportModeratorNote` (min. 10 karakter sesuai model → `400` bila 1–9 karakter); bentrok unique constraint (`IntegrityError`) → `409`. Respons: detail terbaru. |
| `POST reports/<uuid>/listing-action/` | Body `{"action": "hide"\|"restore"}`. `hide` → listing `Hidden`, `restore` → `Available`. Laporan tanpa listing → `409`. Respons: detail terbaru. |
| `GET guides/?tab=pending\|approved\|published\|rejected&page=` | Paginasi 20, default `pending`. `approved` = `DISETUJUI` yang belum terbit atau terjadwal (sama dengan "waiting publish" web). Item memakai `GuideSerializer` yang ada. |
| `GET guides/<id>/` | Detail panduan apa pun (status apa pun), termasuk `content_html`, `rejected_notes`. |
| `POST guides/<id>/review/` | Body `{"action": "approve"\|"reject", "rejected_notes": "...", "direct_publish": bool}`. Sama dengan web: `approve` → `DISETUJUI`, `approved_by`=moderator, terbit sekarang bila `direct_publish`; `reject` wajib catatan → `DITOLAK`, tidak terbit. |
| `POST guides/<id>/publish/` | Body `{"publish_type": "now"}` atau `{"publish_type": "schedule", "schedule_date": ISO-8601}` (harus di masa depan). Hanya `DISETUJUI` (`409` bila bukan). |
| `POST guides/<id>/unpublish/` | Tarik dari publikasi (`is_published=False`). Hanya `DISETUJUI`. |
| `DELETE guides/<id>/` | Hapus permanen (sama dengan web). `204`. |

Error memakai bentuk DRF biasa (`{"detail": ...}` atau `{"field": [...]}`), sudah ditangani `ApiException.fromResponse` di mobile.

### 5.2 Tambahan kecil di modul lain

| Perubahan | Alasan (layar) |
|---|---|
| `accounts/api.py::account_session` menambah `"is_moderator": user.is_superuser` di level atas respons login/registrasi. `GET/PATCH profiles/me/` menambah `account.is_moderator`. Test `accounts/test_api.py` yang mengecek set kunci diperbarui. | Menu "Moderasi · Hanya staf" di Akun (12). |
| Endpoint baru `GET /api/v1/profiles/<user_id>/listings/?tab=dijual\|terjual&page=` memakai `listings.storefront.for_profile` dan `ListingCardSerializer`. Respons: `{"counts": {"available": n, "sold": n}, "results": [...], "has_more": bool}`. Profil tidak ada/belum lengkap → `404`. | Etalase penjual (07): hitungan Dijual/Terjual dan grid per tab. |
| `favorites/serializers.py::FavoriteListingSerializer` menambah `size`, `condition`, `city`. | Kartu Favorit (08) menampilkan ukuran · kondisi · kota. |
| `listings/serializers.py::ListingDetailSerializer` menambah `favorite_id` (id favorit milik viewer atau `null`), lewat anotasi di `with_favorite_state`. | Tombol hati di detail listing bisa menghapus favorit tanpa membuka halaman Favorit. |

Dokumentasi: `docs/feat/moderation/api.md` baru, tabel endpoint di README backend diperbarui, docs favorit/profil/listing diberi catatan field baru.

Test backend: izin (guest, member biasa, staff non-superuser → `403`; superuser → OK), setiap aturan review laporan/jurnal, aksi listing, hitungan ringkasan, paginasi/filter tab, `is_moderator`, field favorit, `favorite_id`, endpoint etalase (tab, hitungan, listing Hidden tidak muncul, kontak tidak bocor).

## 6. Desain mobile (repo `pakelagi_mobile`)

Branch `feat/member-modules` dari `feat/listings` (butuh `ApiSession` dan halaman detail listing). Satu commit atau lebih per modul dengan scope `profile`, `favorites`, `guides`, `reports`, `moderation`, `core`.

### 6.1 Inti bersama (`lib/core/`)

- `ApiSession`: tambah `register(...)`, `isModerator`, `displayName` (diisi setelah login/onboarding dari `profiles/me/`), `refreshProfile()`, `deleteAccount(username, password)`. Field `is_moderator` dibaca opsional (default `false`) supaya aman terhadap PWS lama.
- Gaya bersama dipindah/ditambah ke `lib/core/ui/` (warna, tombol utama hitam, chip, badge status, kartu pesan) dengan tetap mengekspor `ListingColors` agar kode listing tidak berubah.
- `requireMember(context)`: helper yang membuka layar Masuk bila guest, atau Lengkapi Profil bila profil belum lengkap, lalu melanjutkan aksi bila berhasil. Dipakai favorit, laporan, kirim draf, dan Jual. Sheet login lama di listing diganti layar Masuk baru.

### 6.2 User Profiles (`lib/profiles/`)

- **Masuk (22)** dan **Daftar (23)**: layar penuh dengan tombol tutup; error per field dari backend; setelah daftar langsung ke Lengkapi Profil.
- **Lengkapi/Edit Profil (17)**: `display_name`*, bio (500), kota umum, URL avatar & cover (pratinjau), kontak utama (Instagram/Email/Lainnya + nilai), telepon opsional, email akun. Onboarding = `POST profiles/`, edit = `PATCH profiles/me/` (hanya field berubah). Tombol "Hapus data profil" di Figma **tidak** diimplementasikan karena backend tidak punya endpoint penghapusan profil (dicatat sebagai keputusan).
- **Akun (12/13)**: guest → kartu ajakan Masuk/Daftar + manfaat + tautan Jurnal; member → kartu profil (inisial/avatar, username, kota, "Lihat etalase"), Aktivitas (Listing saya + jumlah, Favorit + jumlah, Laporan saya + jumlah aktif, Draf jurnal + jumlah menunggu), Profil (Edit profil, Kontak penjual, Kota umum → semua ke form edit), Admin (Moderasi + jumlah perlu ditinjau, hanya bila `isModerator`), Lainnya (Tentang Pakelagi → dialog, Keluar, Hapus akun → dialog konfirmasi username + kata sandi, `429`/`403` ditampilkan apa adanya). Hitungan dimuat paralel; kegagalan satu hitungan tidak menggagalkan halaman.
- **Etalase Penjual (07)**: dibuka dari kartu penjual di detail listing dan dari "Lihat etalase". Header profil publik, statistik Dijual/Terjual/kontak utama, kartu kontak (hanya bila `contact != null`, tombol salin), tab Dijual/Terjual dengan grid `ListingCard` dan "muat lagi" saat scroll.

### 6.3 Saved Favorites (`lib/favorites/`)

- **Favorit saya (08)**: banner privat, tab Semua/Tersedia/Terjual dengan hitungan. Semua halaman favorit dimuat (20 per halaman, berhenti saat `next` null) lalu difilter di klien. Kartu: foto, harga, status, judul, ukuran · kondisi · kota (bila ada), catatan. Menu ⋯: Ubah catatan, Lihat listing, Hapus. Tarik untuk refresh, keadaan kosong/error.
- **Catatan pribadi (09)**: bottom sheet, maks 1.000 karakter dengan penghitung, Simpan (`PATCH`), Hapus dari favorit (`DELETE`), snackbar "Catatan disimpan".
- Tombol hati di detail listing (bukan milik sendiri, status `Available`): tambah (`POST favorites/`) atau hapus (`DELETE favorites/<favorite_id>/`). Kartu katalog tetap menampilkan status `is_favorited` (tanpa toggle, untuk menghindari kerja dobel di grid).
- Ikon hati di Beranda dan menu Favorit di Akun membuka halaman ini (guest diarahkan ke Masuk).

### 6.4 Sustainable Guides (`lib/sustainable_guides/`)

- **Jurnal (18)**: data dari `GET guides/`. Chip kategori (Semua + 5 kategori, filter di server via `?category=`), "Pilihan editor" (3 panduan terbaru dengan gambar, carousel horizontal), "Terbaru" (sisanya), kartu ajakan "Tulis". Ikon pencarian memfilter judul/ringkasan di klien. Keadaan kosong ("Belum ada panduan terbit") karena PWS saat ini mengembalikan `[]`.
- **Detail Jurnal (19)**: gambar sampul (atau ilustrasi bawaan), kategori, judul, penulis + tanggal + menit baca, ringkasan, isi dari `content_html` dirender dengan package `flutter_widget_from_html_core` (tanpa WebView), "Baca juga" (2 panduan lain dari kategori sama atau terbaru).
- **Draf jurnal saya (20)**: `GET guides/my-submissions/`, badge Menunggu/Disetujui/Terbit/Ditolak, catatan moderator untuk Ditolak, Ubah/Hapus hanya untuk `PENDING`, info "Hanya draf Menunggu yang bisa diubah".
- **Tulis/Ubah draf (21)**: judul, kategori (chip), ringkasan (300), isi Markdown, URL thumbnail opsional; `POST` atau `PATCH`; error per field.

### 6.5 Reports (`lib/reports/`)

- **Laporkan listing (10)**: bottom sheet dari detail listing (member, bukan pemilik, listing `Available`/`Sold`). Ringkasan listing, radio 5 alasan dengan keterangan, deskripsi 10–1.000 karakter dengan penghitung, info "Satu laporan aktif per listing", Kirim (`POST reports/`). Error `400` duplikat ditampilkan sebagai pesan.
- **Laporan saya (11)**: tab Aktif (`open`/`reviewing`) dan Selesai (`resolved`/`rejected`) dengan hitungan; kartu alasan, status, judul listing, waktu, deskripsi; Ubah (sheet yang sama, `PATCH`) dan Hapus (`DELETE`) hanya untuk `open`; info "Bagaimana laporan diproses". Gambar listing tidak tersedia di API laporan pelapor → kartu memakai ikon placeholder (keputusan).

### 6.6 Moderation (`lib/moderation/`)

Hanya terlihat bila `isModerator`. Satu halaman dengan segmen Ringkasan / Laporan · n / Jurnal · n.

- **Ringkasan (24)**: kartu hijau "n hal menunggu keputusanmu" (laporan `open` + jurnal `pending`) dengan tombol "Mulai dari yang terlama" (membuka laporan `open` terlama, atau jurnal bila tidak ada), grid hitungan laporan & jurnal, "Laporan terbaru".
- **Laporan (25)**: chip Terbuka/Ditinjau/Selesai/Ditolak, daftar kartu, paginasi saat scroll.
- **Tinjau laporan (26)**: ringkasan listing + "Buka listing", isi laporan, catatan sebelumnya, pilihan status, toggle "Sembunyikan dari katalog" (memanggil `listing-action` saat disimpan bila berubah), catatan moderator (wajib bila Ditolak), "Simpan keputusan".
- **Jurnal (27)**: chip Draf masuk/Disetujui/Terbit/Ditolak, kartu panduan.
- **Tinjau draf (28)**: pratinjau isi (`content_html`), Keputusan Setujui/Tolak, toggle "Langsung terbitkan", catatan untuk pengirim (wajib bila Tolak), Hapus (konfirmasi) dan Simpan keputusan. Untuk tab Disetujui/Terbit, tombol berubah menjadi "Terbitkan sekarang"/"Tarik dari publikasi".

### 6.7 Navigasi

Bottom navigation tetap: Beranda, Katalog, Jual, Jurnal, Akun. Tab Akun → `AkunPage`. Beranda ikon hati → Favorit. Detail listing → etalase, favorit, laporkan. Akun → Listing saya (tab Jual), Favorit, Laporan saya, Draf jurnal, Moderasi.

## 7. Verifikasi

1. Backend: `python manage.py test` seluruhnya lulus di lokal (SQLite).
2. Mobile: `flutter analyze` tanpa issue, `flutter test` lulus. Test service per modul dengan backend palsu + widget test utama (Akun guest/member/admin, Favorit, Laporkan, Jurnal, Moderasi).
3. Uji asap langsung: Django lokal dengan seed data, skrip Dart yang memakai `ApiSession` sungguhan untuk login member & superuser lalu menjalankan alur favorit, laporan, draf jurnal, dan moderasi end-to-end.
4. `flutter build apk --release` berhasil.

## 8. Yang diserahkan ke pembangun

- Detail tata letak piksel per layar mengikuti Figma (file "Mobile Design" di README, halaman "3 — Screens", frame bernomor 07–28) sedekat mungkin dengan komponen yang ada.
- Pembagian file/widget di dalam tiap folder modul.
- Teks bantuan kecil dan pesan kosong.

### Keputusan pembangun (bisa dikoreksi pemilik proyek)

- Urutan kerja: backend (moderasi + tambahan kecil) → inti mobile & Profil → Favorit → Laporan → Jurnal → Moderasi. Bila waktu mepet, yang dipangkas lebih dulu adalah pencarian Jurnal, "Baca juga", dan jadwal terbit (`schedule`) di moderasi.
- Tampilan Akun guest mengikuti `AkunGuestView` di branch `feat/profile` (gaya kartu & teks dipakai ulang), tetapi kodenya ditulis ulang di `lib/profiles/` karena branch itu belum di-merge dan berbasis navigasi lama.
- View web moderasi tidak diubah; aturan disalin ke `moderations/services.py` untuk API.
- `is_moderator` diletakkan di level atas respons login/registrasi (bukan di dalam `account`), dan di `account` pada `profiles/me/`.
- "Hapus data profil" tidak dibuat (tidak ada endpoint backend).
- Favorit dimuat semua lalu difilter di klien, bukan menambah filter status di server.
- Kartu Laporan saya memakai ikon placeholder karena API laporan tidak mengirim gambar listing.

## 9. Risiko dan tindak lanjut di luar cakupan

- **Deploy PWS**: PR backend ke `dev`, lalu tim me-merge `dev` → `main` (otomatis deploy). Tanpa itu moderasi, etalase, dan field favorit baru tidak aktif di PWS (mobile tetap jalan, fitur terkait menampilkan pesan error yang jelas).
- **Atribusi**: semua commit dibuat atas nama pemilik proyek; pembagian kredit per anggota diatur tim.
- Beranda masih data contoh (bukan bagian empat modul ini).
