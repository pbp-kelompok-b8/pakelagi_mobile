# Spesifikasi Autentikasi Akun Mobile

## 1. Tujuan dan acuan

Dokumen ini menetapkan alur Daftar, Masuk, dan Keluar di Flutter dengan aturan akun Django yang sama seperti versi web. UI mengacu pada:

- [`../../Template/Authentication/Daftar-template.txt`](../../Template/Authentication/Daftar-template.txt)
- [`../../Template/Authentication/Masuk-template.txt`](../../Template/Authentication/Masuk-template.txt)

Kontrak API ada pada [`../../Spesification-Django/accounts-profiles-api-specification.md`](../../Spesification-Django/accounts-profiles-api-specification.md) §4.1–4.3. API menggunakan Django session authentication; tidak ada token/JWT dalam lingkup ini.

### Status implementasi

`ApiSession` saat ini mendukung login/logout dan cookie/CSRF. UI daftar dan layar Masuk penuh di tab Akun belum terhubung; login yang berjalan saat ini adalah sheet pada tab Jual. Registrasi dari mobile, penanganan state penuh lintas aplikasi, dan alur onboarding belum dinyatakan selesai hanya berdasarkan mockup atau rencana.

## 2. Terminologi dan aturan akun

- Username adalah identitas login, bukan nama tampilan profil.
- Email akun opsional, privat, belum diverifikasi, dan berbeda dari email kontak penjual.
- Registrasi yang sukses langsung membuat sesi login, tetapi akun baru belum menjadi Member sampai `display_name` profil terisi.
- Password harus divalidasi server menggunakan aturan Django dan tidak pernah disimpan atau ditampilkan sebagai teks biasa di aplikasi.
- Pesan kegagalan login tidak boleh mengungkap apakah username tidak ditemukan, password salah, atau akun nonaktif.

## 3. Layar dan elemen UI

### 3.1 Daftar

Layar Daftar menggunakan judul dan susunan dari template:

1. Header/brand Pakelagi.
2. Judul **“Mulai pakai lagi.”** dan penjelasan bahwa nama tampilan perlu dilengkapi agar menjadi Member.
3. Field **Username**, **Kata sandi**, dan **Ulangi kata sandi**.
4. Catatan bahwa email akun bersifat privat dan tidak otomatis menjadi kontak penjual.
5. Tombol **Buat akun** dan tautan **Masuk**.

Mockup Daftar tidak mempunyai input email akun. Karena API menerima email opsional, v1 mobile boleh tidak mengumpulkan email saat daftar; field tersebut tetap dapat diperbarui pada form profil/akun sesuai spesifikasi Profil. Jangan menganggap ketiadaan email sebagai error.

Perilaku form:

- Username dan kedua password wajib diisi. Trim whitespace username; jangan trim/mengubah password.
- Password dan konfirmasi harus sama sebelum request; server tetap memvalidasi ulang panjang, similarity, password umum, numerik, dan aturan Django aktif lainnya.
- Tampilkan error validasi dari response pada field terkait, khususnya username duplikat atau password tidak cocok. Jangan menampilkan detail internal.
- Selama request berjalan, cegah submit ganda, tunjukkan keadaan loading, dan pertahankan nilai input yang aman bila gagal. Jangan pernah mengisi kembali password dari response atau menyimpannya ke log/analytics.

### 3.2 Masuk

Layar Masuk mengikuti template:

1. Header/brand Pakelagi.
2. Judul **“Selamat datang kembali.”** dan copy manfaat masuk.
3. Field **Username** dan **Kata sandi**, dengan affordance untuk menampilkan/menyembunyikan password bila dirancang.
4. Pesan error generik; contoh template: **“Username atau kata sandi belum cocok. Coba lagi.”**
5. Tombol **Masuk** dan tautan **Daftar**.

Username dan password wajib diisi. Kegagalan login memakai pesan yang sama untuk username salah, password salah, dan akun nonaktif. Field password harus disamarkan secara default.

### 3.3 Keluar

Aksi **Keluar** berada di area Akun Member. Keluar mengakhiri sesi pada server melalui POST dan membersihkan akun, status kelengkapan profil, flag moderator, dan cookie lokal. Keluar tidak menghapus akun dan tidak mencabut sesi perangkat lain. Jika request logout gagal karena jaringan/server, hapus state sesi lokal untuk mencegah UI tetap menganggap pengguna login dan beri feedback aman.

## 4. Alur pengguna

### 4.1 Registrasi ke onboarding

