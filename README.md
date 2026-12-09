# Pakelagi Mobile

Aplikasi mobile Flutter untuk Pakelagi, platform yang membantu masyarakat Indonesia menemukan dan memasang listing pakaian *preloved*. Aplikasi web Pakelagi menjadi layanan backend dan pengelolaan data bersama.

> **Status:** kelima modul (Listings, Profiles, Favorites, Sustainable Guides, Reports & Moderation) sudah terintegrasi dalam satu aplikasi dan terhubung ke API DRF di PWS, termasuk login dan registrasi dengan token DRF.

**Video promosi Pakelagi:** [Tonton di YouTube](https://youtu.be/4ZI5dAJmedE)

---

## Deskripsi Aplikasi

Pakelagi mempertemukan orang yang memiliki pakaian layak pakai tetapi tidak lagi digunakan dengan orang yang mencari pakaian terjangkau. Katalog dirancang untuk membantu pengguna menjelajah berdasarkan kategori, ukuran, kondisi, harga, kota, dan informasi keberlanjutan. Aplikasi juga mendukung tujuan *slow fashion* melalui panduan perawatan dan penggunaan ulang pakaian.

Situs web Pakelagi merupakan **platform listing**, bukan toko online penuh. Aplikasi mobile menambahkan fitur khusus mobile: keranjang, checkout dengan **pembayaran simulasi** (tanpa data kartu dan tanpa uang sungguhan), chat pembeli–penjual, upload foto listing, dan moderasi listing oleh moderator. Pengiriman dan serah terima tetap dilakukan di luar aplikasi.

### Manfaat bagi masyarakat

- **Ekonomi:** pilihan pakaian layak pakai yang lebih terjangkau serta lapak untuk penjual individu.
- **Lingkungan:** mendorong pakaian digunakan lebih lama dan mengurangi limbah tekstil.
- **Edukasi:** panduan untuk merawat, memperbaiki, dan menggunakan kembali pakaian.
- **Lokal:** informasi kota membantu pengguna menemukan listing di area yang sesuai.

Di luar cakupan: payment gateway sungguhan, integrasi kurir/pengiriman, dan alamat pickup presisi.

---

## Anggota Kelompok

| No. | Nama | NPM | Modul tanggung jawab |
|---:|---|---|---|
| 1 | Nugraha Kautsarrizqi Caksana | `2506541250` | Clothing Listings |
| 2 | Victoriano Iman Santosa | `2506544353` | User Profiles |
| 3 | David Liman | `2506601956` | Saved Favorites |
| 4 | Muhammad Raihan Al Qadri Kusumaputra | `2506602334` | Sustainable Guides |
| 5 | Clevraldo Limuel | `2506656583` | Reports & Moderation |

---

## Modul dan Pembagian Kerja

Pembagian berikut adalah ruang lingkup web/mobile dan penanggung jawab setiap modul. Petunjuk navigasi menunjukkan cara membuka modul di aplikasi.

### 1. Clothing Listings — Nugraha Kautsarrizqi Caksana (`2506541250`)

Listing pakaian dengan katalog, pencarian judul/brand, filter kategori/ukuran/kondisi/harga/kota/tag keberlanjutan, detail, pagination, dan pengelolaan listing oleh pemilik. Status listing meliputi `Available`, `Sold`, dan `Hidden`. Form web juga menggunakan pencarian lokasi Nominatim.

**Navigasi Flutter:** tab **Katalog** dan **Jual**, sudah terhubung ke `GET/POST/PATCH/DELETE /api/v1/listings/`.

- **Katalog:** listing `Available` dengan pencarian judul/brand, chip kategori, filter (ukuran, kondisi, rentang harga, kota, tag keberlanjutan, urutan), infinite scroll, dan tarik untuk refresh. Kartu membuka halaman detail.
- **Detail:** foto, harga, atribut, tag keberlanjutan, deskripsi, dan ringkasan penjual. Pemilik bisa mengubah, menandai terjual/dijual lagi, dan menghapus listing.
- **Etalase penjual:** dari kartu penjual di detail listing (**Lihat etalase**) atau **Akun → Lihat etalase** untuk etalase sendiri. Berisi foto/inisial, nama, kota, bio, ringkasan jumlah Dijual/Terjual, kartu kontak dengan tombol salin, tab Dijual/Terjual, dan muat lagi saat scroll. Listing dari `GET /api/v1/listings/sellers/<id>/` (yang disembunyikan tidak pernah tampil); bio dan kontak dari `GET /api/v1/profiles/<id>/`, jadi kontak hanya muncul untuk akun yang login dengan profil lengkap. Tombol bagikan menyalin tautan etalase web.
- **Jual:** tamu diminta masuk; member berprofil lengkap melihat "Listing saya" per status dan bisa memasang listing baru. Form mengikuti `ListingForm` web, termasuk saran kota dari Nominatim.

- **Beranda:** "Baru masuk" berisi 4 listing terbaru dari API dan ikut tersaring chip kategori; banner Outerwear menampilkan harga termurah dari API; kartu "Jelajahi kategori" memakai jumlah dari `GET /api/v1/categories/`; bagian "Pilihan di Bandung" memakai filter kota. Kotak cari, "Lihat koleksi", kartu kategori, dan "Lihat semua" membuka tab Katalog dengan filter yang sesuai.

**Fitur tambahan khusus mobile** (endpoint di [`docs/feat/listings/mobile-extras-api.md`](https://github.com/pbp-kelompok-b8/pakelagi/blob/dev/docs/feat/listings/mobile-extras-api.md) repo web).

- **Moderasi listing:** moderator (superuser) membuka **Jual → Moderasi** untuk melihat semua listing termasuk yang disembunyikan, mencari, memfilter status, lalu menyembunyikan atau memunculkan kembali dengan konfirmasi. Tab **Laporan** menampilkan laporan pengguna (dari API modul Reports); dari detail laporan, moderator bisa langsung menyembunyikan listing yang dilaporkan. Status laporan tetap diubah di web `/moderation/reports/`. Menu ini tidak muncul untuk akun lain, dan server tetap membalas 403.
- **Upload foto:** form listing punya tombol **Galeri** dan **Kamera** (`image_picker`). Foto dikompres di HP, diunggah dengan indikator progres, lalu server memperkecil foto dan membuang metadata EXIF/GPS. URL gambar manual tetap bisa dipakai.
- **Keranjang dan checkout:** detail listing punya **Tambah ke keranjang** (tidak untuk pemilik atau listing terjual). **Jual → Keranjang** menampilkan total dan item yang sudah tidak tersedia; checkout memakai pembayaran simulasi dengan halaman status (berhasil, gagal, atau sudah dibeli orang lain). **Jual → Pesanan** berisi riwayat Pembelian dan Penjualan. Barang yang terbayar otomatis menjadi `Sold`.
- **Chat:** tombol **Chat penjual** di detail (bukan untuk pemilik, tamu diminta masuk). **Jual → Chat** menampilkan percakapan dengan jumlah pesan belum dibaca; pesan baru diambil dengan polling tiap 5 detik dan selalu ditampilkan sebagai teks biasa.

AI Disclosure modul ini: [`docs/feat/listings/AI-disclosure.md`](docs/feat/listings/AI-disclosure.md).

### 2. User Profiles — Victoriano Iman Santosa (`2506544353`)

Profil member terhubung satu-ke-satu dengan akun Django. Cakupannya onboarding, display name, bio, kota umum, kontak, dan etalase listing publik. Kontak penjual dibatasi untuk pengguna yang memenuhi aturan akses.

**Navigasi Flutter:** tab **Akun**. Fitur yang tersedia: masuk dan daftar akun (token DRF), onboarding dan edit profil, profil publik penjual, serta hapus profil dan hapus akun. Semuanya terhubung ke `auth/`, `profiles/`, dan `accounts/delete/`. Menu Akun juga membuka Listing saya, Favorit, Laporan saya, dan Draf jurnal.

AI Disclosure modul ini: [`docs/feat/profile/AI Disclosure/AI-disclosure.md`](docs/feat/profile/AI%20Disclosure/AI-disclosure.md) (termasuk transkrip sesi). Versi ringkas Django: [`docs/feat/profile/Spesification-Django/AI-disclosure.md`](docs/feat/profile/Spesification-Django/AI-disclosure.md).

### 3. Saved Favorites — David Liman (`2506601956`)

Member dapat menyimpan listing yang memenuhi syarat, melihat daftar privat, mengubah catatan, dan menghapus favorit. Kombinasi member dan listing harus unik.

**Navigasi Flutter:** ikon hati **Favorit** di header Beranda atau tombol **Favorit** di tab Akun. Sudah terhubung ke `GET/POST/PATCH/DELETE /api/v1/favorites/`.

- **Favorit saya:** daftar privat dari API (semua halaman dimuat), tab Semua/Tersedia/Terjual dengan jumlah, kartu berisi foto, harga, status, judul, ukuran · kondisi · kota, dan catatan. Menu ⋯ untuk ubah catatan, lihat listing, dan hapus (dengan konfirmasi). Tarik untuk refresh; ada keadaan kosong, error, dan ajakan masuk untuk tamu.
- **Catatan pribadi:** bottom sheet dengan penghitung 0–1.000 karakter, simpan (`PATCH`), dan hapus dari favorit (`DELETE`).
- **Tombol hati:** di kartu Beranda, kartu Katalog, dan detail listing. Tamu diminta masuk dulu, lalu aksi dilanjutkan. Status hati sama di semua layar karena memakai satu `FavoritesStore`. Detail hanya menampilkan hati untuk listing orang lain yang masih `Available` (atau yang sudah difavoritkan, supaya bisa dihapus).

AI Disclosure modul ini: [`docs/feat/favorites/AI-disclosure.md`](docs/feat/favorites/AI-disclosure.md).

### 4. Sustainable Guides — Muhammad Raihan Al Qadri Kusumaputra (`2506602334`)

Panduan mengenai perawatan, perbaikan, penggunaan ulang, dan *slow fashion*. Member dapat mengirim draf; moderator meninjau dan mengatur publikasinya.

**Navigasi Flutter:** tab **Jurnal** menampilkan panduan terbit dari `GET /api/v1/guides/` beserta halaman detailnya. Member bisa menulis dan mengelola draf (**Akun → Draf jurnal**) lewat `guides/` dan `guides/my-submissions/`.

AI Disclosure modul ini: [`docs/feat/guides/AI-disclosure.md`](docs/feat/guides/AI-disclosure.md).

### 5. Reports & Moderation — Clevraldo Limuel (`2506656583`)

Pelaporan listing oleh member dan peninjauan laporan oleh moderator.

**Navigasi Flutter:** tombol **Laporkan listing ini** di detail listing membuat laporan. **Akun → Laporan saya** menampilkan laporan sendiri dan bisa mengubah atau menghapus yang masih terbuka. Moderator meninjau laporan dan mengubah statusnya. Semuanya lewat `/api/v1/reports/`.

AI Disclosure modul ini: [`docs/feat/reports/AI-disclosure.md`](docs/feat/reports/AI-disclosure.md).

---

## Peran Pengguna

| Peran | Kebutuhan dan akses utama pada produk web |
|---|---|
| **Guest** | Menjelajahi listing `Available`, melihat detail/profil publik, dan membaca guide yang sudah terbit. Tidak dapat melihat kontak penjual. |
| **Member** | Menggunakan fitur guest, mengelola listing miliknya, profil, dan favorit; dapat menghubungi penjual sesuai aturan akses. Dapat mengirim/mengelola draf guide sesuai status. |
| **Admin/staff** | Menjaga kualitas konten. Listing dimoderasi melalui Django Admin; peninjauan panduan dan laporan mengikuti izin backend. |

Satu akun member dapat menjadi penjual sekaligus pencari pakaian. Aplikasi Flutter menerapkan peran yang sama: tamu diminta masuk sebelum melakukan aksi member, dan menu moderasi hanya muncul untuk moderator. Izin tetap divalidasi oleh server.

---

## Integrasi Aplikasi Mobile dengan Web PWS melalui DRF

### Gambaran alur integrasi

Target arsitektur integrasi adalah aplikasi Flutter menggunakan HTTP/JSON untuk berkomunikasi dengan Django REST Framework (DRF) pada backend Pakelagi yang sama dengan situs web PWS:

1. Aplikasi Flutter mengirim request ke endpoint API backend PWS, bukan mengakses database secara langsung.
2. DRF memvalidasi request, autentikasi, izin akses, dan data masukan.
3. Backend membaca atau mengubah database Pakelagi, lalu mengembalikan response JSON dengan status HTTP.
4. Aplikasi Flutter mengubah response menjadi model/data UI. Perubahan melalui web dan mobile akan menggunakan backend/database yang sama sehingga data dapat dibagikan.

**Autentikasi Flutter:** modul memakai `ApiSession` (`lib/core/api_session.dart`) bersama melalui `ApiSession.instance`. Login dan registrasi menggunakan token DRF. Request terautentikasi mengirim `Authorization: Token <key>` hanya ke origin backend yang dikonfigurasi. Token, identitas akun, dan ringkasan profil disimpan **hanya dalam memori**, bukan cookie atau penyimpanan persisten; restart aplikasi memerlukan login lagi. Jangan mencatat token ke log.

Flutter tidak mengambil cookie `sessionid`/`csrftoken` atau mengirim `X-CSRFToken`. Website tetap memakai alur sesi Django + CSRF yang terpisah; konfigurasi CORS tidak menggantikan autentikasi maupun pemeriksaan CSRF website.

Logout memanggil `POST /api/v1/auth/logout/` untuk mencabut token. State lokal tetap dibersihkan bila request gagal, tetapi kegagalan jaringan berarti pencabutan di server **belum dapat dipastikan**. Respons autentikasi tidak valid membersihkan sesi; pengguna perlu masuk kembali. Logout bukan penghapusan akun: alur penghapusan akun memiliki konfirmasi dan kontrak tersendiri, bukan bagian dari setup token/CORS ini.

### Hapus profil, bukan hapus akun

Menu **Hapus profil** pada halaman Akun membuka konfirmasi sebelum mengirim `DELETE /api/v1/profiles/me/` dengan token DRF. Endpoint tersedia setelah backend versi fitur ini dideploy; deployment PWS belum diverifikasi manual. Berhasil menghasilkan `204` kosong, termasuk bila profil sudah tidak ada. Hanya biodata profil dan referensi URL gambar yang dihapus: akun, email akun, token/login, listing, favorite, guide, dan report tetap ada. File pada host gambar eksternal tidak dihapus.

Setelah sukses, aplikasi membersihkan ringkasan/draf/model profil, menetapkan status belum lengkap, dan menampilkan halaman akun non-Member dengan pilihan onboarding. Profil dapat dibuat kembali. Pembatalan tidak mengirim DELETE. `401` meminta login ulang; `403` dari DELETE adalah kegagalan izin/keamanan dan tidak dianggap profil berhasil dihapus.

Jika hasil request tidak pasti, aplikasi tidak mengulang DELETE otomatis dan tidak mengklaim sukses. Gunakan **Periksa status profil** untuk GET profil sendiri; `403 profile_incomplete` pada pemeriksaan ini menyinkronkan status belum lengkap. Ini tidak membuktikan transaksi DELETE sebelumnya berhasil.

**Hapus akun** memakai endpoint terpisah, `POST /api/v1/accounts/delete/`, dengan konfirmasi username/password dan konsekuensi permanen lebih luas. Flutter kini memakai token `ApiSession` untuk hapus akun, tanpa cookie/CSRF atau endpoint token tambahan. Hanya respons `204` dianggap sukses: state lokal dibuang tanpa request logout tambahan. Error `400/403/429` mempertahankan sesi dengan pesan aman; `401` membersihkan autentikasi. Timeout/koneksi putus atau hasil server tidak pasti tidak diulang otomatis dan tidak dianggap sukses; cache privat serta sesi lokal ditinggalkan, lalu pengguna dapat masuk kembali untuk memeriksa akses (bukan bukti transaksi hapus berhasil). Konfirmasi username/password dibersihkan setelah request. Retensi/anonymisasi report dan catatan moderator §7.2 tidak diimplementasikan oleh integrasi Flutter ini. Website berbasis sesi tetap wajib CSRF untuk operasi hapus; Flutter memakai token, dan Flutter Web tetap memerlukan CORS yang sesuai.

### Endpoint DRF di PWS

Semua path pada tabel relatif terhadap `/api/v1/` (misalnya `GET /api/v1/categories/`).

| Area | Metode dan path |
|---|---|
| Autentikasi Flutter (token DRF) | `POST auth/register/`; `POST auth/token/`; `POST auth/logout/` |
| Akun website (sesi + CSRF, bukan login Flutter) | `POST accounts/register/`; `POST accounts/login/`; `POST accounts/logout/`; `POST accounts/delete/` |
| Profil | `POST profiles/`; `GET`, `PATCH`, `DELETE profiles/me/`; `GET profiles/<user_id>/` |
| Kategori | `GET categories/` |
| Listing | `GET`, `POST listings/`; `GET`, `PATCH`, `DELETE listings/<id>/`; `POST listings/<id>/status/`; `GET listings/mine/`; `GET listings/locations/` |
| Moderasi listing | `GET listings/moderation/`; `POST listings/<id>/moderate/` (hanya moderator) |
| Foto listing | `POST listings/photos/` (multipart); `GET listings/photos/<uuid>/` |
| Keranjang | `GET`, `POST cart/`; `DELETE cart/<id>/` |
| Pesanan | `POST orders/checkout/`; `GET orders/`; `GET orders/<id>/`; `POST orders/<id>/pay/`, `cancel/`, `complete/`; `GET orders/sales/` |
| Chat | `GET`, `POST chats/`; `GET chats/unread/`; `GET`, `POST chats/<id>/messages/`; `POST chats/<id>/read/` |
| Favorit | `GET`, `POST favorites/`; `GET`, `PATCH`, `DELETE favorites/<id>/` |
| Panduan | `GET`, `POST guides/`; `GET guides/my-submissions/`; `GET`, `PUT`, `PATCH`, `DELETE guides/<id>/` |
| Laporan | `GET`, `POST reports/`; `GET`, `PUT`, `PATCH`, `DELETE reports/<uuid>/` |

Untuk mencoba endpoint publik: `curl -H 'Accept: application/json' https://david-liman-pakelagi.pws.cs.ui.ac.id/api/v1/categories/`. Jika menjalankan Django lokal, ganti host dengan `http://127.0.0.1:8000`.

Untuk Flutter, endpoint privat memakai header token di atas. `POST auth/register/` dan `POST auth/token/` tidak memerlukan CSRF; endpoint website berbasis sesi tetap memerlukannya untuk operasi tulis. Lihat [kontrak akun/profil backend](https://github.com/pbp-kelompok-b8/pakelagi/blob/main/docs/feat/profile/accounts-profiles-api-specification.md) untuk payload dan perbedaan kedua alur.

---

## Tautan Proyek

- **Repository web:** [pbp-kelompok-b8/pakelagi](https://github.com/pbp-kelompok-b8/pakelagi)
- **Repository mobile:** [pbp-kelompok-b8/pakelagi_mobile](https://github.com/pbp-kelompok-b8/pakelagi_mobile)
- **Deployment PWS web:** [david-liman-pakelagi.pws.cs.ui.ac.id](https://david-liman-pakelagi.pws.cs.ui.ac.id)
- **Figma web:** [Web Design](https://www.figma.com/design/dCekkdFnlpwdcTY6vaXyrX/Web-Design?m=auto&t=WEkEhoembXHyU27W-1)
- **Figma mobile:** [Mobile Design](https://www.figma.com/design/QZEtPQaa7BCS3UM4BhxhkX/Mobile-Design?node-id=20-4&m=dev)
- **Video promosi:** [youtu.be/4ZI5dAJmedE](https://youtu.be/4ZI5dAJmedE)
- **APK:** [Unduh APK terbaru](https://github.com/pbp-kelompok-b8/pakelagi_mobile/releases/latest/download/pakelagi.apk) · [Semua release](https://github.com/pbp-kelompok-b8/pakelagi_mobile/releases)

---

## Menjalankan Aplikasi Flutter

### Prasyarat

- Flutter SDK yang mendukung Dart `^3.13.7` (lihat `environment` pada `pubspec.yaml`).
- Android Studio/emulator, perangkat Android, atau target Flutter lain yang didukung.

### Menjalankan secara lokal

```bash
git clone --branch dev https://github.com/pbp-kelompok-b8/pakelagi_mobile.git
cd pakelagi_mobile
flutter pub get
flutter run
```

Secara default aplikasi memakai backend PWS. Untuk server Django lokal dari emulator Android:

```bash
flutter run --dart-define=PAKELAGI_API_URL=http://10.0.2.2:8000
```

Untuk Flutter Web lokal, gunakan origin dan port browser yang tetap:

```bash
flutter run -d chrome --web-port=3000 --dart-define=PAKELAGI_API_URL=http://127.0.0.1:8000
```

`PAKELAGI_API_URL` adalah URL dasar backend tanpa `/api/v1/`; `ApiSession` menambahkan prefiks tersebut. Emulator Android memakai `10.0.2.2` untuk mengakses komputer host, bukan `localhost`. Perangkat fisik memerlukan alamat backend yang dapat dijangkau perangkat (misalnya IP LAN untuk development). Native Android/iOS tidak menerapkan CORS; gunakan HTTPS untuk production dan jangan melonggarkan kebijakan transport production demi HTTP lokal.

### CORS Flutter Web dan deployment backend

Browser menerapkan CORS, termasuk preflight untuk `Authorization` dan `Content-Type`. Pada Django development (`PRODUCTION=False`), origin HTTP localhost/127.0.0.1 dengan port development diizinkan. Pada production, operator backend harus menetapkan allowlist **origin frontend exact**, dipisahkan koma, misalnya:

```dotenv
PRODUCTION=True
CORS_ALLOWED_ORIGINS=https://flutter.example.com,https://preview.example.com:8443
```

Contoh tersebut adalah placeholder, bukan origin deployment yang telah diverifikasi. Origin mencakup skema, host, dan port bila bukan default; jangan tambahkan path atau trailing slash. Jangan gunakan wildcard. Allowlist kosong atau origin tak terdaftar tidak mendapat header izin CORS. Ini bukan jaminan status HTTP `403`: CORS membatasi pembacaan oleh browser, bukan akses native/curl.

`CSRF_TRUSTED_ORIGINS` adalah konfigurasi terpisah untuk website berbasis sesi, **bukan** sumber allowlist CORS. Token Flutter tidak memerlukan cookie lintas-origin atau `Access-Control-Allow-Credentials`. Sebelum rilis, tetapkan origin nyata lalu verifikasi preflight dan request aktual di browser dari origin yang diizinkan serta origin lain. Jangan menyimpan token di dokumentasi atau environment frontend.

Tanpa koneksi, Beranda, Katalog, dan Jual menampilkan pesan error dengan tombol coba lagi, dan halaman lain tetap bisa dipakai. Gunakan bottom navigation untuk berpindah antara Beranda, Katalog, Jual, Jurnal, dan Akun. Buka Favorit lewat ikon hati di Beranda dan Laporan lewat Akun.

### Membuat APK Android (opsional)

```bash
flutter build apk --release
```

APK hasil build secara default berada di `build/app/outputs/flutter-apk/app-release.apk`.

Rilis resmi dibuat otomatis oleh GitHub Actions ([`.github/workflows/release-apk.yml`](.github/workflows/release-apk.yml)): setiap push ke `main` membangun APK release, menandatanganinya dengan keystore dari secrets repo (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`), lalu menerbitkannya sebagai GitHub Release terbaru.

---

## Informasi Implementasi Mobile Saat Ini

- Entry point aplikasi: `lib/main.dart`.
- Navigasi utama dan kerangka halaman: `lib/screens/main_shell.dart`.
- Klien API bersama: `lib/core/api_config.dart` (alamat backend) dan `lib/core/api_session.dart` (token dalam memori, state autentikasi, upload multipart, error).
- Modul listing: `lib/listings/` (`models/`, `services/listing_service.dart`, `screens/`, `widgets/`), keranjang dan pesanan di `lib/orders/`, chat di `lib/chats/`. Test inti ada di `test/` dan memakai backend palsu (`test/listings/fake_listing_api.dart`), jadi tidak butuh internet.
- Modul favorit: `lib/favorites/` (`models/favorite.dart`, `services/favorite_service.dart`, `favorites_store.dart`, `screens/favorites_page.dart`, `widgets/`). Test ada di `test/favorites/` dan memakai backend palsu.
- Beranda (`lib/screens/beranda_page.dart`) mengambil listing dari API lewat `ListingService` dan memakai tombol hati modul favorit; notifikasi dan kartu jurnal di dalamnya masih lokal. Modul lain: akun dan profil di `lib/account/` dan `lib/profiles/`, panduan di `lib/sustainable_guides/`, laporan di `lib/reports/`.
- Asset gambar dan font aplikasi berada di direktori `assets/`.

---

## AI Disclosure

| Modul | Aplikasi mobile (repo ini) | Situs web dan API (repo `pakelagi`) |
|---|---|---|
| Clothing Listings | [`docs/feat/listings/AI-disclosure.md`](docs/feat/listings/AI-disclosure.md) | [Spesifikasi listings §14](https://github.com/pbp-kelompok-b8/pakelagi/blob/main/docs/feat/listings/listings-specification.md#14-ai-disclosure) |
| User Profiles | [`docs/feat/profile/AI Disclosure/AI-disclosure.md`](docs/feat/profile/AI%20Disclosure/AI-disclosure.md) · [ringkas](docs/feat/profile/Spesification-Django/AI-disclosure.md) | [`docs/feat/profile/AI-disclosure.md`](https://github.com/pbp-kelompok-b8/pakelagi/blob/main/docs/feat/profile/AI-disclosure.md) |
| Saved Favorites | [`docs/feat/favorites/AI-disclosure.md`](docs/feat/favorites/AI-disclosure.md) | [Implementasi favorites](https://github.com/pbp-kelompok-b8/pakelagi/blob/main/docs/feat/favorites/implementation.md#ai-disclosure) · [Halaman kategori](https://github.com/pbp-kelompok-b8/pakelagi/blob/main/docs/feat/category/verification.md#ai-disclosure) |
| Sustainable Guides | [`docs/feat/guides/AI-disclosure.md`](docs/feat/guides/AI-disclosure.md) | Belum tersedia |
| Reports & Moderation | [`docs/feat/reports/AI-disclosure.md`](docs/feat/reports/AI-disclosure.md) | Belum tersedia |

---

_Arsip spesifikasi web (bukan acuan status API terkini): [`docs/pakelagi-web/pakelagi-spesification.md`](docs/pakelagi-web/pakelagi-spesification.md)._
