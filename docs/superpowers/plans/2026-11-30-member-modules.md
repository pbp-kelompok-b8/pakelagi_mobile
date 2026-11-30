# Member Modules + Moderation API Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Selesaikan modul Profil, Favorit, Jurnal, Laporan & Moderasi di Flutter, tambahkan endpoint DRF yang belum ada, dan samakan seluruh layar Figma 01–28 dengan aplikasi.

**Architecture:** Backend Django mendapat app API moderasi baru (`/api/v1/moderation/`) dan tambahan aditif di accounts/profiles/favorites. Mobile menambah folder modul (`lib/profiles`, `lib/favorites`, `lib/reports`, `lib/sustainable_guides`, `lib/moderation`) yang masing-masing punya `models/`, `services/`, `screens/`, `widgets/` di atas `ApiSession.instance` yang sudah ada; state favorit lintas layar lewat satu `FavoritesStore` (ChangeNotifier).

**Tech Stack:** Django 5 + DRF (session auth + CSRF), Flutter 3.50 / Dart ^3.13, `http`, `flutter_widget_from_html_core` (render `content_html`).

**Spec:** `docs/superpowers/specs/2026-11-30-member-modules-design.md`

## Global Constraints

- Mobile memakai API PWS secara default (`ApiConfig.baseUrl` = `https://david-liman-pakelagi.pws.cs.ui.ac.id`); lokal lewat `--dart-define=PAKELAGI_API_URL=...`.
- Semua perubahan backend aditif; halaman web, URL web, dan test lama tidak boleh berubah perilakunya.
- Admin moderasi = `user.is_superuser` (sama dengan `moderations.views.is_admin`); `is_staff` saja ditolak `403`.
- Field baru dari server dibaca opsional di mobile (`is_moderator` default `false`, `size`/`condition`/`city` default `''`); endpoint baru yang `404`/`405` di PWS lama ditampilkan sebagai pesan error, bukan crash.
- Teks UI Bahasa Indonesia, mengikuti copy Figma. Font Plus Jakarta Sans / Fraunces, warna `ListingColors`.
- Git: backend branch `feat/moderation-rest` dari `origin/dev` di `C:\Users\nugra\KULIAH\term3\PBP\pakelagi`; mobile branch `feat/member-modules` dari `feat/listings`. Commit `feat(scope): ...` / `test(scope)` / `docs(scope)`, **tanpa trailer Co-Authored-By**. Tidak pernah push/PR ke `main`. Jangan stage file `linux/`, `macos/`, `windows/` yang sudah termodifikasi sebelumnya.
- Sebelum tiap commit: backend `python manage.py test <app>` lulus; mobile `flutter analyze` tanpa issue dan `flutter test` lulus.
- Batas input mengikuti server: deskripsi laporan 10–1.000 karakter (setelah trim), catatan favorit ≤ 1.000, ringkasan jurnal ≤ 300, bio ≤ 500, display name ≤ 150, catatan moderator laporan ≥ 10 bila diisi.

## Review Focus

1. **PWS belum diperbarui** (respons tanpa `is_moderator`, favorit tanpa `size`, `moderation/` → 404): aplikasi tetap jalan, menu Moderasi tidak muncul, layar terkait menampilkan pesan + tombol coba lagi. Test di Task 7 (`login tanpa is_moderator → false`), Task 10 (`favorit tanpa size`), Task 14 (`moderasi 404 → pesan`).
2. **Sesi kedaluwarsa di tengah jalan** (server restart → `403`): layar member menampilkan ajakan masuk lagi, bukan error mentah, dan `ApiSession` dibersihkan. Test di Task 7 (`markSessionExpired`) dan Task 10 (`Favorit 403 → ajakan masuk`).
3. **Tap ganda** pada tombol hati / Kirim laporan / Simpan keputusan: hanya satu request terkirim. Test di Task 10 (`toggle dua kali cepat → satu POST`) dan Task 11 (`kirim laporan dua kali → satu POST`).
4. **Batas teks**: deskripsi laporan 9 karakter + spasi ditolak di klien dengan pesan "Minimal 10 karakter"; catatan 1.001 karakter dibatasi `maxLength`. Test di Task 11.
5. **HTML panduan tak terduga** (`<img>` URL mati, tabel, link): halaman detail tetap tampil tanpa exception. Test di Task 12.

---

## Bagian A — Backend (`C:\Users\nugra\KULIAH\term3\PBP\pakelagi`)

### Task 1: Siapkan branch, venv, dan baseline test

**Files:** tidak ada file kode.

- [ ] **Step 1:** `git fetch origin && git switch -c feat/moderation-rest origin/dev` (working tree harus bersih; bila tidak, berhenti dan laporkan).
- [ ] **Step 2:** `python -m venv env && env/Scripts/python -m pip install -r requirements.txt`; buat `.env` dengan `SECRET_KEY` acak dan `DEBUG=True` (perintah di README backend §Instalasi). `.env` sudah di-gitignore.
- [ ] **Step 3:** `env/Scripts/python manage.py test` → catat jumlah test dan pastikan `OK`. Bila ada test gagal di baseline, catat namanya; test itu bukan tanggung jawab plan ini tetapi tidak boleh bertambah.

