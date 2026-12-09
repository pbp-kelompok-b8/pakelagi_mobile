# AI Disclosure — Fitur Akun dan Profil Pakelagi

## 1. Pernyataan penggunaan AI

AI digunakan sebagai alat bantu dalam analisis kebutuhan, penyusunan spesifikasi, implementasi, penulisan tes, review, perbaikan bug, dan refactoring fitur akun serta profil Pakelagi. Bantuan tersebut mencakup pembuatan dan perubahan kode di aplikasi Django/backend dan Flutter/mobile, bukan hanya penyuntingan bahasa atau pemberian saran.

Dokumen ini merangkum transkrip sesi yang tersedia di direktori [`AI Disclosure/`](./), ditambah catatan sesi perbaikan etalase. Dua berkas, [`session-2337e642-13b2-49d5-9a5a-0c78da54d323.md`](session-2337e642-13b2-49d5-9a5a-0c78da54d323.md) dan [`session-617769f7-0f97-4de9-a3d3-208a0726cbd4.md`](session-617769f7-0f97-4de9-a3d3-208a0726cbd4.md), mencatat **Session ID yang sama** dan memuat percakapan yang tumpang tindih; keduanya tidak dihitung sebagai dua proyek independen. Nama model dan penyedia AI tidak selalu tercantum, sehingga dokumen ini tidak mengatribusikan pekerjaan kepada model atau penyedia tertentu.

## 2. Cakupan kontribusi AI

| Area | Bantuan AI yang tercatat |
|---|---|
| Analisis kebutuhan dan spesifikasi | Membaca spesifikasi Django/mobile dan template, menemukan ketidakjelasan atau konflik, mengajukan pertanyaan klarifikasi, serta membantu merumuskan alur, batas akses, kriteria penerimaan, dan checklist. |
| Domain akun dan profil | Membantu menyusun model serta layanan akun/profil, registrasi, autentikasi, onboarding, edit profil, halaman Akun, gerbang Member, profil publik, dan batas antara profil dengan akun. |
| Keamanan dan privasi | Membantu menerapkan pemisahan email akun privat dari kontak penjual, pembatasan akses kontak, token in-memory untuk Flutter, penanganan sesi usang, validasi tautan, CORS untuk Flutter Web, CSRF untuk sesi website, serta pemulihan aman setelah kegagalan autentikasi. |
| Penghapusan profil dan akun | Membantu membedakan penghapusan profil dari penghapusan akun, mengimplementasikan alur penghapusan profil, serta mengintegrasikan konfirmasi dan penanganan hasil penghapusan akun pada mobile sesuai endpoint yang sudah tersedia. |
| UI/UX | Membantu menyesuaikan halaman Daftar/Masuk, onboarding/edit profil, halaman Akun, profil publik, serta layar hapus profil/akun dengan template dan pola visual yang diminta. Perubahan tampilan dilakukan dengan tujuan mempertahankan alur yang sudah ada. |
| Integrasi listing dan etalase | Membantu menelusuri penyebab 404 pada etalase, membandingkan kontrak mobile dengan route backend, menambahkan endpoint JSON storefront pada workspace backend, dan mengubah pesan error mobile agar 404 tidak otomatis dianggap sebagai profil belum lengkap. |
| Pengujian | Membantu menulis dan memperbarui tes unit, API, dan widget; menjalankan siklus red → green pada beberapa perubahan; serta menguji validasi, navigasi, privasi, status error, pergantian sesi, etalase, dan aksesibilitas. |
| Review dan refactoring | Membantu meninjau kesesuaian implementasi dengan standar dan spesifikasi, menangani temuan regresi, memisahkan tanggung jawab modul, dan memperbarui dokumentasi teknis. |

Bantuan yang tercatat pada transkrip tidak berarti setiap saran AI diterapkan. Pengguna beberapa kali membatasi lingkup, memilih di antara alternatif, mengoreksi arah implementasi, dan meminta perubahan minimal.

## 3. Peran dan keputusan pengguna

Pengguna memberikan tujuan, spesifikasi, template, persetujuan seam pengujian pada sesi tertentu, batas perubahan, dan koreksi. Keputusan penting yang tercatat antara lain:

