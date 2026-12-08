# Spesifikasi Mobile Profil dan Halaman Akun

## 1. Tujuan dan referensi

Dokumen ini menetapkan perilaku profil, onboarding, akun Guest/Member/Admin, dan etalase yang diperlukan oleh aplikasi mobile. Alur bisnis mengikuti Django; adaptasi layar mengikuti template:

- [`../../Template/profil/Lengkapi-profil.txt`](../../Template/profil/Lengkapi-profil.txt)
- [`../../Template/profil/Tampilan-akun-guest.txt`](../../Template/profil/Tampilan-akun-guest.txt)
- [`../../Template/profil/tampilan-akun-member-admin.txt`](../../Template/profil/tampilan-akun-member-admin.txt)
- [`../../Template/Authentication/Daftar-template.txt`](../../Template/Authentication/Daftar-template.txt) dan [`Masuk-template.txt`](../../Template/Authentication/Masuk-template.txt)

Kontrak API dasar dirujuk dari [`../../Spesification-Django/accounts-profiles-api-specification.md`](../../Spesification-Django/accounts-profiles-api-specification.md) §4.4–4.6 dan §5. Spesifikasi produk rinci: [`../../Spesification-Django/profile-specification.md`](../../Spesification-Django/profile-specification.md).

### Status mobile saat ini

Tab Akun saat ini selalu menampilkan `AkunGuestView`; tombol Masuk/Daftar hanya memberikan pesan pratinjau. Login yang berfungsi berada pada sheet tab Jual. `ApiSession` mempunyai session/login state dan `profileComplete`, tetapi belum mempunyai alur lengkap registrasi/profil/etalase. Karena itu, semua alur dan layar di bawah adalah spesifikasi target, bukan klaim fitur sudah tersedia.

## 2. Model domain dan status pengguna

### 2.1 Akun dan profil

- **Akun** adalah identitas login Django dengan username, password hash, dan email akun opsional.
- **Profil** berisi identitas tampilan dan data terkait pengguna, dengan relasi maksimum satu profil per akun. Akun login boleh belum mempunyai profil atau mempunyai profil belum lengkap selama onboarding.
- **Member** berarti user login dengan `display_name` yang tidak kosong setelah trim. Nama username saja tidak menjadikan user Member.
- **Email akun** disimpan sebagai atribut akun, opsional, belum diverifikasi, dan bukan kontak publik.
- **Kontak penjual** adalah pasangan `contact_type`/`contact_value` dan nomor telepon opsional pada profil; bukan salinan otomatis dari email akun.

### 2.2 Matriks akses

| Peran | Akun sendiri | Kontak penjual | Profil publik | Aksi khusus Member |
|---|---|---|---|---|
| Guest | Undangan Masuk/Daftar; tidak ada data akun privat | Tidak diberikan | Identitas profil publik yang tersedia; kontak tidak diberikan | Arahkan ke Masuk, lalu lanjutkan onboarding bila perlu |
| Login, profil belum lengkap | Onboarding dan Keluar; hapus akun mandiri tersedia bila bukan staff/superuser | Tidak diberikan | Dapat membaca identitas publik yang tersedia | Arahkan ke onboarding sebelum aksi yang mensyaratkan Member |
| Member | Ringkasan akun, edit profil, Keluar, hapus akun mandiri bila diizinkan | Untuk pemilik dan Member lain yang memenuhi syarat | Ya | Akses fitur sesuai izin modul terkait |
| Moderator | Sama dengan Member dan fungsi moderator sesuai izin server | Sama dengan Member | Ya | Moderasi hanya bila `is_superuser=true`; `is_staff` saja tidak cukup untuk menu/API moderasi mobile |

Jangan membuat satu akun menjadi “Member” hanya karena flag `is_staff`/`is_superuser`; hak admin terpisah dari kelengkapan profil.

## 3. Alur onboarding dan edit profil

### 3.1 Onboarding setelah registrasi