### Task 2: Izin moderator, ringkasan, dan flag `is_moderator`

**Files:**
- Create: `moderations/api.py`, `moderations/api_urls.py`, `moderations/serializers.py`, `moderations/services.py`, `moderations/test_api.py`
- Modify: `pakelagi/urls.py` (tambah `path("api/v1/moderation/", include("moderations.api_urls"))`), `accounts/api.py:25-31` (`account_session`), `profiles/api.py` (`owner_data`), `accounts/test_api.py:44` (set kunci)

**Interfaces:**
- Produces: `class IsModerator(BasePermission)`; `class ModerationAPIView(APIView)` (SessionAuthentication, JSONRenderer, `never_cache`, permission `IsModerator`); `services.summary() -> dict`; URL names `moderation_api:summary`.
- Produces JSON `GET /api/v1/moderation/summary/`:
  `{"reports": {"open": n, "reviewing": n, "resolved": n, "rejected": n}, "guides": {"pending": n, "approved": n, "published": n, "rejected": n}, "latest_reports": [<report item, maks 3, status open, terbaru dulu>]}` — `guides.approved` = `DISETUJUI` dan (`is_published=False` atau `date_published > now`).
- Produces: respons login/registrasi menambah kunci level atas `"is_moderator": bool`; `profiles/me/` menambah `account.is_moderator`.

- [ ] **Step 1: Test gagal** di `moderations/test_api.py`:
  - `test_summary_requires_superuser`: guest → 403, member lengkap → 403, `is_staff=True` non-superuser → 403, superuser → 200.
  - `test_summary_counts`: 2 laporan open, 1 reviewing, 1 resolved; guide PENDING 1, DISETUJUI belum terbit 1, terbit 1, DITOLAK 1 → angka persis; `len(latest_reports) == 2`.
  - Di `accounts/test_api.py`: ubah assert set kunci baris 44 menjadi `{"account", "profile_complete", "next", "is_moderator"}`; tambah `test_login_reports_moderator_flag` (superuser → `True`, member → `False`). Di `profiles/test_api.py`: `test_me_includes_moderator_flag`.
- [ ] **Step 2:** `env/Scripts/python manage.py test moderations accounts profiles` → FAIL (404 / KeyError).
- [ ] **Step 3:** Implementasi. Helper test pakai pola yang sudah ada di `reports/test_api.py` / `accounts/testing.py` untuk membuat user + profil lengkap. Superuser juga dibuatkan profil lengkap di test (konsisten dengan endpoint member lain).
- [ ] **Step 4:** Jalankan ulang → PASS, lalu `manage.py test` penuh → OK.
- [ ] **Step 5:** Commit `feat(moderation): add moderator permission and summary API`.

### Task 3: API moderasi laporan

**Files:** Modify `moderations/api.py`, `moderations/api_urls.py`, `moderations/serializers.py`, `moderations/services.py`, `moderations/test_api.py`.

**Interfaces:**
- Produces endpoint (semua superuser-only):
  - `GET reports/?status=open|reviewing|resolved|rejected&page=n` — status tidak valid → `open`; paginasi 20 (`count`, `next`, `previous`, `results`); urut `created_at` naik.
  - `GET reports/<uuid>/` — item + `notes`.
  - `POST reports/<uuid>/review/` body `{"status", "moderator_note"}`.
  - `POST reports/<uuid>/listing-action/` body `{"action": "hide"|"restore"}`.
- Report item JSON: `id`, `reason`, `description`, `status`, `created_at`, `updated_at`, `listing_title`, `notes_count`, `reporter` `{id, username, display_name}`, `listing` `{id, title, price, image_url, status, city, seller_name}` atau `null`. Detail menambah `notes`: `[{id, note, moderator_name, created_at}]` terbaru dulu.
- `services.review_report(report, moderator, status, note) -> Report` melempar `ModerationError(message, http_status)`; `services.apply_listing_action(report, action) -> Report`.

- [ ] **Step 1: Test gagal**:
  - `test_report_list_filters_by_status_and_orders_oldest_first`, `test_report_list_invalid_status_falls_back_to_open`, `test_report_detail_includes_notes_newest_first`, `test_report_detail_404_for_unknown_uuid`.
  - `test_review_sets_status_and_creates_note` (status `resolved`, catatan 20 karakter → 200, `ReportModeratorNote` bertambah 1, `notes_count == 1`).
  - `test_review_reject_requires_note` → 400 dengan field `moderator_note`.
  - `test_review_cannot_reopen_closed_report` (resolved → open) → 409.
  - `test_review_rejects_invalid_status` → 400; `test_review_short_note_rejected` (5 karakter) → 400.
  - `test_review_integrity_conflict_returns_409`: laporan A `rejected`, pelapor membuat laporan B `open` pada listing sama, review A → `reviewing` harus 409 (status tidak valid untuk dibuka lagi) — dan skenario langsung: dua laporan resolved lalu salah satu diubah ke `reviewing` ketika ada laporan aktif → 409.
  - `test_listing_action_hide_and_restore` (status listing `Hidden` lalu `Available`), `test_listing_action_without_listing_409`, `test_listing_action_invalid_400`.
  - Semua endpoint: member biasa → 403.
