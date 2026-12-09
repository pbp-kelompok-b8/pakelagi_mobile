import 'package:flutter/foundation.dart';

import '../core/api_session.dart';
import 'models/favorite.dart';
import 'services/favorite_service.dart';

/// State favorit bersama untuk semua layar (Beranda, Katalog, Detail, halaman
/// Favorit). Satu store per [ApiSession], jadi test yang memakai sesi palsu
/// otomatis mendapat store sendiri.
///
/// Sebelum daftar favorit dimuat, status hati sebuah listing memakai
/// `is_favorited` dari API listing (parameter `fallback`). Setelah dimuat,
/// store menjadi sumber kebenaran.
class FavoritesStore extends ChangeNotifier {
  FavoritesStore({FavoriteService? service})
    : service = service ?? FavoriteService() {
    _authenticationRevision = session.authenticationRevision;
    session.addListener(_onSessionChanged);
  }

  static final Expando<FavoritesStore> _bySession = Expando('FavoritesStore');

  /// Store milik [session]; dibuat sekali lalu dipakai ulang.
  static FavoritesStore of(ApiSession session) =>
      _bySession[session] ??= FavoritesStore(service: FavoriteService(session));

  /// Store untuk sesi aplikasi (`ApiSession.instance`).
  static FavoritesStore get instance => of(ApiSession.instance);

  final FavoriteService service;
  ApiSession get session => service.session;

  List<Favorite> _items = const [];

  /// Listing yang dihapus dari favorit sebelum daftar lengkap pernah dimuat,
  /// supaya `fallback` lama dari API listing tidak menampilkan hati penuh lagi.
  final Set<int> _removedBeforeLoad = {};
  final Set<int> _busy = {};
  bool _loaded = false;
  Future<ApiException?>? _loading;
  ApiException? _error;
  late int _authenticationRevision;

  /// Naik setiap kali akun berganti; respons lama dari akun sebelumnya dibuang.
  int _generation = 0;

  /// Urutan dari server: favorit terbaru lebih dulu.
  List<Favorite> get items => List.unmodifiable(_items);
  bool get loaded => _loaded;
  bool get isLoading => _loading != null;
  ApiException? get error => _error;

  Favorite? favoriteFor(int listingId) {
    for (final favorite in _items) {
      if (favorite.listing.id == listingId) return favorite;
    }
    return null;
  }

  bool isFavorited(int listingId, {bool fallback = false}) {
    if (favoriteFor(listingId) != null) return true;
    if (_loaded || _removedBeforeLoad.contains(listingId)) return false;
    return fallback;
  }

  bool isBusy(int listingId) => _busy.contains(listingId);

  /// Muat daftar kalau belum pernah dimuat.
  Future<void> ensureLoaded() => _loaded ? Future.value() : refresh();

  /// Muat ulang semua favorit. Tidak melempar error; lihat [error].
  /// Pemanggilan bersamaan berbagi satu request.
  Future<void> refresh() async {
    await _refreshResult();
  }

  Future<ApiException?> _refreshResult() =>
      _loading ??= _fetch().whenComplete(() {
        _loading = null;
        notifyListeners();
      });

  Future<ApiException?> _fetch() async {
    final generation = _generation;
    _error = null;
    notifyListeners();
    try {
      final items = await service.fetchAll();
      if (generation != _generation) return null;
      _items = items;
      _removedBeforeLoad.clear();
      _loaded = true;
    } on ApiException catch (e) {
      if (generation == _generation) {
        _error = e;
        _handleForbidden(e);
      }
      // Keep the originating operation's error without restoring private state.
      return e;
    }
    return null;
  }

  /// Simpan atau hapus favorit untuk [listingId]; mengembalikan status baru.
  /// Ketukan kedua saat request masih berjalan diabaikan.
  Future<bool> toggle(int listingId, {bool fallback = false}) async {
    if (_busy.contains(listingId)) {
      return isFavorited(listingId, fallback: fallback);
    }
    final generation = _generation;
    _busy.add(listingId);
    notifyListeners();
    try {
      if (!isFavorited(listingId, fallback: fallback)) {
        final favorite = await service.add(listingId);
        if (generation == _generation) _upsert(favorite);
        return true;
      }
      var favorite = favoriteFor(listingId);
      if (favorite == null) {
        // Status "tersimpan" baru diketahui dari API listing; id favoritnya
        // perlu diambil dulu sebelum bisa dihapus.
        final refreshError = await _refreshResult();
        if (refreshError != null) throw refreshError;
        if (generation != _generation) {
          throw const ApiException(
            'Sesi berubah. Silakan buka kembali favorit.',
            code: 'stale_session',
          );
        }
        final error = _error;
        if (error != null) throw error;
        favorite = favoriteFor(listingId);
      }
      if (favorite != null) await _delete(favorite.id);
      if (generation == _generation) _forgetListing(listingId);
      return false;
    } on ApiException catch (e) {
      _handleForbidden(e);
      rethrow;
    } finally {
      _busy.remove(listingId);
      notifyListeners();
    }
  }

  Future<Favorite> updateNote(Favorite favorite, String note) async {
    final generation = _generation;
    try {
      final updated = await service.updateNote(favorite.id, note);
      if (generation != _generation) return updated;
      _upsert(updated);
      notifyListeners();
      return updated;
    } on ApiException catch (e) {
      _handleForbidden(e);
      rethrow;
    }
  }

  Future<void> remove(Favorite favorite) async {
    try {
      await _delete(favorite.id);
      _forgetListing(favorite.listing.id);
      notifyListeners();
    } on ApiException catch (e) {
      _handleForbidden(e);
      rethrow;
    }
  }

  /// Kosongkan state, misalnya saat logout atau ganti akun.
  void forget() {
    _generation++;
    _items = const [];
    _removedBeforeLoad.clear();
    _busy.clear();
    _loaded = false;
    _error = null;
    notifyListeners();
  }

  /// 404 saat DELETE berarti favorit sudah tidak ada; anggap berhasil.
  Future<void> _delete(int favoriteId) async {
    try {
      await service.remove(favoriteId);
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
  }

  void _upsert(Favorite favorite) {
    final index = _items.indexWhere((f) => f.id == favorite.id);
    if (index < 0) {
      _items = [favorite, ..._items];
    } else {
      _items = [..._items];
      _items[index] = favorite;
    }
    _removedBeforeLoad.remove(favorite.listing.id);
  }

  void _forgetListing(int listingId) {
    _items = [
      for (final f in _items)
        if (f.listing.id != listingId) f,
    ];
    _removedBeforeLoad.add(listingId);
  }

  /// Profil belum lengkap tetap login; penolakan izin lain bukan sesi habis.
  /// ApiSession menangani 401 dan kode sesi tidak valid.
  void _handleForbidden(ApiException error) {
    if (error.statusCode != 403) return;
    if (error.isProfileIncomplete) {
      session.setProfileComplete(false);
    }
  }

  void _onSessionChanged() {
    final revision = session.authenticationRevision;
    if (revision == _authenticationRevision) return;
    _authenticationRevision = revision;
    forget();
  }
}