1. Setelah registrasi berhasil, akun sudah login tetapi `profile_complete=false`.
2. Buka layar **Profil** dengan banner **“Satu langkah lagi”** yang menjelaskan bahwa nama tampilan wajib untuk menjadi Member.
3. Pengguna mengisi `display_name`; field lain opsional. Mobile mengirim payload onboarding penuh ke `POST /api/v1/profiles/`.
4. Setelah berhasil, perbarui ringkasan sesi (`profileComplete=true`, display name bila tersedia), lalu kembalikan pengguna ke tujuan lokal yang aman atau tab Akun.
5. Jika dibatalkan/gagal, akun tetap login tetapi status tetap incomplete. Aksi member berikutnya menawarkan onboarding; jangan menandai profil lengkap berdasarkan input lokal saja.

### 3.2 Edit profil

1. Member membuka **Akun → Edit profil**.
2. Muat data privat pemilik dari `GET /api/v1/profiles/me/`.
3. Pengguna mengubah field dan menekan **Simpan profil**. Gunakan `PATCH /api/v1/profiles/me/` hanya untuk field yang berubah.
4. Jika update gagal, pertahankan input yang tidak sensitif dan jangan menganggap penyimpanan berhasil. Perubahan profil dan email akun harus atomik di server.
5. Aksi penghapusan avatar/cover mengirim flag `remove_avatar`/`remove_cover`; hasil hanya berlaku bila keseluruhan PATCH valid.

### 3.3 Gerbang Member

Untuk tindakan yang menurut backend mensyaratkan Member, mobile melakukan alur bersama:

1. Guest → buka layar Masuk, dengan tautan Daftar; setelah autentikasi lanjutkan ke aksi asal bila pengguna menyelesaikan alur.
2. Login dengan profil belum lengkap → buka onboarding; sesudah simpan sukses, lanjutkan aksi asal.
3. Member → jalankan aksi yang diminta.
4. Bila respons backend menunjukkan sesi habis, bersihkan sesi lokal dan minta login kembali. Bila respons secara eksplisit menunjukkan profil incomplete, buka onboarding. Pemeriksaan sisi klien tidak menggantikan permission backend.

Beranda, katalog dan profil publik tidak boleh terjebak dalam redirect onboarding. Jangan mempertahankan URL tujuan eksternal.

## 4. Spesifikasi formulir profil

Template onboarding/edit menampilkan field berikut; data contoh pada mockup bukan nilai bawaan.

| Label UI | Field/API | Wajib | Validasi dan perilaku |
|---|---|---:|---|
| Nama tampilan | `display_name` | Ya untuk onboarding | Trim whitespace; tidak boleh kosong/whitespace; maks. 150 karakter. Inilah syarat kelengkapan profil. |
| Bio | `bio` | Tidak | Maks. 500 karakter. |
| Kota umum | `city` | Tidak | Maks. 100 karakter; kota/area umum, bukan alamat rumah. Tampilkan bantuan privasi. |
| Foto profil (URL) | `avatar_url` | Tidak | URL HTTPS eksternal valid, maks. 2048 karakter; server tidak mengambil file. Preview/fallback bila kosong atau gagal. |
| Foto sampul (URL) | `cover_url` | Tidak | Sama dengan avatar; dapat menjadi dependensi adaptasi karena field ini tidak tampil pada template onboarding yang dirujuk. |
| Metode kontak | `contact_type` | Tidak | `email`, `instagram`, atau `other`; nilainya berpasangan dengan `contact_value`. UI menggunakan chip Instagram/Email/Lainnya. |
| Nilai kontak | `contact_value` | Tidak | Maks. 254 karakter; wajib kosong/terisi bersama metode kontak. Instagram dinormalisasi menjadi handle; email memakai validasi email; `other` teks biasa atau URL HTTP/HTTPS aman. Tolak pola alamat rumah sesuai validator server. |
| Nomor telepon | `phone_number` | Tidak | Maks. 16 karakter tersimpan, format internasional `+` dan 2–15 digit; awalan `08…` dinormalisasi menjadi `+62…`. Tidak diverifikasi. |
| Email akun | `email` pada objek akun | Tidak | Opsional, privat, belum diverifikasi, berbeda dari email kontak penjual. Tampilkan di form secara terpisah bila UI menyediakan kontrolnya. |

Catatan adaptasi template:

