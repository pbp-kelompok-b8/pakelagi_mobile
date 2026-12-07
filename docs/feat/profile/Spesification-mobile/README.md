# Spesifikasi Mobile Akun dan Profil

Dokumen di folder ini menerjemahkan aturan akun dan profil pada versi Django menjadi alur aplikasi Flutter. Django/DRF tetap menjadi sumber data dan validasi; aplikasi mobile mengirim JSON ke API dan tidak membuat salinan akun atau profil di penyimpanan lokal.

## Dokumen

| Area | Dokumen | Template acuan |
|---|---|---|
| Autentikasi | [Autentikasi Akun Mobile](Authentication/account-authentication-mobile-specification.md) | `../Template/Authentication/Masuk-template.txt`, `Daftar-template.txt` |
| Profil dan Akun | [Profil dan Halaman Akun Mobile](profil/account-profile-mobile-specification.md) | `../Template/profil/Lengkapi-profil.txt`, `Tampilan-akun-guest.txt`, `tampilan-akun-member-admin.txt` |
| Penghapusan akun | [Penghapusan Akun Mobile](profil/account-deletion-mobile-specification.md) | `../Template/profil/tampilan-akun-member-admin.txt` |
| Beranda | [Integrasi Akun/Profil pada Beranda](Beranda/account-profile-home-integration.md) | `../Template/Beranda/Tampilan-beranda.txt` |

Template `.txt` adalah mockup Flutter hasil ekspor desain, bukan kontrak endpoint atau bukti fitur sudah terimplementasi. Contoh nama, angka, lokasi, dan isi listing di mockup hanya data contoh.

## Istilah

- **Akun**: identitas login Django User, termasuk username, password, dan email akun opsional.
- **Profil**: data tampilan Pakelagi yang berelasi satu-ke-satu dengan akun. Akun dapat ada sebelum profil lengkap.
- **Guest**: pengguna yang tidak memiliki sesi login aktif.
- **Member**: pengguna login dengan `display_name` profil yang tidak kosong setelah whitespace awal/akhir di-trim.
- **Email akun** dan **email kontak penjual** adalah data yang berbeda. Email akun bersifat privat; email kontak penjual adalah nilai metode kontak profil yang dapat ditampilkan hanya kepada audiens berhak.
- **Moderator**: akun dengan `is_superuser=true` untuk akses fitur moderasi. `is_staff` saja tidak cukup untuk akses moderasi mobile.

## Status dan sumber kebenaran

Status di bawah merujuk pada dokumentasi dan kode yang ditinjau saat spesifikasi ini dibuat, bukan jaminan status deployment PWS.

| Bagian | Status yang diketahui |
|---|---|
| API DRF akun dan profil | Spesifikasi Django menyatakan endpoint registrasi, login, logout, penghapusan akun, onboarding, profil sendiri, dan profil publik tersedia. Ikuti kontrak API Django; verifikasi kompatibilitas deployment sebelum rilis mobile. |
| Sesi mobile | `lib/core/api_session.dart` telah menangani login/logout, cookie Django, token CSRF, serta `profileComplete`. Cookie hanya disimpan di memori dan tidak bertahan setelah aplikasi ditutup. |
| UI akun dan profil | Tab Akun yang ada masih menampilkan layar Guest; tombol Masuk/Daftar adalah pratinjau. Formulir onboarding/edit dan halaman Member belum terhubung. Login yang dapat dipakai saat ini berada di tab Jual. |
| Profil publik/etalase | API profil publik tersedia menurut spesifikasi Django. Etalase listing JSON khusus mobile belum ada pada kontrak API Django tersebut dan dicatat sebagai dependensi tambahan. |
| Hapus profil | Tidak ada endpoint penghapusan profil. Mockup menampilkan aksi “Hapus data profil”, tetapi spesifikasi ini tidak menjanjikan aksi itu berfungsi. |
| Hapus akun | Kontrak API mencakup penghapusan akun, profil, dan sesi terkait. Integrasi penghapusan data modul lain pada target produk belum dilakukan oleh implementasi akun/profil yang didokumentasikan. UI mobile belum tersedia. |

Rujukan utama: [`../Spesification-Django/profile-specification.md`](../Spesification-Django/profile-specification.md), [`../Spesification-Django/accounts-profiles-api-specification.md`](../Spesification-Django/accounts-profiles-api-specification.md), dan [`../Spesification-Django/account-deletion-specification.md`](../Spesification-Django/account-deletion-specification.md). Rancangan layar dan integrasi mobile sebelumnya juga tercatat di [`../../../superpowers/specs/2026-11-30-member-modules-design.md`](../../../superpowers/specs/2026-11-30-member-modules-design.md); rencana tersebut bukan bukti implementasi telah selesai.

## Prinsip lintas layar

1. Semua data akun/profil yang otoritatif berasal dari DRF; jangan menyimpan password atau membuat identitas akun lokal yang terpisah.
2. Pertahankan session authentication Django dan CSRF yang sudah dipakai `ApiSession`; jangan mengganti dengan token/JWT tanpa spesifikasi baru.
3. Hak akses dan kelengkapan profil diperiksa oleh backend. Pemeriksaan UI hanya membantu navigasi, bukan pengganti izin server.
4. Guest tetap dapat membuka area publik, termasuk Beranda dan profil publik. Aksi member meminta login, lalu onboarding bila `profile_complete=false`.
5. Perbedaan template, kontrak Django, dan kebutuhan API mobile harus dicatat sebagai adaptasi/dependensi, bukan diasumsikan setara.
6. UI menggunakan Bahasa Indonesia dan mengikuti gaya template mobile Pakelagi, tetapi ukuran contoh pada mockup tidak boleh menyebabkan konten terpotong pada ukuran layar lain.
