# AI Disclosure — Modul Sustainable Guides (Jurnal)

Dokumen ini menjelaskan secara transparan bagaimana alat bantu AI (Google Gemini) dimanfaatkan selama pengembangan modul **Sustainable Guides (Jurnal)** pada aplikasi Flutter **Pakelagi**.

## Ruang Lingkup Penggunaan AI

1. **Referensi Implementasi & Proses Belajar Mandiri**

   * AI digunakan sebagai pendamping belajar dan referensi struktur kode Flutter (layout UI, integrasi REST API dengan `ApiSession`, rendering Markdown native, serta navigasi antarmodul seperti `LoginPage`, `RegisterPage`, dan `PublicProfilePage`).

   * Seluruh kode implementasi **diketik ulang secara manual** oleh pengembang sebagai sarana belajar, termasuk menuliskan dan memahami komentar penjelasan pada setiap bagian kode agar alur kerja widget, *state management*, dan komunikasi API benar-benar dipahami.

2. **Pembuatan Unit Test & Widget Test**

   * AI membantu merancang struktur pengujian pada direktori `test/sustainable_guides/` (termasuk pembuatan *mock API* `FakeGuideApi` berbasis `MockClient`, unit test model & service, serta widget test untuk `JurnalPage`, `GuideDetailPage`, `MyDraftsPage`, dan `GuideFormPage`).

3. **Debugging & Perbaikan Bug**

   * AI membantu menganalisis dan menyelesaikan beberapa kendala teknis selama pengembangan, antara lain:

     * Penanganan *layout overflow* (`RenderFlex`) pada form di layar berukuran kecil/test viewport.

     * Perbaikan *state* dan *scrolling* pada widget test (`Key` pada pemanggilan ulang widget dan `ensureVisible`).

     * Penyesuaian error handling DRF (validasi per field `400` dan pembedaan `403 profile_incomplete` vs sesi tidak valid).

     * Penyelarasan fitur renderer Markdown Flutter (tabel, blok kode, gambar, dan tautan aktif) dengan `sustainableguides/rendering.py` di backend Django.

     * Penyelesaian *merge conflict* Git dan alur *Hot Restart* saat penambahan field `late`.

## Tanggung Jawab Pengembang

Seluruh kode yang masuk ke repositori telah ditinjau, diketik, diuji secara lokal (`flutter analyze`, `flutter test`, dan pengujian langsung di emulator/browser), serta dipahami oleh pengembang sebelum di-*commit* dan digabungkan ke branch pengembangan utama.

## Tautan Percakapan AI

* **Link Chat AI:** https://share.gemini.google/4nCH2ZJiQY9B