- Template menampilkan avatar tetapi tidak menampilkan field cover URL dan email akun. Spesifikasi Django mendukung kedua field; tampilan mobile perlu menyediakan kontrol yang sesuai desain produk tanpa menyamakan email akun dengan email kontak.
- Mockup hanya menampilkan input Instagram sebagai contoh. Input dan bantuan harus berubah sesuai jenis kontak (email, Instagram, atau lainnya).
- Pengguna menambahkan gambar di layanan eksternal lalu memberikan URL HTTPS. Pakelagi tidak mengunggah/mengambil file; mengosongkan URL tidak menghapus file di layanan eksternal. Beri catatan risiko privasi bahwa host gambar eksternal dapat menerima alamat IP pengguna.
- Tidak ada OTP, badge nomor terverifikasi, tombol WhatsApp, atau klaim validasi kepemilikan nomor.

## 5. Akun Guest dan Member

### 5.1 Akun Guest

Mengacu `Tampilan-akun-guest.txt`:

- Judul **Akun**.
- Kartu ajakan **“Satu akun untuk menyimpan, menghubungi, dan menjual.”** dengan tombol **Masuk** dan **Daftar akun baru**.
- Ringkasan manfaat **Simpan favorit**, **Lihat kontak penjual**, dan **Pasang iklan gratis**.
- Bagian **LAINNYA** dengan Jurnal slow fashion dan Tentang Pakelagi.
- Navigasi bawah Beranda, Katalog, Jual, Jurnal, Akun.

Aksi yang mensyaratkan Member harus membuka autentikasi melalui alur bersama, bukan snackbar pratinjau.

### 5.2 Akun Member

Mengacu `tampilan-akun-member-admin.txt`:

1. Kartu identitas dengan avatar/inisial, `display_name`, username, kota bila tersedia, dan **Lihat etalase**.
2. Bagian **AKTIVITAS** berisi pintasan Listing saya, Favorit, Laporan saya, dan Draf jurnal. Hitungan adalah data dari API masing-masing modul dan bersifat independen; kegagalan satu hitungan tidak boleh merusak seluruh halaman.
3. Bagian **PROFIL**: Edit profil, Kontak penjual, Kota umum. Pintasan kontak/kota menuju halaman edit profil atau bagian yang relevan; jangan menampilkan email akun sebagai kontak.
4. Bagian **ADMIN** hanya tampil bila respons backend mengonfirmasi moderator yang berhak (`is_superuser`); jangan mengandalkan label UI atau `is_staff` saja. Label desain “Hanya staf” tidak memperluas hak akses.
5. Bagian **LAINNYA**: Tentang Pakelagi, Keluar, dan Hapus akun. Penghapusan akun mengikuti dokumen terpisah.
6. Footer menjelaskan transaksi berlangsung di luar aplikasi, bila footer tersebut dipakai dalam desain akhir.

Username, display name, kota, hitungan, dan status pada mockup hanyalah data contoh. Tampilkan placeholder/inisial jika avatar tidak tersedia.

## 6. Profil publik dan etalase penjual

### 6.1 Informasi profil publik

Profil publik menampilkan display name, avatar/sampul jika ada, bio, dan kota jika ada. Jangan tampilkan email akun. Profil tidak ditemukan atau `display_name` kosong menjadi keadaan data tidak ditemukan yang generik.

Data kontak penjual tidak dikirim kepada Guest atau user login yang profilnya belum lengkap; jangan mengambil nilai kontak lalu hanya menyembunyikannya di UI. Bagi pemilik dan Member lain yang berhak, backend dapat mengembalikan kontak terstruktur. Mobile hanya membuat CTA aman:

- Instagram: URL profil HTTPS yang dibangun dari handle tervalidasi.
- Email kontak: aksi `mailto:` hanya dari `contact_type=email`.
- `other`: teks escaped; URL hanya bila HTTP/HTTPS aman.
- Telepon ditampilkan sebagai teks berlabel Telepon tanpa klaim verifikasi.

Jelaskan bahwa transaksi dilakukan di luar Pakelagi. Jangan menyiratkan ada pembayaran, checkout, atau chat internal.

### 6.2 Ketergantungan endpoint storefront mobile

Kontrak API Django saat ini mencantumkan `GET /api/v1/profiles/{user_id}/` untuk identitas profil publik, tetapi tidak mencantumkan endpoint JSON listing untuk etalase. Perilaku storefront versi Django yang dirujuk adalah HTML/HTMX, bukan API JSON. Dengan demikian, tampilan profil dasar dapat memakai API profil publik, tetapi tab listing dan hitungan pada aplikasi mobile memerlukan endpoint DRF tambahan yang disepakati dan tersedia di backend.