- [ ] **Step 2:** `manage.py test moderations` → FAIL.
- [ ] **Step 3:** Implementasi; aturan disalin dari `moderations/views.py::review_report_action` dan `report_listing_action` (lihat spec §5.1). Catatan dipotong 1.000 karakter sebelum validasi minimal 10.
- [ ] **Step 4:** `manage.py test moderations reports` → PASS.
- [ ] **Step 5:** Commit `feat(moderation): add report moderation API`.

### Task 4: API moderasi jurnal

**Files:** Modify `moderations/api.py`, `moderations/api_urls.py`, `moderations/services.py`, `moderations/test_api.py`.

**Interfaces:**
- Produces endpoint (superuser-only): `GET guides/?tab=pending|approved|published|rejected&page=n` (paginasi 20, default `pending`, item = `sustainableguides.serializers.GuideSerializer`), `GET guides/<id>/`, `POST guides/<id>/review/` `{"action": "approve"|"reject", "rejected_notes": str, "direct_publish": bool}`, `POST guides/<id>/publish/` `{"publish_type": "now"}` atau `{"publish_type": "schedule", "schedule_date": ISO}`, `POST guides/<id>/unpublish/`, `DELETE guides/<id>/` → 204. Semua aksi sukses mengembalikan detail terbaru (kecuali DELETE).
- `GuideSerializer` dipakai dengan context `request`; untuk moderasi `rejected_notes` tetap mengikuti aturan serializer (hanya terisi saat `DITOLAK`).

- [ ] **Step 1: Test gagal**: `test_guides_tabs` (4 tab dengan data campuran → id yang tepat per tab; `approved` termasuk yang terjadwal di masa depan), `test_approve_without_publish`, `test_approve_direct_publish_sets_date_and_approver`, `test_reject_requires_notes_400`, `test_reject_sets_notes_and_unpublishes`, `test_publish_now`, `test_publish_schedule_future_ok`, `test_publish_schedule_past_400`, `test_publish_non_approved_409`, `test_unpublish`, `test_delete_guide_204`, `test_guide_detail_any_status`, member → 403.
- [ ] **Step 2:** `manage.py test moderations` → FAIL.
- [ ] **Step 3:** Implementasi; aturan dari `review_jurnal_action`, `publish_jurnal_action`, `toggle_publish_action`, `delete_jurnal_action`. `schedule_date` diparse dengan `django.utils.dateparse.parse_datetime`; tanpa zona waktu dianggap zona waktu aktif.
- [ ] **Step 4:** `manage.py test moderations sustainableguides` → PASS.
- [ ] **Step 5:** Commit `feat(moderation): add guide moderation API`.

### Task 5: Etalase profil dan field favorit

**Files:**
- Modify: `profiles/api.py`, `profiles/api_urls.py` (`path("<int:user_id>/listings/", ...)`), `favorites/serializers.py:9-12`
- Test: `profiles/test_api.py`, `favorites/test_api.py`

**Interfaces:**
- Produces `GET /api/v1/profiles/<user_id>/listings/?tab=dijual|terjual&page=n` (publik): `{"counts": {"available": n, "sold": n}, "results": [ListingCardSerializer...], "has_more": bool}`. Memakai `listings.storefront.for_profile` dengan `StorefrontSelection` dari `profiles.storefront` (`page=n` kumulatif di web → API mengembalikan hanya item halaman ke-n, 8 per halaman). Profil tidak ada/belum lengkap → 404. `Cache-Control: private, no-store`.
- Produces favorit: `listing` menambah `size`, `condition`, `city`.
- (Perubahan dari spec: `favorite_id` di detail listing **tidak** dibuat; mobile memakai `FavoritesStore` yang memetakan listing → favorit dari `GET favorites/`, jadi field itu tidak dibutuhkan.)

- [ ] **Step 1: Test gagal**: `test_storefront_listings_tabs_and_counts` (3 Available, 2 Sold, 1 Hidden → counts 3/2, tab `terjual` berisi 2, Hidden tidak muncul), `test_storefront_listings_404_incomplete_profile`, `test_storefront_listings_paginates_8`; `test_favorite_listing_includes_size_condition_city`.
- [ ] **Step 2:** `manage.py test profiles favorites` → FAIL.
- [ ] **Step 3:** Implementasi.
- [ ] **Step 4:** `manage.py test` penuh → OK.
- [ ] **Step 5:** Commit `feat(profiles): add storefront listings API` dan `feat(favorites): include size, condition, and city in favorite listing`.

### Task 6: Dokumentasi backend

**Files:** Create `docs/feat/moderation/api.md`; Modify `README.md` (tabel §9 + baris Moderasi), `docs/feat/favorites/api.md`, `docs/feat/profile/accounts-profiles-api-specification.md` (§4.2 `is_moderator`, §4.6 etalase).

- [ ] **Step 1:** Tulis docs (tabel endpoint, body, status error) sesuai Task 2–5.
- [ ] **Step 2:** `manage.py test` penuh → OK.
- [ ] **Step 3:** Commit `docs(moderation): document moderation, storefront, and favorite API changes`.

