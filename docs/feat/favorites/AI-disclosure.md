# AI Disclosure — Modul Saved Favorites (Mobile)

Penanggung jawab: David Liman (`2506601956`)

Selama Proyek Akhir Semester, saya memakai **Claude Code** sebagai asisten pemrograman di repositori ini dan di repositori backend `pakelagi`. Model yang dipakai adalah **Claude Opus 5.5** untuk sebagian besar pekerjaan dan **Claude Sonnet 5.5** untuk tugas yang lebih kecil. Semua perubahan saya tinjau, uji, lalu commit dan push sendiri.

## Modul Saved Favorites

- **Perencanaan:** membaca ketentuan tugas dan kode kelompok untuk menentukan cakupan modul Favorit, endpoint DRF yang dibutuhkan, dan langkah pengerjaannya.
- **Backend (repo `pakelagi`):** endpoint `GET/POST/PATCH/DELETE /api/v1/favorites/` dicek ulang, lalu ditambahkan ukuran, kondisi, dan kota listing pada respons favorit (`feat/favorites-listing-fields`, PR #38). Aplikasi Favorit versi web dari Proyek Tengah Semester dibuat dengan bantuan OpenAI Codex. Detailnya ada di `docs/feat/favorites/implementation.md` di repo backend.
- **Flutter:**
  - Model dan service favorit beserta `FavoritesStore`, sehingga status hati sama di semua layar.
  - Halaman **Favorit saya** dengan tab Semua/Tersedia/Terjual.
  - Bottom sheet **catatan pribadi**.
  - Tombol hati di Beranda, Katalog, dan detail listing.
  - Test memakai backend palsu (`test/favorites/`).
- **Dokumentasi:** bagian Saved Favorites di README dan penjelasan alur integrasinya dengan API.

## Integrasi dan rilis kelompok

Menjelang pengumpulan akhir, Claude Code juga membantu pekerjaan berikut:

- **Integrasi branch:** merge `feat/reports`, `feat/sustainable-guides`, dan `feat/profile` ke `dev`. Konfliknya diselesaikan dengan memakai `ApiSession` berbasis token, mengembalikan upload foto (`sendMultipart`) dan status moderator, lalu menyambungkan menu Akun ke halaman Laporan dan Draf jurnal.
- **Integrasi backend:**
  - Merge PR REST anggota lain (#39, #40, #43, #44, #46).
  - Memperbaiki `ReportSerializer`, yang masih memakai field `moderation_note` yang sudah dihapus dari model.
  - Menyesuaikan test profil dengan endpoint hapus profil.
  - Membawa `dev` ke `main` (PR #45 dan #48) supaya ter-deploy ke PWS.
- **Logo dan rilis:**
  - Logo aplikasi dirancang sebagai bentuk vektor di Figma lewat Figma MCP, lalu dipasang sebagai ikon launcher dengan `flutter_launcher_icons`.
  - Workflow GitHub Actions (`.github/workflows/release-apk.yml`) membangun APK bertanda tangan dan menerbitkannya sebagai GitHub Release.
- **Pengujian akhir:**
  - Menjalankan `flutter analyze` dan `flutter test`.
  - Menguji APK rilis di emulator Android terhadap PWS dengan akun uji yang lalu dihapus.
  - Membandingkan layar aplikasi dengan desain Figma.
  - Memperbaiki dua bug: tombol moderasi laporan yang tampil untuk non-moderator, dan jumlah favorit di halaman Akun yang tidak ter-update.
- **Dokumentasi:** memperbarui README (status modul, alur integrasi, tautan APK).

## Batasan

- AI tidak memiliki akses ke akun pribadi anggota. Langkah yang membutuhkan login, seperti pengaturan secrets keystore dan Bitrise, dilakukan sendiri oleh saya.
- Kode milik anggota lain hanya diubah sebatas yang perlu untuk menyelesaikan konflik merge dan memperbaiki bug integrasi. Perubahan itu tercatat di commit masing-masing.
