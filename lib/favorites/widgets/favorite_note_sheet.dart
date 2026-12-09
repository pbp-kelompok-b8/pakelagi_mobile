import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../screens/member_gate.dart';
import '../../listings/utils/format.dart';
import '../../listings/widgets/listing_image.dart';
import '../../listings/widgets/listing_style.dart';
import '../favorites_store.dart';
import '../models/favorite.dart';

/// Hasil sheet catatan, supaya halaman pemanggil bisa memberi umpan balik.
enum FavoriteNoteResult { saved, removed }

/// Batas panjang catatan, sama dengan validasi backend.
const favoriteNoteMaxLength = 1000;

/// Bottom sheet "Catatan pribadi" (Figma 09): ubah catatan (`PATCH`) atau
/// hapus listing dari favorit (`DELETE`).
Future<FavoriteNoteResult?> showFavoriteNoteSheet(
  BuildContext context, {
  required FavoritesStore store,
  required Favorite favorite,
}) => showModalBottomSheet<FavoriteNoteResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: const Color(0xFFFBF8F3),
  builder: (_) => ScaffoldMessenger(
    child: Scaffold(
      backgroundColor: const Color(0xFFFBF8F3),
      body: _NoteSheet(store: store, favorite: favorite),
    ),
  ),
);

/// Dialog konfirmasi hapus favorit. Dipakai sheet catatan dan menu kartu.
Future<bool> confirmRemoveFavorite(BuildContext context, Favorite favorite) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus dari favorit?'),
        content: Text(
          favorite.listing.isAvailable
              ? '"${favorite.listing.title}" dan catatannya akan dihapus dari '
                    'daftar favoritmu.'
              : '"${favorite.listing.title}" sudah tidak dijual, jadi tidak '
                    'bisa disimpan lagi setelah dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF9A2E22),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    ).then((value) => value ?? false);

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.store, required this.favorite});

  final FavoritesStore store;
  final Favorite favorite;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _note = TextEditingController(text: widget.favorite.note);
  bool _busy = false;
  String? _error;
  late final int _authenticationRevision;
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    _authenticationRevision = widget.store.session.authenticationRevision;
    widget.store.session.addListener(_onSessionChanged);
  }

  void _onSessionChanged() {
    if (_authenticationRevision ==
        widget.store.session.authenticationRevision) {
      return;
    }
    _note.clear();
    setState(() => _invalid = true);
  }

  @override
  void dispose() {
    widget.store.session.removeListener(_onSessionChanged);
    _note.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action,
    FavoriteNoteResult result,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.fieldError('note') ?? e.message;
      });
      showMemberAccessRecovery(
        context,
        widget.store.session,
        e,
        onReady: () async {
          if (mounted) Navigator.of(context).pop();
        },
      );
    }
  }

  void _save() {
    if (_busy || _invalid) return;
    _run(
      () => widget.store.updateNote(widget.favorite, _note.text.trim()),
      FavoriteNoteResult.saved,
    );
  }

  Future<void> _remove() async {
    if (_busy ||
        _invalid ||
        !await confirmRemoveFavorite(context, widget.favorite)) {
      return;
    }
    if (!mounted || _invalid) return;
    _run(
      () => widget.store.remove(widget.favorite),
      FavoriteNoteResult.removed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.favorite.listing;
    final summary = [
      formatRupiah(listing.price),
      listing.size,
      listing.shortCity,
    ].where((part) => part.isNotEmpty).join(' · ');

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Catatan pribadi',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Tutup',
                  style: IconButton.styleFrom(
                    backgroundColor: ListingColors.surface,
                    foregroundColor: ListingColors.ink,
                  ),
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ListingColors.border),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 56,
                    child: ListingImage(url: listing.imageUrl, radius: 10),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          summary,
                          style: const TextStyle(
                            fontSize: 13,
                            color: ListingColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Catatan',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                ListenableBuilder(
                  listenable: _note,
                  builder: (context, _) => Text(
                    '${_note.text.characters.length} / $favoriteNoteMaxLength',
                    style: const TextStyle(
                      fontSize: 12,
                      color: ListingColors.subtle,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              enabled: !_busy && !_invalid,
              minLines: 4,
              maxLines: 6,
              maxLength: favoriteNoteMaxLength,
              textCapitalization: TextCapitalization.sentences,
              buildCounter: (
                _, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null,
              decoration: InputDecoration(
                hintText: 'Misalnya: tanya dulu apakah bisa COD.',
                filled: true,
                fillColor: Colors.white,
                errorText: _error,
                errorMaxLines: 3,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: ListingColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: ListingColors.border),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Hanya kamu yang bisa membaca catatan ini. Catatan tetap '
              'tersimpan walau listing sudah terjual.',
              style: TextStyle(
                fontSize: 12,
                color: ListingColors.muted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF9A2E22),
                  padding: EdgeInsets.zero,
                ),
                onPressed: _busy || _invalid ? null : _remove,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                label: const Text('Hapus dari favorit'),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ListingColors.ink,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const StadiumBorder(),
              ),
              onPressed: _busy || _invalid ? null : _save,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Simpan catatan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