---

## Bagian B — Mobile (`C:\Users\nugra\KULIAH\term3\PBP\pakelagi_mobile`)

Pola test: backend palsu per modul seperti `test/listings/fake_listing_api.dart` (`MockClient` + `ApiSession(baseUrl: 'https://pakelagi.test')`). Satu fake bersama `test/support/fake_backend.dart` yang bisa diberi handler per path dipakai modul baru.

### Task 7: Branch, inti sesi, UI bersama, dan gerbang member

**Files:**
- Create: `lib/core/ui/pakelagi_ui.dart`, `lib/profiles/member_gate.dart` (diisi di Task 8), `test/support/fake_backend.dart`
- Modify: `lib/core/api_session.dart`, `lib/listings/widgets/listing_style.dart`, `test/core/api_session_test.dart`

**Interfaces:**
- Produces `ApiSession`:
  - `bool get isModerator` (dari `is_moderator` login/registrasi/`profiles/me`, default `false`)
  - `String? get displayName`
  - `Future<SessionAccount> register({required String username, String email = '', required String password, required String passwordConfirmation})` → POST `accounts/register/`, set akun, `profileComplete` dari respons.
  - `void updateProfileSummary({required String displayName, bool? isModerator, bool profileComplete = true})` → set nilai + `notifyListeners()`.
  - `Future<void> deleteAccount({required String username, required String password})` → POST `accounts/delete/`; sukses → bersihkan sesi lokal seperti `logout`.
  - `void markSessionExpired()` → bersihkan cookie/akun dan `notifyListeners()`; dipanggil layar member saat menerima `403` bukan profil-belum-lengkap ketika `isLoggedIn`.
- Produces `lib/core/ui/pakelagi_ui.dart`: `class PakelagiColors` (konstanta dari `ListingColors` + `amber 0xFFFFF4D6`, `amberInk 0xFF8A5A00`, `danger 0xFF9A2E22`, `dangerSoft 0xFFF7E4E1`, `page 0xFFFBF8F3`, `card 0xFFFFFFFF`); `class PrimaryButton({label, onPressed, icon, busy})` (hitam penuh lebar, tinggi 52, radius 999); `class StatusPill({label, tone})` dengan `enum PillTone {neutral, green, amber, red, brand, dark}`; `class SegmentedTabs({labels, index, onChanged})` (kapsul abu seperti Figma); `class ModuleAppBar` (judul tengah, tombol bundar kiri/kanan); `class SheetHeader({title, onClose})`; `Future<bool> confirmDialog(context, {title, message, confirmLabel, destructive})`; `void showToast(context, message)` (snackbar hitam dengan ikon centang seperti "Catatan disimpan").
- `listing_style.dart`: `ListingColors` jadi `typedef ListingColors = PakelagiColors;` (nama lama tetap jalan).

- [ ] **Step 1:** `git switch -c feat/member-modules` (dari `feat/listings`).
- [ ] **Step 2: Test gagal** di `test/core/api_session_test.dart`: `register stores account and profile state`, `login reads is_moderator and defaults false when missing`, `deleteAccount posts credentials and clears session`, `markSessionExpired clears account and cookies`.
- [ ] **Step 3:** `flutter test test/core` → FAIL.
- [ ] **Step 4:** Implementasi (+ widget UI bersama; tanpa test sendiri — dipakai test layar berikutnya).
- [ ] **Step 5:** `flutter analyze && flutter test` → bersih/lulus.
- [ ] **Step 6:** Commit `feat(core): extend session for registration, moderator flag, and account deletion` (+ `docs` commit spec & plan bila belum).

### Task 8: Profil — service, Masuk, Daftar, Lengkapi/Edit Profil, gerbang member

**Files:**
- Create: `lib/profiles/models/profile.dart`, `lib/profiles/services/profile_service.dart`, `lib/profiles/screens/login_page.dart`, `lib/profiles/screens/register_page.dart`, `lib/profiles/screens/profile_form_page.dart`, `lib/profiles/member_gate.dart`
- Modify: `lib/listings/screens/my_listings_page.dart:110` (pakai `ensureMember`), hapus `lib/listings/widgets/listing_login_sheet.dart`
- Test: `test/profiles/profile_service_test.dart`, `test/profiles/auth_pages_test.dart`, `test/profiles/profile_form_page_test.dart`

