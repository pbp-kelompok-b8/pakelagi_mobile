/// Model favorit yang mengikuti `FavoriteSerializer` di
/// `favorites/serializers.py` backend.
library;

int _toInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

String _toText(Object? value) => value?.toString() ?? '';

DateTime? _toDate(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

/// Ringkasan listing di dalam favorit (`FavoriteListingSerializer`).
///
/// `size`, `condition`, dan `city` baru ditambahkan di backend; PWS versi lama
/// belum mengirimnya, jadi nilainya jatuh ke string kosong.
class FavoriteListing {
  const FavoriteListing({
    required this.id,
    required this.title,
    required this.price,
    required this.category,
    required this.imageUrl,
    required this.status,
    this.size = '',
    this.condition = '',
    this.city = '',
  });

  factory FavoriteListing.fromJson(Object? raw) {
    final json = raw is Map ? raw : const {};
    return FavoriteListing(
      id: _toInt(json['id']),
      title: _toText(json['title']),
      price: _toInt(json['price']),
      category: _toText(json['category']),
      imageUrl: _toText(json['image_url']),
      status: json['status'] == null ? 'Available' : _toText(json['status']),
      size: _toText(json['size']),
      condition: _toText(json['condition']),
      city: _toText(json['city']),
    );
  }

  final int id;
  final String title;
  final int price;
  final String category;
  final String imageUrl;
  final String status;
  final String size;
  final String condition;
  final String city;

  bool get isAvailable => status == 'Available';
  bool get isSold => status == 'Sold';

  /// "Kota Bandung, Jawa Barat" -> "Bandung", supaya muat di satu baris kartu.
  String get shortCity {
    var city = this.city.split(',').first.trim();
    for (final prefix in const ['Kota ', 'Kabupaten ', 'Kab. ']) {
      if (city.startsWith(prefix)) city = city.substring(prefix.length);
    }
    return city;
  }

  /// "M · Like New · Bandung"; bagian yang kosong dilewati.
  String get details =>
      [size, condition, shortCity].where((part) => part.isNotEmpty).join(' · ');
}

/// Satu favorit milik member yang login. `id` adalah id **favorit**, bukan id
/// listing; id inilah yang dipakai untuk `PATCH`/`DELETE favorites/<id>/`.
class Favorite {
  const Favorite({
    required this.id,
    required this.listing,
    required this.note,
    this.createdAt,
    this.updatedAt,
  });

  factory Favorite.fromJson(Map<String, dynamic> json) => Favorite(
    id: _toInt(json['id']),
    listing: FavoriteListing.fromJson(json['listing']),
    note: _toText(json['note']),
    createdAt: _toDate(json['created_at']),
    updatedAt: _toDate(json['updated_at']),
  );

  final int id;
  final FavoriteListing listing;
  final String note;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasNote => note.trim().isNotEmpty;
}