- Memulai akun dengan username dan password; email akun boleh ditambahkan sebagai data opsional yang belum diverifikasi. Verifikasi email/telepon dan layanan OTP ditunda.
- Menetapkan `display_name` sebagai satu-satunya field wajib untuk menyelesaikan onboarding. Bio, kota, gambar, dan kontak bersifat opsional.
- Memisahkan email akun yang privat dari metode kontak penjual yang dapat ditampilkan sesuai hak akses.
- Mewajibkan onboarding sebelum akses fitur Member, sambil mempertahankan akses ke halaman publik dan alur akun yang relevan.
- Membedakan penghapusan profil dari penghapusan akun: penghapusan profil tidak menghapus akun; penghapusan akun adalah tindakan permanen tersendiri.
- Menunda fitur atau integrasi yang kontraknya belum tersedia, dan meminta UI tidak menampilkan data mock seolah-olah data produksi.
- Meminta alur autentikasi menggunakan token DRF pada Flutter; Flutter Web tetap memerlukan CORS, sedangkan website berbasis sesi tetap menggunakan perlindungan CSRF.
- Meminta implementasi seminimal mungkin dan membatasi tugas ke bagian yang disebutkan, misalnya autentikasi, onboarding, profil publik, CORS, atau penghapusan.
- Mengoreksi target direktori dan branch untuk pekerjaan tampilan profil publik: workspace `coba2/pakelagi_mobile` dan branch `feat/fixing1`, bukan branch `feat/profile` pada workspace lain.
- Pada masalah etalase, mengonfirmasi bahwa nama tampilan sudah tersimpan dan memberikan tangkapan layar yang menunjukkan judul etalase tampil, tetapi kontennya menghasilkan pesan 404.

Persetujuan pada percakapan menunjukkan pengarahan dan pengambilan keputusan, tetapi tidak dengan sendirinya membuktikan bahwa pengguna memeriksa setiap perubahan kode atau menjalankan sendiri semua tes.

## 4. Ringkasan sumber percakapan

| Sumber | Pekerjaan atau konteks yang dibahas |
|---|---|
| [`session-3c6f28f6-a2b0-4dd5-8f05-bc7dd0cbd670.md`](session-3c6f28f6-a2b0-4dd5-8f05-bc7dd0cbd670.md) | Diskusi struktur branch, penyusunan spesifikasi akun/profil, implementasi autentikasi Django awal, kemudian penambahan tes registrasi dan login. |
| [`session-6a2d7ba5-d038-49b8-9fe1-dcad8939edfe.md`](session-6a2d7ba5-d038-49b8-9fe1-dcad8939edfe.md) | Klarifikasi domain, keputusan produk, penyusunan spesifikasi utama dan dokumen fitur, serta checklist implementasi. Percakapan ini mencakup beberapa topik Git dan stack yang menjadi konteks, bukan semuanya perubahan kode. |
| [`session-d831fba3-832c-4b6f-bd36-120ac5a61641.md`](session-d831fba3-832c-4b6f-bd36-120ac5a61641.md) | Spesifikasi mobile account/profile, status implementasi, checklist autentikasi, profil, penghapusan, dan integrasi Beranda. |
| [`session-ec5b91e6-e2d3-4009-9f54-d2bb2f82f44a.md`](session-ec5b91e6-e2d3-4009-9f54-d2bb2f82f44a.md) | Integrasi API/state sesi Flutter, layar Daftar dan Masuk, navigasi, model/service profil, serta implementasi onboarding/edit pada sesi yang tersedia. |
| [`session-30b5b778-74d0-440c-95e5-5696bddfac5c.md`](session-30b5b778-74d0-440c-95e5-5696bddfac5c.md) | Onboarding/edit, gerbang Member dan halaman Akun, batas penghapusan profil, serta penyesuaian UI/UX terhadap template. |
| [`session-2337e642-13b2-49d5-9a5a-0c78da54d323.md`](session-2337e642-13b2-49d5-9a5a-0c78da54d323.md) dan [`session-617769f7-0f97-4de9-a3d3-208a0726cbd4.md`](session-617769f7-0f97-4de9-a3d3-208a0726cbd4.md) | Salinan/tumpang tindih satu rangkaian sesi Flutter: autentikasi dan route guard, profil sendiri/publik, CORS, penghapusan profil/akun, dan penyesuaian UI. Riwayat dalam transkrip membedakan beberapa workspace dan branch. |
| [`session-da54bdbc8ffeE43HqqLCCe6ggu.md`](session-da54bdbc8ffeE43HqqLCCe6ggu.md) | Catatan sesi perbaikan terbaru etalase: diagnosis endpoint 404, perubahan backend/mobile, tes, dan batas deployment. |

## 5. Pengujian, commit, dan batas bukti

Transkrip mencatat penggunaan tes Django, tes unit/API/widget Flutter, `flutter analyze`, Django system checks, build Web/APK, serta review terhadap standar dan spesifikasi. Hasil yang dilaporkan berbeda karena berasal dari tahapan, cakupan tes, workspace, dan branch yang berbeda; angka-angka berikut **tidak boleh dijumlahkan**:

- Pada pekerjaan Django awal, `manage.py test` pertama kali menemukan **0 test** sesuai batas awal yang diminta. Setelah pengguna meminta tes, transkrip melaporkan **27/27 tes** autentikasi lulus.
- Pada rangkaian mobile awal, transkrip melaporkan tes bertahap untuk `ApiSession`, registrasi, login, navigasi, dan model/service profil; hitungan full-suite yang disebut berubah seiring cakupan dan isi workspace.
- Pada rangkaian Flutter yang lebih baru, transkrip melaporkan full-suite **220**, **253**, dan **272** tes pada tahap yang berbeda; beberapa build Web/APK juga dilaporkan berhasil.
- Untuk backend/CORS dan penghapusan profil, transkrip melaporkan suite backend **769–775 tes**, dengan **3 dilewati** pada beberapa laporan, selain tes terarah.
- Pada perbaikan etalase yang didokumentasikan dalam sesi ini, perintah `python manage.py test listings.test_api` menghasilkan **41 tes lulus**; `flutter test test/listings/storefront_page_test.dart` menghasilkan **2 tes lulus**; dan `flutter analyze` pada file storefront yang diperiksa melaporkan **tanpa issue**.

Sebagian transkrip mencatat commit, antara lain `0aa745a`, `fd43d91`, `1e1672e`, `2f8f701`, `97371d2`, `b7820a0`, `929c316`, `a048473`, `0632905`, `fcc334f`, `89769a8`, `e9c96fd`, `f08aeb3`, `50b1c67`, dan `5eaf72d`. Informasi itu adalah riwayat yang **dilaporkan pada sesi masing-masing**. Workspace dan branch berubah selama percakapan; khususnya, pengguna kemudian menetapkan `coba2/pakelagi_mobile` dan `feat/fixing1` sebagai target untuk pekerjaan tertentu. Daftar ini bukan bukti bahwa semua commit berada pada branch yang sama, sudah di-push, atau masih menjadi keadaan HEAD saat ini.

**Batas bukti:** transkrip berisi laporan percakapan, bukan arsip lengkap seluruh tool call, diff, output terminal, atau laporan reviewer mentah. Hasil historis di atas tidak diaudit ulang oleh dokumen ini. Untuk perbaikan etalase, tes yang disebut di atas memang dijalankan pada workspace lokal saat sesi ini; tes tersebut tidak membuktikan integrasi dengan server produksi.

Review yang disebut sebagai review standar/spesifikasi bukan sertifikasi keamanan atau bukti review manusia independen. Tes otomatis dan build juga tidak membuktikan sistem bebas bug.

## 6. Keterbatasan dan pekerjaan yang belum diverifikasi

- Pada perbaikan etalase, backend lokal sebelumnya belum mendaftarkan route JSON yang diminta mobile. Endpoint `GET /api/v1/listings/sellers/<user_id>/` ditambahkan di workspace backend dan UI mobile kini memakai pesan 404 yang lebih netral. **Perubahan etalase terbaru belum di-commit, di-push, atau di-deploy.**
- Pengujian etalase dengan backend produksi, validasi ID penjual pada data nyata, dan verifikasi route pada deployment belum dilakukan. Etalase tidak akan berfungsi di server pengguna sampai perubahan backend yang sesuai dirilis; perbaikan pesan UI memerlukan aplikasi mobile yang memuat kode baru.
- Uji CORS terhadap origin Flutter Web production yang sebenarnya dan pemeriksaan konfigurasi deployment tidak dinyatakan selesai pada sesi etalase.
- Beberapa fitur dalam spesifikasi awal ditunda atau bergantung pada endpoint lain. Status historis tidak boleh dibaca sebagai jaminan bahwa seluruh fitur akun/profil, listing, moderasi, atau integrasi produksi sudah tersedia di semua branch.
- Gambar profil/sampul berbasis URL eksternal HTTPS tidak sama dengan upload, penyimpanan, atau pemindaian file gambar oleh server.
- Pemeriksaan UI melalui widget test tidak selalu disertai screenshot comparison atau pengujian manual lintas perangkat.
- Perubahan file generated Flutter desktop yang tampak di working tree pada sesi etalase dibiarkan dan tidak dimasukkan ke perubahan fitur yang dijelaskan.

Catatan ini membatasi klaim pada informasi yang tersedia dari sesi-sesi tersebut; status kode dapat berubah setelahnya.

## 7. Tanggung jawab penggunaan hasil AI

Hasil AI merupakan kontribusi yang memerlukan pemeriksaan pengembang. Tim tetap bertanggung jawab atas kesesuaian kode dengan spesifikasi, keamanan dan privasi, review perubahan, pengujian ulang pada branch yang akan dirilis, pemeriksaan migrasi dan kontrak backend, serta keputusan deployment.

Dokumen ini mengungkapkan penggunaan AI dan batas bukti yang tersedia. Dokumen ini tidak menyatakan bahwa semua kode ditulis oleh AI, semua perubahan diverifikasi secara independen, seluruh fitur produk selesai, atau aplikasi sudah siap produksi.
