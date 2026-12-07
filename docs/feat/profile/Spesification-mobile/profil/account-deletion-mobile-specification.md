# Spesifikasi Penghapusan Akun Mobile

## 1. Tujuan dan acuan

Dokumen ini menetapkan pengalaman mobile untuk penghapusan akun sendiri. Aturan bisnis dan kebijakan data mengikuti [`../../Spesification-Django/account-deletion-specification.md`](../../Spesification-Django/account-deletion-specification.md) dan kontrak API pada [`../../Spesification-Django/accounts-profiles-api-specification.md`](../../Spesification-Django/accounts-profiles-api-specification.md) §6.

Template akun Member menampilkan **Hapus akun**, tetapi layar konfirmasi belum ada pada template yang disediakan. Karena itu, struktur konfirmasi dan perlindungan di bawah adalah persyaratan produk mobile, bukan detail visual dari mockup.

### Status saat ini

Endpoint Django yang dirujuk menyediakan penghapusan akun dan profil terkait, pencabutan sesi aktif lintas perangkat, konfirmasi username/password, dan rate limit. Integrasi akun mobile belum tersedia; belum ada UI mobile yang terhubung untuk menghapus akun. Target penghapusan data seluruh modul sebagaimana spesifikasi produk belum seluruhnya terintegrasi.

## 2. Aturan produk

- Pengguna hanya dapat menghapus akun yang sedang dipakai dalam sesi; tidak ada input ID/username target untuk memilih akun lain.
- Staff atau superuser tidak dapat menghapus akun sendiri melalui alur mandiri. Backend menolak; menyembunyikan tombol saja tidak cukup.
- Penghapusan permanen dan tidak dapat dibatalkan. Tidak ada soft delete, masa tunggu, atau pemulihan.
- Penghapusan profil berbeda dari penghapusan akun. Hapus akun menghapus akun Django dan profil terkait; tombol **Hapus data profil** bukan pengganti alur ini.
- Pengguna harus memasukkan username akun aktif dan password saat ini untuk konfirmasi.
- Setelah sukses, sesi lokal dihapus; backend mengakhiri sesi peminta dan mencabut sesi aktif akun sesuai kontrak API.

## 3. Akses dan pintu masuk

Aksi **Hapus akun** berada di bagian **LAINNYA** pada halaman Akun Member, dibedakan secara visual sebagai aksi destruktif. Akun login yang profilnya belum lengkap tetap dapat menghapus akun sendiri. Guest harus masuk terlebih dahulu; jangan menyediakan aksi yang bisa menghapus akun lewat identitas dari input.

Jika account memiliki `is_staff=true` atau `is_superuser=true`, endpoint menolak penghapusan mandiri dengan `403`. UI dapat menyembunyikan atau menonaktifkan pintasan itu sesuai informasi hak yang tersedia, tetapi harus menangani penolakan server bila request dilakukan.

## 4. Alur konfirmasi mobile

1. Pengguna memilih **Hapus akun** dari Akun Member.
2. Buka layar/dialog khusus yang memakai label eksplisit **Hapus akun** dan menjelaskan bahwa tindakan permanen/tidak dapat dibatalkan. Jangan memakai dialog konfirmasi browser generik.
3. Ringkas dampak yang benar-benar dijamin implementasi saat ini (akun, profil, dan sesi) serta keterbatasan data terkait (§5). Jangan menjanjikan penghapusan listing/favorit/guide atau retensi report yang belum terintegrasi.
4. Minta **Username saat ini** dan **Kata sandi saat ini**. Password disamarkan dan tidak pernah diisi ulang setelah gagal.
5. Aksi batal kembali ke halaman sebelumnya tanpa perubahan sesi atau data.
6. Tombol konfirmasi diberi label tegas, misalnya **Hapus akun secara permanen**. Disable selama proses untuk menghindari request ganda.
7. Kirim `POST /api/v1/accounts/delete/` menggunakan session cookie dan CSRF.
8. Bila sukses `204`, bersihkan seluruh state sesi lokal (akun, profil, moderator, cookie, data privat in-memory), kembali ke Beranda dalam keadaan Guest, lalu tampilkan feedback bahwa akun telah dihapus. Jangan meminta API lain yang mensyaratkan sesi setelah sukses.
9. Bila gagal, pertahankan sesi/data lokal, tampilkan pesan aman, dan izinkan pengguna memperbaiki input atau mencoba lagi sesuai respons server.

## 5. Cakupan dan status data