Rancangan tambahan mobile mengusulkan `GET /api/v1/profiles/<user_id>/listings/?tab=dijual|terjual&page=n`, response counts, hasil kartu listing, dan `has_more`. Ini adalah **dependensi yang harus diverifikasi/diimplementasikan**, bukan kontrak Django yang dapat diasumsikan aktif. Sebelum endpoint tersedia, jangan membuat data mock tampak seperti etalase produksi; tampilkan keadaan belum tersedia/error yang jelas.

Jika endpoint storefront disetujui, perilaku bisnis mengikuti storefront Django: tab Dijual/Available dan Terjual/Sold terpisah; Hidden/moderasi tersembunyi tidak ditampilkan atau dihitung; hitungan total terpisah dari jumlah kartu; paginasi mobile mengikuti kontrak API yang disepakati. Jangan menganggap aturan HTML HTMX otomatis menjadi kontrak API.

## 7. API, keamanan, dan privasi

| Aksi | Metode/path | Kontrak |
|---|---|---|
| Baca profil sendiri | `GET /api/v1/profiles/me/` | Member lengkap; memuat profil sendiri dan email akun privat. |
| Onboarding | `POST /api/v1/profiles/` | User login; buat atau lengkapi profil yang belum lengkap; field opsional yang tidak dikirim pada payload penuh dianggap kosong. |
| Edit sendiri | `PATCH /api/v1/profiles/me/` | Member lengkap; parsial, hanya untuk user sesi aktif. |
| Baca profil publik | `GET /api/v1/profiles/{user_id}/` | Guest/login; profil tersedia tanpa email akun. `contact` null untuk Guest dan user belum lengkap. |
| Etalase listing publik | Belum ada pada kontrak Django yang dirujuk | Dependensi endpoint tambahan untuk mobile; jangan digunakan sebelum dikonfirmasi. |

- Gunakan cookie sesi dan CSRF dari `ApiSession`; semua operasi tulis harus mengikuti kontrak CSRF backend.
- Jangan mengirim ID user untuk memilih target edit sendiri. `PATCH profiles/me/` hanya mengubah akun sesi.
- Jangan menyimpan password, hash, token, atau nilai kontak privat ke log/analytics.
- Respons profil publik bergantung pada hak viewer; jangan cache kontak lintas akun secara lokal tanpa pemisahan sesi dan invalidasi.
- Email akun tidak pernah ditampilkan di profil publik atau kartu kontak.
- Kesalahan validasi tidak boleh meninggalkan asumsi bahwa profil/email hanya tersimpan sebagian; server menjaga atomisitas.

## 8. Penghapusan profil — bukan fitur yang tersedia

Template `Lengkapi-profil.txt` menampilkan **Hapus data profil** dan menyatakan bahwa akun/listing tidak ikut dihapus. Namun kontrak API Django yang dirujuk tidak menyediakan endpoint hapus profil; rancangan integrasi mobile sebelumnya juga menyebut aksi itu tidak dibuat.

Karena itu:

- Jangan mengaktifkan tombol yang seolah-olah dapat menghapus profil.
- Jika tombol dipertahankan sebagai bagian visual sementara, tandai nonaktif dan jelaskan bahwa fungsi belum tersedia; pilihan yang disarankan adalah menyembunyikannya sampai endpoint dan kebijakan penghapusan profil disepakati.
- Jangan memakai endpoint hapus akun sebagai pengganti hapus profil.
- Penghapusan profil dan penghapusan akun adalah aksi/domain berbeda. Profil dapat belum ada/tidak lengkap dan akun tetap dapat login.

## 9. Loading, error, dan keadaan kosong

- Saat memuat profil sendiri/etalase, tampilkan indikator proses yang tidak menghilangkan seluruh kerangka halaman bila data sebelumnya masih tersedia.
- Gagal memuat gambar menampilkan avatar inisial atau latar sampul fallback; jangan membuat retry loop.
- Profil publik tidak ada/belum lengkap menggunakan keadaan tidak ditemukan generik, tanpa mengungkap keberadaan akun yang belum mempunyai profil publik.
- Gagal jaringan/API memberi pesan aman dan tombol coba lagi. Jangan menampilkan detail server mentah.
- Saat simpan, cegah submit berulang; field tetap dapat diperbaiki setelah validasi gagal.
- Kontak yang tidak diberikan backend tidak boleh muncul dari cache lokal atau state lama setelah logout/pergantian akun.
- Layout mengikuti layar mobile, scroll aman dengan keyboard, kontrol memiliki label aksesibel, dan pesan validasi terhubung ke field.

