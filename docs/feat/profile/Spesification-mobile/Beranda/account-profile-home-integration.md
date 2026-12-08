# Spesifikasi Integrasi Akun dan Profil pada Beranda Mobile

## 1. Tujuan dan cakupan

Dokumen ini membatasi bagaimana status akun/profil berinteraksi dengan Beranda, navigasi utama, dan pintasan terkait pada aplikasi Flutter. Template Beranda: [`../../Template/Beranda/Tampilan-beranda.txt`](../../Template/Beranda/Tampilan-beranda.txt). Aturan akun/profil mengikuti [`../profil/account-profile-mobile-specification.md`](../profil/account-profile-mobile-specification.md) dan kontrak Django pada [`../../Spesification-Django/accounts-profiles-api-specification.md`](../../Spesification-Django/accounts-profiles-api-specification.md).

Dokumen ini tidak mendefinisikan ulang fitur Beranda atau listing. Ia menetapkan perpindahan Guest/Login/Onboarding/Member dan perlindungan data ketika berpindah layar.

### Status saat ini

Beranda mobile mengambil listing dari API, tetapi favorit, notifikasi, dan beberapa navigasi masih pratinjau/lokal. Akun belum beralih ke tampilan Member setelah login. Integrasi sesi penuh ke Beranda/Akun adalah target, bukan status yang sudah selesai.

## 2. Prinsip akses

- Beranda adalah area publik dan harus dapat dilihat Guest, akun login belum lengkap, maupun Member.
- Sesi login saja tidak memberikan hak Member. Member memerlukan profil dengan `display_name` nonblank.
- Aksi member harus memeriksa sesi/kelengkapan profil pada server dan menggunakan alur gerbang mobile: Guest → Masuk/Daftar; akun incomplete → onboarding; Member → lanjutkan aksi.
- Data akun privat dan kontak penjual tidak boleh dimuat/ditampilkan pada Beranda publik hanya karena ada sesi cookie yang tersimpan.
- Perubahan state sesi (login, onboarding selesai, logout, sesi kadaluarsa, hapus akun) memperbarui tampilan lintas tab secara konsisten.

## 3. Struktur UI dan navigasi

Mengacu template Beranda, bagian ini mempertahankan:

1. Header Pakelagi dengan pencarian dan ikon Favorit/Notifikasi sesuai kemampuan produk.
2. Hero **“Dipakai lagi, dicintai lagi.”** dan pencarian.
3. Chip kategori, banner, **Baru masuk**, **Jelajahi kategori**, **Pilihan di [kota]**, **Dari jurnal**, dan CTA **Pasang iklan**.
4. Bottom navigation: **Beranda, Katalog, Jual, Jurnal, Akun**.

Konten dan angka contoh pada mockup bukan konstanta. Beranda tidak boleh menampilkan nama akun/kota profil yang direka bila tidak tersedia. Data kota profil dapat dipakai pada bagian personalisasi hanya setelah profil sendiri dimuat dan lengkap; bila tidak, gunakan konten publik/kota pilihan yang dilabeli jelas, bukan “dekat kamu” yang tidak berdasar lokasi.

## 4. Alur navigasi terkait akun/profil

### 4.1 Dari Guest

- Tapping bottom tab **Akun** membuka layar akun Guest dengan CTA Masuk/Daftar.
- Aksi member dari Beranda (contohnya favorit, kontak penjual, atau pasang listing) membuka autentikasi dengan tujuan lokal yang aman.
- Jika login sukses dan profil belum lengkap, arahkan ke onboarding sebelum aksi member. Setelah onboarding berhasil, lanjutkan aksi jika konteks masih valid; jika pengguna membatalkan, tetap di area publik.
- Pencarian, katalog publik, detail listing publik, dan konten Beranda tidak mewajibkan login kecuali aturan khusus listing berlaku.

### 4.2 Dari akun login yang belum lengkap

- Beranda tetap tersedia.
- Pintasan member yang disyaratkan backend (misalnya Jual) menjelaskan bahwa nama tampilan diperlukan, membuka onboarding, dan mengulangi aksi setelah profil tersimpan.
- Jangan membuat redirect global Beranda → onboarding. Jangan menandai profil lengkap berdasarkan status HTTP yang tidak spesifik.

### 4.3 Dari Member

