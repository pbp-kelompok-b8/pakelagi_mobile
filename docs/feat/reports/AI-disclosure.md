# AI Disclosure — Modul Reports & Moderation (`pakelagi_mobile`)

## Identitas Pengembang
* **Nama:** Clevraldo Limuel
* **NPM:** 2506656583
* **Modul:** Reports & Moderation (Aplikasi Mobile Flutter)
* **Alat AI yang Digunakan:** Google Gemini (melalui NotebookLM / Gemini Chat)

## Tujuan dan Cakupan Penggunaan AI
Dalam pengembangan modul **Reports & Moderation** pada `pakelagi_mobile`, kecerdasan buatan (AI) digunakan sebagai asisten pemrograman (*coding assistant*) untuk mempercepat analisis kode, perancangan antarmuka, serta pemecahan masalah (*debugging*) dengan rincian sebagai berikut:

1. **Navigasi dan Manajemen Sesi Autentikasi:**
   Membantu memperbaiki pemanggilan *handler* navigasi pada `MainShell` serta menerapkan pola pengecekan status login (`ApiSession` dengan `ListenableBuilder` dan `showListingLoginSheet`) pada halaman laporan agar konsisten dengan modul lain di aplikasi.
2. **Pembuatan dan Penyesuaian UI Modul Reports:**
   Membantu menyusun kerangka halaman daftar laporan pengguna (`MyReportsPage`), formulir pelaporan listing (`ReportFormPage`), halaman moderasi admin (`ModerationReportsPage`), serta penyesuaian desain/tipografi (`ListingColors`, `listingTitleStyle`) agar selaras dengan identitas visual aplikasi.
3. **Validasi Aturan Bisnis & Integrasi API DRF:**
   Membantu merancang pengecekan pra-pengiriman (*pre-submission check*) untuk mencegah duplikasi laporan pada listing yang sama (termasuk penyesuaian perbandingan tipe data `String` dan `int` pada `listingId`), penanganan status listing `Hidden` pada `ListingDetailPage`, serta penyelarasan *endpoint* dan *serializer* moderasi dengan backend Django REST Framework.
4. **Debugging Lingkungan Pengembangan:**
   Membantu mengidentifikasi kendala konfigurasi lokal saat menjalankan Flutter Web/Emulator dengan server Django lokal maupun PWS (seperti batasan CORS pada Chrome, konfigurasi `--dart-define`, serta peringatan *build* Gradle/JDK dan instalasi ADB).

## Verifikasi dan Tanggung Jawab Pengembang
Seluruh kode, saran arsitektur, dan solusi yang dihasilkan oleh AI telah ditinjau ulang, dimodifikasi, diintegrasikan secara manual ke dalam struktur proyek `pakelagi_mobile`, serta diuji fungsionalitasnya terhadap *endpoint* backend Pakelagi sebelum di-*commit* ke repositori. Pengembang bertanggung jawab penuh atas kebenaran logika, keamanan, dan kualitas kode yang dikumpulkan.