## 10. Kriteria penerimaan

- [ ] Akun Guest dan Member menampilkan varian UI yang tepat berdasarkan state sesi; state tidak dibuat dari mockup atau cache yang kedaluwarsa.
- [ ] Registrasi sukses membuka onboarding dan akun belum dianggap Member sampai display name nonblank tersimpan.
- [ ] Member dapat membaca/mengubah hanya profil sendiri; perubahan memakai PATCH parsial dan kesalahan field dapat diperbaiki.
- [ ] Field, batas panjang, normalisasi, privasi email, dan validasi URL mengikuti kontrak server Django.
- [ ] Email akun dipisahkan secara jelas dari email kontak penjual dan tidak tampil pada profil publik.
- [ ] Guest/incomplete profile tidak menerima nilai kontak dari API; Member berhak dapat memakai CTA kontak yang sesuai jenis dan aman.
- [ ] Aksi Member dari Guest/incomplete profile mengikuti gerbang login/onboarding dan kembali ke tujuan lokal aman bila selesai.
- [ ] Menu moderator hanya ditampilkan untuk hak moderator yang sudah dikonfirmasi backend; `is_staff` saja tidak memberi akses.
- [ ] Tombol **Hapus data profil** tidak mengklaim berfungsi selama API hapus profil belum tersedia.
- [ ] UI etalase tidak mengklaim data listing tersedia hingga endpoint JSON storefront mobile diverifikasi; bila tersedia, data mengikuti aturan status, privasi, dan paginasi yang disepakati.
- [ ] Logout membersihkan ringkasan profil, flag moderator, data kontak, dan state privat lokal.

## 11. Checklist implementasi

Checklist ini menjadi daftar pekerjaan implementasi mobile. Item yang memerlukan perubahan backend atau endpoint tambahan tetap berstatus belum selesai sampai kontrak dan deployment diverifikasi.

### Model profil dan service API

- [ ] Model profil memisahkan data akun privat (`username`, `email`) dari data profil (`display_name`, bio, kota, avatar/cover, kontak, telepon).
- [ ] Parsing `GET profiles/me/` menangani bentuk response profil dan account dari kontrak API tanpa mengasumsikan field tambahan selalu ada.
- [ ] Parsing profil publik tidak mengharapkan email akun dan menerima `contact: null`.
- [ ] Service onboarding mengirim payload penuh ke `POST profiles/`; service edit mengirim hanya field berubah ke `PATCH profiles/me/`.
- [ ] Service memakai `ApiSession` yang sama untuk cookie/CSRF; tidak menerima user ID klien untuk memilih target edit profil sendiri.
- [ ] Error `400`, `401`, `403 profile_incomplete`, `404`, `409`, jaringan, dan server dipetakan ke keadaan UI aman dan dapat dipahami.
- [ ] Perubahan ringkasan sesi (kelengkapan profil/nama tampilan/flag moderator opsional) dilakukan hanya setelah response server berhasil.

### Onboarding dan form edit

- [ ] Onboarding setelah registrasi menampilkan pesan “Satu langkah lagi” dan nama tampilan wajib.
- [ ] Form menyediakan bio, kota umum, avatar URL, cover URL, metode/nilai kontak, nomor telepon, serta email akun secara terpisah sesuai keputusan UI.
- [ ] Batas field, trim, aturan kontak, URL HTTPS, dan normalisasi nomor telepon konsisten dengan validasi Django; backend tetap otoritatif.
- [ ] Pemilihan Instagram/Email/Lainnya mengganti label, hint, validasi, dan contoh input yang sesuai.
- [ ] Avatar dan cover dapat dipratinjau dengan fallback; UI menjelaskan bahwa URL HTTPS eksternal bukan upload dan file tidak ikut terhapus.
- [ ] Kota umum meminta area/kota, bukan alamat rumah; pesan bantuan/per-field error ditampilkan.
- [ ] Email akun diberi label privat dan tidak dipakai otomatis sebagai email kontak penjual.
- [ ] Penyimpanan mencegah submit ganda; error mempertahankan input yang aman; sukses hanya ditampilkan setelah API mengonfirmasi.
- [ ] PATCH remove avatar/cover mengirim flag aksi yang sesuai; kegagalan validasi tidak mengosongkan gambar tersimpan.
- [ ] Membatalkan onboarding tidak menjadikan akun Member; aksi berikutnya tetap meminta onboarding.