**Interfaces:**
- Produces models: `OwnProfile` (`userId`, `displayName`, `bio`, `city`, `avatarUrl`, `coverUrl`, `phoneNumber`, `contactType`, `contactValue`, `username`, `email`, `isModerator`, `createdAt`), `PublicProfile` (`userId`, `displayName`, `bio`, `city`, `avatarUrl`, `coverUrl`, `ProfileContact? contact`), `ProfileContact` (`type`, `value`, `url`, `phoneNumber`; `String get typeLabel` → Instagram/Email/Lainnya), `ProfileInput` (semua field editable; `Map<String, Object?> toCreateJson()`, `Map<String, Object?> diff(OwnProfile original)` hanya field berubah), `StorefrontResult` (`availableCount`, `soldCount`, `List<Listing> results`, `hasMore`).
- Produces `ProfileService([ApiSession?])`: `fetchMine()`, `create(ProfileInput)`, `update(Map<String, Object?> changes)`, `fetchPublic(int userId)`, `fetchStorefront(int userId, {String tab = 'dijual', int page = 1})`. `fetchMine/create/update` memanggil `session.updateProfileSummary(...)`.
- Produces screens: `LoginPage` dan `RegisterPage` (layar penuh, `Navigator.pop(true)` saat sukses; tautan saling berganti dengan `pushReplacement`), `ProfileFormPage({OwnProfile? initial})` (null = onboarding; pop `OwnProfile`).
- Produces `Future<bool> ensureMember(BuildContext context, {ApiSession? session})`: guest → push `LoginPage`; login tapi profil belum lengkap → push `ProfileFormPage()`; true bila akhirnya member.

- [ ] **Step 1: Test gagal**:
  - service: `fetchMine parses profile and account`, `create posts full onboarding payload`, `update sends only changed fields`, `fetchPublic contact null for guest`, `fetchStorefront parses counts and cards`.
  - layar: `login shows server error text under password` (401 → "Username atau kata sandi salah."), `login success pops true`, `register shows field errors from server` (`error.fields.username`), `register success opens profile form`, `profile form requires display name`, `profile form edit sends PATCH with changed bio only`, `contact type chips switch value hint`.
- [ ] **Step 2:** `flutter test test/profiles` → FAIL.
- [ ] **Step 3:** Implementasi mengikuti Figma 17/22/23 (copy persis: "Selamat datang kembali.", "Mulai pakai lagi.", "Satu langkah lagi", dll.). Form profil: avatar inisial + "Ganti foto (URL)" membuka dialog URL; bagian "Kontak penjual" dengan chip Instagram/Email/Lainnya; telepon opsional; email akun; tombol "Simpan profil".
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(profile): add login, registration, and profile form`.

### Task 9: Akun, Etalase, dan detail listing sesuai Figma 05/06/07/12/13

**Files:**
- Create: `lib/profiles/screens/akun_page.dart`, `lib/profiles/screens/seller_storefront_page.dart`, `lib/profiles/widgets/contact_card.dart`, `lib/profiles/widgets/delete_account_sheet.dart`
- Modify: `lib/screens/main_shell.dart` (tab Akun → `AkunPage`), `lib/listings/screens/listing_detail_page.dart` (kartu kontak, kartu penjual → etalase, "Laporkan listing ini", "Lainnya dari <nama>", bar bawah hati + hubungi)
- Test: `test/profiles/akun_page_test.dart`, `test/profiles/seller_storefront_page_test.dart`, `test/listings/listing_detail_page_test.dart`

**Interfaces:**
- Consumes: `ProfileService`, `ensureMember`, `FavoritesStore` (Task 10 — di task ini tombol hati dipasang lewat parameter `Widget? favoriteButton` yang diisi Task 10), `showReportSheet` (Task 11 — tautan "Laporkan" memanggil callback `onReport` yang diisi Task 11).
- Produces `AkunPage({required ListingService listingService, required VoidCallback onOpenMyListings, required VoidCallback onOpenJournal})`; hitungan aktivitas dimuat via `Future.wait` dengan toleransi gagal per item (`—` bila gagal).
- Produces `SellerStorefrontPage({required int userId, ListingService? listings, ProfileService? profiles})`.
- Produces `ContactCard({required ProfileContact? contact, required bool isMember, VoidCallback? onLogin})`: member → kartu kontak + salin + kotak hijau keamanan; guest → kartu "Masuk untuk melihat kontak" + tombol "Masuk atau daftar".
- Bar bawah detail: hati + tombol "Hubungi via <Instagram|Email|WhatsApp/telepon>" membuka `url` kontak lewat clipboard + toast (tanpa package url_launcher; salin tautan lalu toast "Tautan kontak disalin") — guest: "Masuk untuk menghubungi" → `ensureMember`.

- [ ] **Step 1: Test gagal**: `akun guest shows Masuk and Daftar akun baru`, `akun member shows counts and hides Moderasi for non moderator`, `akun moderator shows Moderasi with pending count`, `logout returns to guest view`, `delete account sheet sends username and password and shows 429 message`, `storefront shows counts tabs and sold tab cards`, `storefront 404 shows message`, `detail guest shows Masuk untuk melihat kontak`, `detail member shows contact value with copy button`, `detail seller card opens storefront`, `detail shows Lainnya dari seller`.
- [ ] **Step 2:** `flutter test test/profiles test/listings` → FAIL.
- [ ] **Step 3:** Implementasi mengikuti Figma 05/06/07/12/13 (seksi AKTIVITAS / PROFIL / ADMIN "Hanya staf" / LAINNYA, footer "Pakelagi 1.0 · Transaksi berlangsung di luar aplikasi."). Tentang Pakelagi → dialog ringkas.
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(profile): add account page, seller storefront, and contact card`.

### Task 10: Favorit — store, halaman, catatan, tombol hati