| Data | Kontrak API akun/profil saat ini | Target produk lebih luas |
|---|---|---|
| Akun Django/User | Dihapus permanen; username dilepas | Sama |
| Profil terkait | Dihapus bersama akun (cascade) | Sama |
| Sesi aktif akun | Sesi peminta berakhir dan sesi akun dicabut sesuai implementasi session store | Sama |
| Listing yang dimiliki | Tidak dinyatakan ikut terhapus oleh implementasi Accounts/Profiles API saat ini | Spesifikasi produk deletion menetapkan penghapusan listing dan referensi media internal; belum terintegrasi |
| Favorite | Tidak dinyatakan ikut terhapus oleh implementasi Accounts/Profiles API saat ini | Spesifikasi produk menetapkan penghapusan favorite terkait; belum terintegrasi |
| Report | Tidak dinyatakan dianonimkan oleh implementasi Accounts/Profiles API saat ini | Spesifikasi produk menetapkan retensi report tanpa identitas pelapor dan pelepasan relasi yang relevan; belum terintegrasi |
| Guide/konten | Tidak dinyatakan ikut terhapus oleh implementasi Accounts/Profiles API saat ini | Spesifikasi produk menetapkan penghapusan konten yang dibuat akun; belum terintegrasi |
| File media eksternal | Pakelagi tidak dapat menjamin penghapusan file dari layanan eksternal | Tetap di luar kemampuan Pakelagi; hapus URL/referensi lokal sesuai kebijakan modul ketika tersedia |

**Penting untuk copy konfirmasi:** sampaikan bahwa implementasi akun/profil saat ini menjamin penghapusan akun, profil, dan sesi. Jangan menyampaikan listing/favorite/report/guide sudah dihapus atau dianonimkan sampai dependensi backend terverifikasi. Jika kondisi deployment berbeda, teks UI harus mengikuti kontrak aktual yang telah diverifikasi—jangan mengandalkan klaim statis yang lebih luas daripada kenyataan.

Username yang dihapus dapat dipakai untuk akun baru; akun baru tidak mewarisi profil atau data akun lama. Penghapusan file gambar eksternal tidak dijanjikan.

## 6. Kontrak API dan respons

Semua path relatif terhadap `/api/v1/`.

```http
POST /api/v1/accounts/delete/
Content-Type: application/json
X-CSRFToken: <token>
Cookie: sessionid=<session>; csrftoken=<token>
```

```json
{
  "username": "username-akun-saat-ini",
  "password": "kata-sandi-saat-ini"
}
```

| Status | Makna dan respons mobile |
|---|---|
| `204 No Content` | Penghapusan berhasil; bersihkan sesi lokal dan kembali ke Guest. |
| `400` | Konfirmasi salah/kosong/malformed; pesan generik yang tidak membedakan username dari password. Pertahankan sesi. |
| `401` | Tidak login/sesi tidak berlaku; bersihkan state sesi dan arahkan ke Masuk. |
| `403` | Staff/superuser tidak berhak menghapus mandiri atau CSRF/izin ditolak; tampilkan pesan aman yang sesuai, tanpa perubahan lokal/data. |
| `429` | Terlalu banyak konfirmasi gagal; beri tahu pengguna untuk menunggu. Jika `Retry-After` tersedia, boleh tampilkan sisa waktu tanpa membocorkan detail kredensial. |
| `5xx` | Kegagalan server; nyatakan belum dapat memastikan penghapusan berhasil, pertahankan sesi hingga hasil diketahui, dan jangan mengulang buta bila outcome request tidak pasti. Sediakan cara memuat ulang status sesi/masuk kembali. |

Per backend: maksimal lima konfirmasi gagal per akun pada jendela 15 menit, disimpan lintas sesi/perangkat. Konfirmasi salah, kosong, atau malformed ikut dihitung. UI tidak boleh mencoba mengakali limit dengan mengulang melalui sesi berbeda.

## 7. Keamanan dan ketahanan

- Target penghapusan ditentukan dari akun sesi backend; jangan mengirim ID user atau membangun URL target dari input.
- Operasi hanya POST + CSRF; tidak ada aksi GET destruktif.
- Jangan log/analytics password, cookie session, CSRF, atau body kredensial.
- Jangan membedakan atau menampilkan apakah username cocok ketika konfirmasi gagal.
- Jangan menyimpan kredensial konfirmasi dalam state persisten, clipboard, atau pesan.
- Cegah tap ganda; setelah sukses, hapus data privat dari memory/cache lokal. Saat berganti akun, data sesi sebelumnya tidak boleh terlihat.
- Kegagalan jaringan pada request destruktif berpotensi membuat hasil tidak diketahui. Jangan mengulang POST otomatis; tampilkan status tidak pasti dan lakukan pemeriksaan sesi yang aman/arah ke login. Jangan mengklaim berhasil tanpa respons sukses.
- Bila proses server merespons kegagalan, jangan menghapus sesi lokal seolah-olah penghapusan berhasil kecuali sesi memang dinyatakan tidak valid.

## 8. Kriteria penerimaan