### Gerbang Member dan halaman Akun

- [ ] Helper gerbang Member membedakan Guest, login dengan profil belum lengkap, dan Member lengkap.
- [ ] Aksi Guest membuka Masuk/Daftar; aksi user incomplete membuka onboarding; aksi Member dilanjutkan setelah sukses.
- [ ] Tujuan yang dilanjutkan bersifat lokal/aman, tidak membuat redirect loop dan tidak membuka URL eksternal.
- [ ] Akun Guest menampilkan CTA Masuk/Daftar, manfaat, tautan Jurnal/Tentang Pakelagi, serta bottom navigation sesuai template.
- [ ] Akun Member menampilkan identitas dari server, avatar/inisial fallback, kota hanya bila tersedia, dan pintasan etalase.
- [ ] Aktivitas dan hitungan modul dimuat secara independen; kegagalan satu hitungan tidak menggagalkan seluruh halaman.
- [ ] Pintasan Profil menuju edit; nilai email akun tidak ditampilkan sebagai kontak.
- [ ] Menu Moderasi hanya tersedia untuk kewenangan moderator yang dikonfirmasi backend; `is_staff` saja tidak mencukupi.
- [ ] Logout membersihkan state/cache privat, lalu tab Akun kembali ke Guest.

### Profil publik, kontak, dan etalase

- [ ] Profil publik menampilkan hanya field publik; tidak ada email akun.
- [ ] Guest dan user incomplete tidak menerima nilai kontak dari API, bukan sekadar menyembunyikannya di UI.
- [ ] CTA Instagram/email/other/telepon dibentuk sesuai tipe dan aturan URL aman; telepon tanpa klaim verifikasi.
- [ ] Respons profil tidak ditemukan/belum lengkap ditampilkan sebagai keadaan generik dan aman.
- [ ] Ketergantungan endpoint storefront JSON (`profiles/<user_id>/listings/`) diverifikasi di backend/PWS sebelum data etalase mobile dianggap siap.
- [ ] Bila endpoint tersedia, UI memakai tab Dijual/Terjual, hitungan, paginasi, dan hanya status publik sesuai kontrak; Hidden/moderasi tidak ditampilkan.
- [ ] Bila endpoint belum tersedia/gagal, etalase menampilkan status belum tersedia/error dengan retry, bukan data mockup seolah-olah nyata.

### Penghapusan profil dan pengujian

- [ ] Tombol “Hapus data profil” disembunyikan atau nonaktif dengan keterangan belum tersedia selama endpoint penghapusan profil belum ada.
- [ ] Tidak ada penggunaan endpoint hapus akun sebagai pengganti hapus profil.
- [ ] Tes model/service mencakup parsing response publik/privat, payload create, PATCH parsial, validasi, error dan data kontak null.
- [ ] Widget test mencakup onboarding, form edit, Member gate, Guest/Member/Admin Akun, logout, profil publik, dan keadaan etalase tanpa endpoint.
- [ ] Tes memverifikasi email akun/kontak tidak bocor ketika sesi dibersihkan atau berganti akun.
- [ ] `flutter analyze` dan `flutter test` lulus untuk modul profil yang dibuat.

## 12. Di luar cakupan dokumen

- Implementasi endpoint/backend, upload file gambar, validasi kepemilikan telepon/email, OTP, verifikasi email/telepon, reset password.
- Implementasi penghapusan profil sampai tersedia kontrak API dan keputusan produk tersendiri.
- Pembuatan endpoint storefront JSON pada backend; dokumen ini hanya mencatat kebutuhan sebagai dependensi.
- Spesifikasi penuh Favorit, Listing, Report, Guide, dan Moderasi selain integrasi navigasi akun/profil.