**Files:**
- Create: `lib/favorites/models/favorite.dart`, `lib/favorites/services/favorite_service.dart`, `lib/favorites/favorites_store.dart`, `lib/favorites/screens/favorites_page.dart`, `lib/favorites/widgets/favorite_note_sheet.dart`, `lib/favorites/widgets/favorite_button.dart`
- Modify: `lib/listings/widgets/listing_card.dart` (ikon hati pojok kanan atas, badge "Baru" bila `createdAt` ≤ 7 hari, "Terjual" bila Sold), `lib/listings/screens/listing_detail_page.dart`, `lib/screens/main_shell.dart` (Beranda hati → `FavoritesPage`)
- Test: `test/favorites/favorite_service_test.dart`, `test/favorites/favorites_page_test.dart`, `test/favorites/favorite_button_test.dart`

**Interfaces:**
- Produces `Favorite` (`id`, `note`, `createdAt`, `updatedAt`, `FavoriteListing listing`), `FavoriteListing` (`id`, `title`, `price`, `category`, `imageUrl`, `status`, `size`, `condition`, `city`).
- Produces `FavoriteService([ApiSession?])`: `Future<List<Favorite>> fetchAll()` (loop `?page=` sampai `next == null`, maks 50 halaman), `add(int listingId)`, `updateNote(int id, String note)`, `remove(int id)`.
- Produces `FavoritesStore extends ChangeNotifier` (singleton `FavoritesStore.instance`, konstruktor `FavoritesStore({FavoriteService? service, ApiSession? session})`): `bool isFavorited(int listingId, {bool fallback = false})`, `bool isBusy(int listingId)`, `Future<void> ensureLoaded()`, `Future<void> refresh()`, `Future<bool> toggle(int listingId)` (abaikan bila sedang busy), `void forget()` (dipanggil saat sesi logout lewat listener `ApiSession`), `List<Favorite> get items`.
- Produces `FavoriteButton({required int listingId, required bool initial, bool large = false})` — guest → `ensureMember` lalu toggle; error → toast pesan `ApiException`.
- Produces `FavoritesPage()`, `Future<Favorite?> showFavoriteNoteSheet(context, Favorite favorite)` (pop `null` saat dihapus).

- [ ] **Step 1: Test gagal**: `fetchAll follows pages`, `favorite without size condition city parses empty strings`, `store toggle adds then removes`, `toggle twice quickly sends one POST`, `favorites page tabs count Semua Tersedia Terjual`, `favorites page 403 shows login prompt and clears session`, `note sheet saves note and shows Catatan disimpan`, `note sheet delete removes item`, `card heart reflects store state`.
- [ ] **Step 2:** `flutter test test/favorites` → FAIL.
- [ ] **Step 3:** Implementasi mengikuti Figma 08/09 (banner "Privat — hanya kamu yang melihat daftar & catatan ini.", menu ⋯ per item).
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(favorites): add favorites page, notes, and heart toggles`.

### Task 11: Laporan — sheet laporkan dan Laporan saya

**Files:**
- Create: `lib/reports/models/report.dart`, `lib/reports/services/report_service.dart`, `lib/reports/widgets/report_sheet.dart`, `lib/reports/screens/my_reports_page.dart`
- Modify: `lib/listings/screens/listing_detail_page.dart` (isi `onReport`)
- Test: `test/reports/report_service_test.dart`, `test/reports/report_sheet_test.dart`, `test/reports/my_reports_page_test.dart`

**Interfaces:**
- Produces `enum ReportReason { counterfeit('Counterfeit', 'Barang palsu atau tiruan merek'), misleading('Misleading', 'Foto, kondisi, atau harga menyesatkan'), offensive('Offensive', 'Konten kasar atau tidak pantas'), prohibited('Prohibited Item', 'Barang yang tidak boleh dijual'), other('Other', 'Alasan lain') }` dengan `value`, `hint`, `static ReportReason? fromValue(String)`.
- Produces `Report` (`id` String, `listingId` int?, `listingTitle`, `reason`, `description`, `status`, `createdAt`, `updatedAt`; `bool get isActive` = open/reviewing; `bool get isEditable` = open; `String get statusLabel` → Terbuka/Ditinjau/Selesai/Ditolak).
- Produces `ReportService([ApiSession?])`: `fetchMine()`, `create({required int listingId, required ReportReason reason, required String description})`, `update(String id, {required ReportReason reason, required String description})` (PATCH), `delete(String id)`.
- Produces `Future<Report?> showReportSheet(BuildContext context, {required ReportTarget target, Report? existing, ReportService? service})`, `ReportTarget(listingId, title, price, sellerName, imageUrl)`.
- Produces `MyReportsPage()`.

- [ ] **Step 1: Test gagal**: `create posts listing reason description`, `sheet requires reason`, `sheet rejects description shorter than 10 after trim`, `sheet counter shows n / min. 10`, `send twice quickly posts once`, `duplicate report 400 shows server message`, `my reports splits Aktif and Selesai with counts`, `edit and delete only for open`, `delete asks confirmation then removes`.
- [ ] **Step 2:** `flutter test test/reports` → FAIL.
- [ ] **Step 3:** Implementasi mengikuti Figma 10/11.
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(reports): add report sheet and my reports page`.

### Task 12: Jurnal — daftar dan detail dari API

