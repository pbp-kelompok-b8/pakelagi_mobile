# Perbaikan pesan dan endpoint etalase penjual

**Session ID:** ses_da54bdbc8ffeE43HqqLCCe6ggu  
**Tanggal:** 9 Desember 2026

---

## Permintaan

Mendiagnosis etalase penjual yang tetap menampilkan pesan bahwa profil belum lengkap, walaupun nama tampilan sudah tersimpan, lalu memperbaiki penyebabnya.

## Diagnosis

Tangkapan layar menunjukkan judul etalase sudah memuat nama penjual, tetapi konten etalase tidak ditemukan. Pemeriksaan kode menemukan bahwa aplikasi meminta `GET /api/v1/listings/sellers/<user_id>/`, sementara backend pada workspace terkait belum mendaftarkan endpoint tersebut. UI mobile sebelumnya mengartikan setiap respons `404` sebagai profil penjual belum lengkap, sehingga pesan yang terlihat menyesatkan. Nama tampilan bukan masalahnya.

## Perubahan

### Backend `pakelagi`
- Menambahkan `ListingStorefrontAPI` dan route `GET /api/v1/listings/sellers/<seller_id>/`.
- Endpoint publik mengambil barang melalui logika storefront yang sudah ada, mendukung tab Dijual/Terjual, pengurutan, paginasi kumulatif, hitungan, dan favorit sesuai viewer.
- Listing Hidden tidak ditampilkan atau dihitung. Profil yang tidak ada atau nama tampilannya kosong menghasilkan `404`; profil lengkap tanpa listing menghasilkan respons sukses dengan hasil kosong.
- Menambahkan tes kontrak untuk storefront publik, tab, listing Hidden, profil tidak lengkap, dan etalase kosong.
- Memperbarui dokumentasi API listing serta rujukan spesifikasi profil.

Berkas yang diubah:
- `listings/api.py`
- `listings/api_urls.py`
- `listings/test_api.py`
- `docs/feat/listings/api.md`
- `docs/feat/profile/accounts-profiles-api-specification.md`

### Mobile `pakelagi_mobile`
- Mengganti pesan 404 menjadi **“Penjual tidak ditemukan atau etalase tidak tersedia.”**, tanpa mengasumsikan penyebabnya adalah profil belum lengkap.
- Menambahkan tes widget untuk memastikan pesan tersebut.
- Memperbarui spesifikasi mobile untuk merujuk endpoint backend yang kini disepakati.

Berkas yang diubah:
- `lib/listings/screens/storefront_page.dart`
- `test/listings/storefront_page_test.dart`
- `docs/feat/profile/Spesification-mobile/profil/account-profile-mobile-specification.md`

## Validasi

- `python manage.py test listings.test_api` — **41 tes lulus**.
- `flutter test test/listings/storefront_page_test.dart` — **2 tes lulus**.
- `flutter analyze test/listings/storefront_page_test.dart lib/listings/screens/storefront_page.dart` — **tanpa issue**.

Tes backend dijalankan dengan `SECRET_KEY` sementara khusus lingkungan lokal. Tidak ada kredensial produksi yang digunakan atau dicatat.

## Batas dan status

Perubahan dibuat di workspace lokal backend dan mobile; **belum di-commit, di-push, atau di-deploy**. Agar etalase di aplikasi pengguna pulih, endpoint backend harus dirilis. Pesan 404 yang diperbaiki memerlukan versi aplikasi mobile yang memuat perubahan ini. Pengujian langsung terhadap server produksi belum dilakukan.

File generated Flutter desktop yang tampak berubah di working tree tidak termasuk dalam perubahan yang didokumentasikan di atas dan tidak dimasukkan ke commit.