- [ ] Tombol hapus akun tersedia hanya dari Akun pemilik sesi (dan tidak ditawarkan untuk staff/superuser yang diketahui); endpoint tetap menolak request tanpa hak.
- [ ] Akun yang profilnya belum lengkap tetap dapat mengakses konfirmasi penghapusan.
- [ ] Konfirmasi menerangkan sifat permanen dan membedakan jelas hapus akun dari hapus profil.
- [ ] Copy dampak data mencerminkan tepat cakupan backend aktif: akun, profil, sesi; belum menyatakan penghapusan modul terkait sebelum tersedia.
- [ ] Username dan password saat ini wajib dimasukkan, dikirim hanya melalui HTTPS/kontrak API, tidak disimpan atau dicatat.
- [ ] Konfirmasi invalid memberikan pesan generik; tidak menunjukkan input mana yang salah; password tidak diisi ulang.
- [ ] `429` diperlakukan sebagai batas server yang harus dihormati, tanpa retry otomatis.
- [ ] POST memakai cookie sesi dan CSRF; GET tidak pernah menghapus data.
- [ ] Hanya `204` yang dianggap sukses definitif; setelahnya cookie dan seluruh data privat lokal dihapus serta pengguna kembali sebagai Guest.
- [ ] Error izin/staff/superuser dan error server tidak menghapus sesi/data secara keliru.
- [ ] Tidak ada klaim pemulihan, penghapusan gambar eksternal, atau penghapusan/anonymisasi listing/favorite/report/guide yang belum diterapkan.

## 9. Checklist implementasi

Semua item berikut belum selesai sampai UI/API mobile dibuat serta diverifikasi terhadap backend yang aktif.

### Aksi Akun dan layar konfirmasi

- [ ] Aksi **Hapus akun** tersedia di area Member sesuai desain, dibedakan secara visual dari Keluar dan penghapusan profil.
- [ ] Guest tidak dapat membuka alur destruktif; akun login dengan profil belum lengkap tetap bisa menghapus akunnya.
- [ ] Staff/superuser ditolak server-side; UI tidak menjadikan penyembunyian tombol sebagai kontrol keamanan.
- [ ] Layar/dialog khusus menyatakan penghapusan permanen dan tidak dapat dibatalkan.
- [ ] Copy konfirmasi hanya menjanjikan penghapusan akun, profil, dan sesi yang saat ini dijamin API; cakupan data modul lain dinyatakan belum terintegrasi.
- [ ] Form mewajibkan username dan password akun saat ini; password tersamarkan dan tidak pernah dipertahankan setelah submit gagal.
- [ ] Aksi batal tidak mengubah akun/sesi; konfirmasi dinonaktifkan saat request berjalan untuk mencegah tap ganda.

### Request API dan keamanan

- [ ] Request mengirim `POST /api/v1/accounts/delete/` dengan username/password dan memakai cookie session + CSRF.
- [ ] Target selalu akun dari sesi backend; tidak ada `user_id`/akun target dari URL atau payload.
- [ ] Tidak ada GET destruktif atau pengulangan POST otomatis pada timeout/hasil tidak diketahui.
- [ ] Kredensial, cookie sesi, dan token CSRF tidak masuk log, analytics, clipboard, pesan error, atau penyimpanan persisten.
- [ ] Error konfirmasi `400` generik, tidak membedakan username salah dari password salah.
- [ ] `403` staff/superuser/izin, `401` sesi invalid, `429` limit, dan `5xx` dipetakan ke UI masing-masing tanpa klaim sukses palsu.
- [ ] `429` menghormati rate limit server lima kegagalan per 15 menit; bila ada `Retry-After`, waktu ditampilkan tanpa informasi sensitif.
- [ ] Hanya respons `204` yang menandai penghapusan sukses definitif.

### Pembersihan sesi dan recovery

- [ ] Setelah `204`, hapus cookie sesi, akun, status profil, flag moderator, kontak, dan seluruh cache/state privat lokal.
- [ ] Setelah sukses, arahkan pengguna ke Beranda sebagai Guest dan tampilkan feedback penghapusan berhasil.
- [ ] Pada kegagalan validasi/izin/server, sesi lokal dipertahankan kecuali backend menyatakan sesi invalid.
- [ ] Pada timeout/hasil tidak diketahui, jangan retry buta atau mengklaim berhasil; sediakan pemeriksaan sesi/recovery aman.
- [ ] Username dapat digunakan kembali untuk akun baru tanpa memulihkan data akun lama (konfirmasi sesuai hasil backend).

### Pengujian

- [ ] Service test mencakup payload, cookie/CSRF, `204`, `400`, `401`, `403`, `429`, `5xx`, timeout, dan tidak ada retry otomatis.
- [ ] Widget test mencakup Guest/Member/incomplete/staff/superuser, konfirmasi, cancel, validasi, loading, kegagalan, sukses, dan pembersihan sesi.
- [ ] Tes memastikan pesan error tidak membedakan field konfirmasi dan password tidak ditampilkan kembali.
- [ ] Verifikasi integration terhadap backend memastikan efek penghapusan akun, profil, dan sesi sesuai kontrak deployment aktif.
- [ ] Penghapusan listing/favorite/report/guide hanya ditandai selesai setelah integrasi backend dan kebijakan retensi masing-masing diverifikasi secara terpisah.
- [ ] `flutter analyze` dan `flutter test` lulus untuk alur penghapusan akun.

## 10. Di luar lingkup

- Hapus profil saja; endpoint itu belum tersedia dan dijelaskan dalam spesifikasi profil mobile.
- Masa tenggang, soft delete, pemulihan akun/konten, hapus mandiri staff/superuser.
- Penghapusan data listing/favorite/report/guide sebelum backend terintegrasi dan diverifikasi.
- Menghapus file yang disimpan layanan gambar eksternal.