**Files:**
- Create: `lib/sustainable_guides/models/guide.dart`, `lib/sustainable_guides/services/guide_service.dart`, `lib/sustainable_guides/screens/guide_detail_page.dart`, `lib/sustainable_guides/widgets/guide_tiles.dart`
- Modify: `lib/sustainable_guides/screens/jurnal_page.dart` (ganti data lokal ke API), `pubspec.yaml` (`flutter pub add flutter_widget_from_html_core`)
- Test: `test/sustainable_guides/guide_service_test.dart`, `test/sustainable_guides/jurnal_page_test.dart`, `test/sustainable_guides/guide_detail_page_test.dart`

**Interfaces:**
- Produces `enum GuideCategory { perawatan('PERAWATAN','Perawatan'), perbaikan('PERBAIKAN','Perbaikan'), reuse('REUSE','Reuse'), slowFashion('SLOW_FASHION','Slow Fashion'), consciousShopping('CONSCIOUS_SHOPPING','Conscious Shopping') }`.
- Produces `Guide` (`id`, `authorName`, `category`, `categoryLabel`, `title`, `ringkasan`, `konten`, `contentHtml`, `imageUrl`, `readingTime`, `status`, `isPublished`, `isScheduled`, `rejectedNotes`, `moderatorName`, `dateSubmitted`, `datePublished`; `GuideState get state` dengan `enum GuideState { pending, approved, scheduled, published, rejected }` dan label Menunggu tinjauan/Disetujui/Terjadwal/Terbit/Ditolak).
- Produces `GuideService([ApiSession?])`: `fetchPublished({GuideCategory? category})`, `fetchDetail(int id)`, `fetchMine()` → `MyGuides(count, pendingCount, List<Guide> results)`, `create(GuideInput)`, `update(int id, GuideInput)` (PATCH), `delete(int id)`. `GuideInput(title, category, ringkasan, konten, imageUrl)`.
- Produces `JurnalPage({GuideService? service})`, `GuideDetailPage({required int id, Guide? preview, GuideService? service})`, `GuideCover` (gambar dengan fallback ilustrasi hanger warna kategori).

- [ ] **Step 1: Test gagal**: `fetchPublished passes category`, `jurnal shows Pilihan editor and Terbaru from API`, `category chip refetches`, `search filters title and summary`, `empty list shows Belum ada panduan terbit`, `error shows retry`, `Tulis as guest opens login`, `detail renders content_html headings`, `detail survives broken image and table html`, `Baca juga lists other guides`.
- [ ] **Step 2:** `flutter test test/sustainable_guides` → FAIL.
- [ ] **Step 3:** Implementasi mengikuti Figma 18/19 (kartu hijau "Punya tips merawat pakaian?" + tombol "Tulis"; detail dengan kotak ringkasan merah muda).
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(guides): load journal and guide detail from API`.

### Task 13: Jurnal — draf saya dan form tulis/ubah

**Files:** Create `lib/sustainable_guides/screens/my_guides_page.dart`, `lib/sustainable_guides/screens/guide_form_page.dart`; Test `test/sustainable_guides/my_guides_page_test.dart`, `test/sustainable_guides/guide_form_page_test.dart`.

**Interfaces:**
- Consumes `GuideService`, `ensureMember`.
- Produces `MyGuidesPage()`, `GuideFormPage({Guide? initial})` (pop `Guide`).

- [ ] **Step 1: Test gagal**: `drafts show state badges and moderator note for rejected`, `edit and delete only for pending`, `form validates title summary content`, `form summary counter max 300`, `create posts and pops guide`, `edit sends PATCH`, `server field error shows under field`, `image url must start with https`.
- [ ] **Step 2:** `flutter test test/sustainable_guides` → FAIL.
- [ ] **Step 3:** Implementasi mengikuti Figma 20/21.
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(guides): add draft list and draft form`.

### Task 14: Moderasi

**Files:**
- Create: `lib/moderation/models/moderation.dart`, `lib/moderation/services/moderation_service.dart`, `lib/moderation/screens/moderation_page.dart`, `lib/moderation/screens/review_report_page.dart`, `lib/moderation/screens/review_guide_page.dart`
- Test: `test/moderation/moderation_service_test.dart`, `test/moderation/moderation_page_test.dart`, `test/moderation/review_pages_test.dart`

**Interfaces:**
- Produces `ModerationSummary` (`reportsOpen`, `reportsReviewing`, `reportsResolved`, `reportsRejected`, `guidesPending`, `guidesApproved`, `guidesPublished`, `guidesRejected`, `List<ModReport> latestReports`; `int get waiting` = `reportsOpen + guidesPending`), `ModReport` (`id`, `reason`, `description`, `status`, `createdAt`, `listingTitle`, `notesCount`, `ModPerson reporter`, `ModListing? listing`, `List<ModNote> notes`), `ModListing` (`id`, `title`, `price`, `imageUrl`, `status`, `city`, `sellerName`), `ModNote` (`id`, `note`, `moderatorName`, `createdAt`), `ModPage<T>` (`count`, `hasNext`, `results`).
- Produces `ModerationService([ApiSession?])`: `fetchSummary()`, `fetchReports({String status = 'open', int page = 1})`, `fetchReport(String id)`, `reviewReport(String id, {required String status, String note = ''})`, `listingAction(String id, String action)`, `fetchGuides({String tab = 'pending', int page = 1})`, `fetchGuide(int id)`, `reviewGuide(int id, {required bool approve, String notes = '', bool directPublish = false})`, `publishGuide(int id)`, `unpublishGuide(int id)`, `deleteGuide(int id)`.
- Produces `ModerationPage({int initialSegment = 0})`, `ReviewReportPage({required String id})` (pop `true` bila berubah), `ReviewGuidePage({required int id})`.
- Akun (Task 9) membuka `ModerationPage`; hitungan "n perlu ditinjau" dari `fetchSummary().waiting`.