1. Guest memilih **Daftar akun baru** dari tab Akun atau tautan Daftar pada layar Masuk.
2. Pengguna mengirim username, password, dan password confirmation ke `POST /api/v1/accounts/register/`.
3. Backend memvalidasi dan membuat akun, memberi sesi login, dan mengembalikan `profile_complete=false` serta `next` API lokal.
4. Mobile menyimpan state akun dan cookie sesi dalam `ApiSession`, lalu membuka onboarding profil. Jangan mengarahkan ke URL `next` yang dikirim bebas oleh klien atau ke host eksternal.
5. Jika onboarding dibatalkan/ditinggalkan, akun tetap login tetapi belum menjadi Member. Akses tindakan member berikutnya harus menawarkan onboarding kembali.

### 4.2 Login dan tujuan aksi

1. Guest membuka Masuk dari tab Akun atau setelah memilih aksi yang memerlukan Member.
2. Mobile memastikan CSRF token tersedia, mengirim `POST /api/v1/accounts/login/`, dan memakai cookie sesi.
3. Setelah sukses, baca `profile_complete` dari respons.
4. Jika profil belum lengkap, lanjutkan ke onboarding sebelum mengulangi aksi yang tertunda. Jika lengkap, lanjutkan ke tujuan lokal yang aman; bila tidak ada tujuan yang disimpan, buka halaman utama/Akun sesuai navigasi.
5. Jangan menerima URL redirect eksternal dari input atau parameter klien.

### 4.3 Sesi kadaluarsa

Jika backend menolak sesi, jangan mempertahankan UI sebagai akun aktif. Bersihkan sesi lokal, arahkan ke Guest/Masuk, dan sampaikan bahwa pengguna perlu masuk lagi. Bedakan respons `403 profile_incomplete` (buka onboarding) dari `403` untuk sesi/izin lain; jangan menganggap seluruh `403` berarti profil belum lengkap.

## 5. Kontrak API mobile

Semua route berikut relatif ke `/api/v1/`.

| Aksi | Metode dan path | Akses | Hasil utama |
|---|---|---|---|
| Daftar | `POST accounts/register/` | Guest | `201`; `account`, `profile_complete=false`, `next`; mulai sesi |
| Masuk | `POST accounts/login/` | Guest | `200`; `account`, `profile_complete`, `next`; mulai sesi |
| Keluar | `POST accounts/logout/` | Guest atau user login | `204`; akhiri sesi saat ini |

- Request/response JSON; operasi yang mengubah state memakai session cookie dan CSRF sesuai backend.
- Endpoint menggunakan sesi Django bersama web; jangan menyimpan kredensial di storage persisten.
- Field `is_moderator` yang diusulkan pada rancangan mobile bukan bagian kontrak dasar login dalam spesifikasi Django yang dirujuk. Bila ditambahkan pada deployment, baca secara opsional (default `false`) dan verifikasi sumber kebenaran flag sebelum menampilkan fungsi moderator.
- `next` adalah petunjuk lokal berdasarkan kelengkapan profil, bukan URL arbitrer yang dapat dipakai sebagai open redirect.

## 6. Error, loading, dan ketahanan

| Kondisi | Perilaku mobile |
|---|---|
| Field kosong/tidak valid | Tandai field dan tampilkan pesan terlokalisasi; jangan mengirim bila dapat divalidasi lokal. |
| Username sudah dipakai/password tidak memenuhi aturan saat daftar | Tampilkan error server pada field yang sesuai; jangan mengasumsikan aturan validasi Django secara hard-code lebih longgar. |
| Kredensial login salah/akun nonaktif (`401`) | Tampilkan pesan generik; password tidak dipertahankan pada field setelah kegagalan. |
| CSRF tidak ada/tidak valid (`403`) | Ambil ulang CSRF sesuai integrasi `ApiSession`, lalu minta pengguna mencoba lagi bila aman; jangan mengulang POST destruktif tanpa memastikan semantik request. |
| Jaringan timeout/offline | Tampilkan pesan koneksi dan aksi coba lagi; jangan membuat akun/sesi lokal spekulatif. |
| Server memberi respons tidak dikenal / `5xx` | Pesan aman dan retry; jangan tampilkan traceback, body mentah, atau detail database. |
| Tap berulang saat proses | Nonaktifkan tombol sampai request selesai. |

Jangan mencatat password, cookie sesi, token CSRF, atau kredensial konfirmasi pada log, analytics, pesan snackbar, atau laporan crash.

## 7. Kriteria penerimaan