- Tab **Akun** menampilkan ringkasan identitas dan pintasan Member sesuai dokumen Profil.
- **Lihat etalase** membuka profil publik milik sesi saat ini; email akun tidak boleh muncul di etalase.
- Ikon Favorit dari header Beranda hanya menjalankan alur favorit sesuai status autentikasi dan spesifikasi Favorit. Jika guest, minta login; jika incomplete, onboarding sesuai izin backend.
- CTA **Pasang iklan** menuju tab Jual. Tab tersebut meminta sesi login dan profil lengkap.

### 4.4 Logout, kedaluwarsa, dan penghapusan akun

- Logout dari Akun membersihkan sesi, profil ringkas, flag moderator, kontak, dan cache privat lalu tampilan Akun kembali ke Guest. Beranda publik tetap aktif.
- Jika sesi kedaluwarsa di backend, jangan menampilkan aksi member sukses memakai state lokal lama; bersihkan sesi dan kembali ke Guest dengan feedback login ulang.
- Jika hapus akun berhasil, terapkan pembersihan yang sama seperti logout dan arahkan ke Beranda sebagai Guest. Detail batas penghapusan ada di [Spesifikasi Penghapusan Akun Mobile](../profil/account-deletion-mobile-specification.md).

## 5. Kebijakan data dan state lintas tab

- `ApiSession` adalah sumber state autentikasi bersama bagi Beranda, Katalog, Jual, Jurnal, dan Akun. Jangan membuat session kedua khusus Beranda.
- Cookie sesi dan CSRF ditangani bersama oleh `ApiSession`; request tulis mematuhi CSRF backend.
- Saat sesi berubah, widget yang bergantung pada login/profil perlu membangun ulang atau memuat ulang data relevan tanpa memuat ulang konten publik secara tidak perlu.
- Cache favorit, profil privat, email akun, dan kontak harus dibatasi pada sesi/user yang benar serta dikosongkan saat logout/pergantian akun. Jangan menyimpan password.
- Jika backend lama tidak mengenal field tambahan, mobile mengabaikan field opsional secara aman. Kegagalan endpoint tambahan tidak boleh membuat Beranda publik crash.
- `profileComplete` merupakan ringkasan yang berasal dari respons login/registrasi, onboarding, atau pemeriksaan backend yang valid. Jika tidak diketahui, jangan memberikan hak member secara optimistis.

## 6. API dan dependensi

Beranda publik tidak memerlukan endpoint profil sendiri. Endpoint akun/profil yang mungkin terlibat:

| Kebutuhan | Endpoint |
|---|---|
| Login | `POST /api/v1/accounts/login/` |
| Registrasi | `POST /api/v1/accounts/register/` |
| Keluar | `POST /api/v1/accounts/logout/` |
| Onboarding profil | `POST /api/v1/profiles/` |
| Ringkasan profil sendiri/email/kewenangan | `GET /api/v1/profiles/me/` — hanya Member lengkap |
| Baca profil publik | `GET /api/v1/profiles/{user_id}/` |

Email akun tidak termasuk respons profil publik. Kontak publik dikirim hanya kepada pemilik atau Member lengkap. Etalase listing API mobile tidak tercantum dalam kontrak API Django dasar dan merupakan dependensi tambahan sebagaimana dicatat di spesifikasi Profil.

## 7. Kriteria penerimaan

- [ ] Beranda dan konten publik dapat dibuka tanpa login dan tidak mengarahkan Guest otomatis ke onboarding.
- [ ] Tab Akun mencerminkan state Guest/Member; state berubah setelah login, onboarding, logout, sesi habis, dan hapus akun.
- [ ] Aksi member dari Guest meminta login; akun incomplete diminta melengkapi profil sebelum aksi; setelah sukses aksi dapat dilanjutkan bila aman.
- [ ] Beranda tidak mengarang nama/kota atau menggunakan lokasi profil yang belum tersedia.
- [ ] Email akun dan kontak privat tidak bocor ke UI publik, log, atau cache yang digunakan lintas sesi.
- [ ] Ikon/CTA yang belum terintegrasi tidak diberi perilaku sukses palsu; error API tambahan ditampilkan tanpa crash.
- [ ] Logout/penghapusan akun membersihkan seluruh state privat, sementara konten publik Beranda tetap dapat digunakan.
- [ ] Navigasi tetap sesuai template: Beranda, Katalog, Jual, Jurnal, Akun.

## 8. Checklist implementasi