- [ ] **Step 1: Test gagal**: `summary shows waiting count and grid numbers`, `Mulai dari yang terlama opens oldest open report`, `reports tab filters by status chip`, `review report requires note when Ditolak`, `review report saves status then listing action when hide toggled`, `review 409 shows message`, `guides tab lists pending`, `review guide approve with direct publish`, `review guide reject requires notes`, `approved guide shows Terbitkan sekarang`, `delete guide confirms`, `moderation 404 from old server shows message`.
- [ ] **Step 2:** `flutter test test/moderation` → FAIL.
- [ ] **Step 3:** Implementasi mengikuti Figma 24–28.
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(moderation): add moderation dashboard and review screens`.

### Task 15: Beranda dan Kategori dari API (Figma 01/02/03)

**Files:**
- Create: `lib/listings/services/category_service.dart`, `lib/listings/screens/category_page.dart`
- Modify: `lib/screens/beranda_page.dart` (data dari API), `lib/listings/screens/listing_catalog_page.dart` (terima filter awal dari Beranda/Kategori), `lib/screens/main_shell.dart`
- Test: `test/screens/beranda_page_test.dart`, `test/listings/category_page_test.dart`

**Interfaces:**
- Produces `CategoryInfo` (`value`, `label`, `count`, `imageUrl`) dan `CategoryService([ApiSession?]).fetchAll()`.
- Produces `CategoryPage({required void Function(ListingFilter) onPick})` — 5 kategori + "Semua listing" (jumlah total), chip ukuran, daftar kondisi; tiap pilihan memanggil `onPick` dengan filter terkait lalu pindah ke tab Katalog.
- Beranda: header logo + cari (buka Katalog dengan fokus cari) + hati (Favorit); hero hijau statis ("Musim hujan 2026"); chip kategori; "Baru masuk" (4 listing terbaru); "Jelajahi kategori" (dari `categories/`); "Dekat kamu · <kota profil>" (bila member punya kota, filter `city`) ; "Dari jurnal" (1 panduan terbaru, sembunyikan bila kosong); kartu "Lemarimu penuh cerita." → Jual. Setiap seksi gagal sendiri-sendiri tanpa menggagalkan halaman.

- [ ] **Step 1: Test gagal**: `beranda shows Baru masuk from API`, `beranda hides Dari jurnal when no guides`, `beranda Dekat kamu uses profile city`, `category tile opens catalog with category filter`, `condition row opens catalog with condition filter`.
- [ ] **Step 2:** `flutter test test/screens test/listings` → FAIL.
- [ ] **Step 3:** Implementasi.
- [ ] **Step 4:** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5:** Commit `feat(listings): load home and category screens from API`.

### Task 16: Audit Figma, uji langsung, README, APK

**Files:**
- Create: `test/live/live_api_test.dart` (di-skip kecuali `--dart-define=LIVE_API_URL=...`)
- Modify: `README.md`

- [ ] **Step 1:** Audit: cocokkan setiap frame Figma 01–28 dengan aplikasi (daftar periksa per layar di README tidak perlu; catat selisih di laporan akhir), perbaiki selisih fungsional.
- [ ] **Step 2:** Jalankan backend lokal (`manage.py migrate`, `seed_listings`, buat `member_demo` dan `admin_demo` berprofil lengkap lewat `manage.py shell`), lalu `flutter test test/live --dart-define=LIVE_API_URL=http://127.0.0.1:8000 --dart-define=LIVE_MEMBER=member_demo:<pw> --dart-define=LIVE_ADMIN=admin_demo:<pw>`. Alur: login member → favorit tambah/catatan/hapus → laporan buat/ubah/hapus → draf jurnal buat → login admin → ringkasan → tinjau laporan → setujui & terbitkan draf → panduan muncul di `guides/` publik → etalase penjual. Expected: semua PASS.
- [ ] **Step 3:** Uji baca ke PWS: `flutter test test/live --dart-define=LIVE_API_URL=https://david-liman-pakelagi.pws.cs.ui.ac.id` (hanya test GET publik: kategori, katalog, panduan, profil publik). Expected: PASS.
- [ ] **Step 4:** Perbarui README (status modul, navigasi, endpoint baru, cara uji langsung).
- [ ] **Step 5:** `flutter analyze && flutter test && flutter build apk --release` → sukses.
- [ ] **Step 6:** Commit `docs: document member modules and live API checks`.