- [ ] Daftar hanya tersedia bagi Guest dan meminta username, password, serta konfirmasi password.
- [ ] Daftar valid memakai API Django, menghasilkan sesi login, dan membawa pengguna ke onboarding dengan state `profile_complete=false`.
- [ ] Email akun tidak wajib pada form daftar; jika kelak disediakan, tetap opsional dan privat.
- [ ] Kesalahan daftar ditampilkan dekat field yang tepat dan validasi server tetap menjadi otoritas.
- [ ] Masuk menggunakan username/password dan pesan kegagalan tidak membedakan username, password, maupun akun nonaktif.
- [ ] Login sukses membaca `profile_complete` dan melanjutkan ke onboarding atau tujuan lokal yang aman.
- [ ] Semua request tulis terlindungi CSRF; UI tidak menyimpan password atau token dalam state persisten.
- [ ] Keluar memakai POST, menghapus state akun lokal, dan tidak disalahartikan sebagai penghapusan akun.
- [ ] Sesi kadaluarsa membersihkan state lokal dan meminta login kembali; `403 profile_incomplete` membuka onboarding.
- [ ] Loading, empty/error state jaringan, pencegahan tap ganda, dan aksesibilitas input ditangani.

## 8. Checklist implementasi

Checklist ini memecah alur autentikasi menjadi pekerjaan implementasi dan verifikasi. Semua item belum selesai hingga implementasi mobile terkait dibuat dan diuji.

### Integrasi API dan state sesi

- [x] `ApiSession` memakai cookie `sessionid` dan `csrftoken` untuk autentikasi sesi Django; tidak menambah token/JWT.
- [x] `ApiSession` menyediakan operasi registrasi dan mem-parsing `account`, `profile_complete`, `next`, serta field opsional yang disetujui.
- [x] Registrasi dan login membaca `profile_complete` dari respons server; state lokal tidak menganggap akun otomatis sebagai Member.
- [x] Request tulis memperoleh/mengirim CSRF dan `Referer` sesuai integrasi backend yang sudah ada.
- [x] Cookie, akun, status profil, flag moderator, dan ringkasan profil dibersihkan saat logout atau sesi berakhir.
- [x] Password, cookie sesi, dan token CSRF tidak disimpan persisten, dicatat, atau dikirim ke analytics.

### Layar Daftar dan validasi

- [ ] Layar Daftar mengikuti konten utama `Daftar-template.txt`: username, kata sandi, ulangi kata sandi, catatan privasi email akun, tombol Buat akun, dan tautan Masuk.
- [ ] Username wajib dan ditrim; password wajib tetapi tidak di-trim atau diubah.
- [ ] Validasi lokal menolak field kosong dan konfirmasi password yang tidak sama; validasi password Django tetap dijalankan server.
- [ ] Respons `400` menampilkan error per field (termasuk username duplikat/password) tanpa mengungkap data akun lain.
- [ ] Email akun tidak wajib di layar Daftar selama desain tidak menyediakan field tersebut.
- [ ] Tombol submit menampilkan loading dan mencegah request ganda; input non-sensitif tetap dapat diperbaiki setelah gagal.
- [ ] Registrasi sukses membuat sesi dan membuka onboarding profil, bukan langsung memberikan akses Member.

### Layar Masuk dan pemulihan sesi

- [ ] Layar Masuk mengikuti `Masuk-template.txt`: username, password tersamarkan, tombol Masuk, tautan Daftar, dan pesan error.
- [ ] Kredensial salah dan akun nonaktif menampilkan pesan generik yang sama.
- [ ] Login sukses menyimpan state sesi dan memilih onboarding atau tujuan lokal aman berdasar `profile_complete`.
- [ ] Tidak ada redirect yang menerima URL eksternal bebas dari input/parameter klien.
- [ ] Sesi kadaluarsa dibedakan dari profil belum lengkap; sesi yang tidak valid dibersihkan dan pengguna diminta masuk kembali.
- [ ] Logout melakukan POST, membersihkan state lokal walau jaringan gagal, dan tidak menghapus akun atau sesi perangkat lain.

### Navigasi dan pengujian

- [ ] Tautan Masuk/Daftar dapat berpindah antar layar tanpa membuat sesi ganda atau kehilangan tujuan aksi aman.
- [ ] Aksi login/register sukses dapat mengembalikan pengguna ke tujuan member yang memulai autentikasi bila konteksnya masih valid.
- [ ] UI dapat digunakan pada layar kecil dan saat keyboard terbuka; label, focus, autofill, tombol tampil/sembunyikan password, dan error dapat diakses.
- [ ] Tes service mencakup payload, response sukses, error field, `401`, `403` CSRF, offline/timeout, dan cookie sesi.
- [ ] Widget test mencakup validasi, loading/tap ganda, login error generik, navigasi daftar-masuk, onboarding setelah daftar, dan logout.
- [ ] `flutter analyze` dan `flutter test` lulus untuk implementasi autentikasi.

## 9. Di luar lingkup

- Email terverifikasi, OTP, CAPTCHA, social login, OAuth, token/JWT, reset/perubahan password.
- Penyimpanan sesi persisten setelah aplikasi ditutup; perilaku saat ini menggunakan sesi in-memory.
- Penghapusan akun, yang memiliki dokumen tersendiri.