Checklist berikut memecah integrasi state akun/profil di Beranda dan navigasi. Item adalah pekerjaan target mobile, bukan klaim fitur telah tersedia.

### State sesi bersama dan navigasi

- [ ] Beranda, Katalog, Jual, Jurnal, dan Akun menggunakan satu `ApiSession` bersama; tidak ada session state duplikat per tab.
- [ ] Login, registrasi, onboarding selesai, logout, sesi kadaluarsa, dan penghapusan akun memicu pembaruan state lintas tab.
- [ ] Bottom navigation tetap Beranda, Katalog, Jual, Jurnal, Akun dan tab Akun merender Guest/Member sesuai sesi aktual.
- [ ] Guest dapat membuka Beranda dan konten publik tanpa diarahkan paksa ke login/onboarding.
- [ ] Tombol Masuk/Daftar di Akun Guest membuka alur autentikasi nyata; tidak hanya snackbar pratinjau setelah fitur diimplementasikan.
- [ ] Aksi member menyimpan tujuan lokal yang aman dan dapat melanjutkannya setelah autentikasi/onboarding sukses bila konteks masih valid.

### Gerbang login dan kelengkapan profil

- [ ] Aksi yang mensyaratkan login membedakan Guest dari user login incomplete.
- [ ] Guest diarahkan ke Masuk/Daftar; user incomplete diarahkan ke onboarding; Member lanjut ke aksi.
- [ ] Backend tetap memverifikasi hak dan kelengkapan profil; status lokal hanya ringkasan, bukan izin.
- [ ] Respons `403 profile_incomplete` membuka onboarding; `403` lain/401 sesi kedaluwarsa tidak disalahartikan sebagai profil incomplete.
- [ ] Setelah sesi expired, kredensial/cookie/state privat dibersihkan dan UI meminta login ulang.
- [ ] Redirect tidak menerima tujuan eksternal dan tidak membuat loop dari Beranda ke onboarding.

### Data privat dan personalisasi Beranda

- [ ] Beranda tidak menampilkan email akun, kontak penjual, atau data privat profil.
- [ ] Data profil/kota hanya digunakan setelah berhasil dimuat dari server dan bila ada alasan UI yang disepakati.
- [ ] Tidak ada klaim “dekat kamu” atau jarak berbasis lokasi perangkat tanpa izin/sumber lokasi yang disetujui.
- [ ] Cache privat dan favorit dipisahkan menurut sesi dan dibersihkan saat logout, pergantian akun, sesi expired, atau hapus akun.
- [ ] Error endpoint profil/favorit tambahan tidak menyebabkan konten publik Beranda crash.
- [ ] Tombol favorit, notifikasi, jurnal, dan lainnya tidak menampilkan hasil sukses palsu saat fungsinya belum terhubung.

### Integrasi Jual, Akun, dan penghapusan

- [ ] CTA **Pasang iklan** menuju tab Jual yang meminta login dan profil lengkap sesuai backend.
- [ ] Tab Akun Member menampilkan pintasan profil dan aktivitas sesuai data aktual serta toleran bila modul tertentu gagal.
- [ ] Logout mengembalikan Akun ke Guest dan membiarkan Beranda publik dapat digunakan.
- [ ] Penghapusan akun sukses membersihkan state lintas tab dan kembali ke Beranda sebagai Guest.
- [ ] State moderator/role yang tidak tersedia di backend bersifat false/tidak berhak secara default; UI tidak memberi akses berdasarkan mockup.

### Pengujian integrasi

- [ ] Widget test mencakup Beranda Guest/incomplete/Member, tab Akun yang berubah setelah login/logout, dan navigasi member gate.
- [ ] Tes mencakup guest menuju login, login incomplete menuju onboarding, onboarding sukses melanjutkan aksi, dan cancel kembali ke konten publik.
- [ ] Tes sesi expired dan logout memastikan email/kontak/cache privat tidak tertinggal.
- [ ] Tes memverifikasi error API member tidak menjatuhkan Beranda publik dan tujuan redirect tidak bisa eksternal.
- [ ] `flutter analyze` dan `flutter test` lulus untuk alur integrasi akun/beranda.

## 9. Di luar lingkup

- Spesifikasi konten, pencarian, filter, listing, Favorit, Jurnal, Moderasi, dan Laporan secara penuh.
- Perubahan backend/API.
- Pelacakan lokasi perangkat atau klaim jarak “dekat kamu” tanpa sumber lokasi yang disetujui.
