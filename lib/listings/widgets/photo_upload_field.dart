import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_session.dart';
import '../services/listing_service.dart';
import 'listing_style.dart';

/// Mengambil foto dan mengembalikan isinya (bytes), atau `null` bila batal.
/// Dibuat sebagai fungsi supaya test bisa menggantinya tanpa membuka galeri.
typedef PhotoPicker = Future<List<int>?> Function(ImageSource source);

/// Pemilih foto bawaan: `image_picker` sekaligus mengompres foto
/// (sisi terpanjang 1600 px, kualitas JPEG 80) sebelum diunggah.
Future<List<int>?> pickCompressedPhoto(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  return file?.readAsBytes();
}

/// Tombol Galeri/Kamera + progres upload. Setelah berhasil, [onUploaded]
/// menerima URL foto untuk diisi ke field `image_url`.
class PhotoUploadField extends StatefulWidget {
  const PhotoUploadField({
    super.key,
    required this.service,
    required this.onUploaded,
    this.picker = pickCompressedPhoto,
  });

  final ListingService service;
  final ValueChanged<String> onUploaded;
  final PhotoPicker picker;

  @override
  State<PhotoUploadField> createState() => _PhotoUploadFieldState();
}

class _PhotoUploadFieldState extends State<PhotoUploadField> {
  double? _progress; // null = tidak sedang mengunggah
  String? _error;

  Future<void> _pickAndUpload(ImageSource source) async {
    setState(() => _error = null);
    final List<int>? bytes;
    try {
      bytes = await widget.picker(source);
    } catch (_) {
      // Misalnya izin kamera ditolak.
      if (mounted) setState(() => _error = 'Foto tidak bisa diambil.');
      return;
    }
    if (bytes == null || !mounted) return; // pengguna membatalkan

    setState(() => _progress = 0);
    try {
      final photo = await widget.service.uploadPhoto(
        bytes,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      widget.onUploaded(photo.url);
      setState(() => _progress = null);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = e.fieldError('image') ?? e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final uploading = _progress != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () => _pickAndUpload(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galeri'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () => _pickAndUpload(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Kamera'),
              ),
            ),
          ],
        ),
        if (uploading) ...[
          const SizedBox(height: 10),
          LinearProgressIndicator(value: _progress == 0 ? null : _progress),
          const SizedBox(height: 4),
          Text(
            'Mengunggah foto ${((_progress ?? 0) * 100).round()}%',
            style: const TextStyle(fontSize: 12, color: ListingColors.muted),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(
            _error!,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 6),
        const Text(
          'Atau tempel URL gambar di bawah.',
          style: TextStyle(fontSize: 12, color: ListingColors.muted),
        ),
      ],
    );
  }
}
