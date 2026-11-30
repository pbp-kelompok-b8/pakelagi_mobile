import 'listing.dart';

/// Isi form pasang/ubah listing, dikirim ke `POST` atau `PATCH listings/`.
/// Validasi akhir tetap di `ListingForm` backend; ini hanya cek awal.
class ListingInput {
  const ListingInput({
    required this.title,
    required this.description,
    required this.category,
    required this.size,
    required this.condition,
    required this.price,
    required this.imageUrl,
    required this.city,
    this.brand = '',
    this.latitude,
    this.longitude,
    this.isRepairable = false,
    this.isUpcycled = false,
    this.isLocallyAvailable = true,
    this.extendsClothingLife = true,
  });

  factory ListingInput.fromDetail(ListingDetail detail) => ListingInput(
    title: detail.title,
    description: detail.description,
    category: detail.category,
    size: detail.size,
    condition: detail.condition,
    price: detail.price,
    imageUrl: detail.imageUrl,
    city: detail.city,
    brand: detail.brand,
    latitude: detail.latitude,
    longitude: detail.longitude,
    isRepairable: detail.isRepairable,
    isUpcycled: detail.isUpcycled,
    isLocallyAvailable: detail.isLocallyAvailable,
    extendsClothingLife: detail.extendsClothingLife,
  );

  final String title;
  final String description;
  final String category;
  final String size;
  final String condition;
  final int price;
  final String imageUrl;
  final String city;
  final String brand;
  final double? latitude;
  final double? longitude;
  final bool isRepairable;
  final bool isUpcycled;
  final bool isLocallyAvailable;
  final bool extendsClothingLife;

  /// Koordinat dikirim sebagai teks karena backend menyimpannya sebagai
  /// DecimalField 6 angka di belakang koma. Kosong berarti tanpa koordinat.
  Map<String, dynamic> toJson() => {
    'title': title.trim(),
    'description': description.trim(),
    'category': category,
    'size': size,
    'condition': condition,
    'price': price,
    'image_url': imageUrl.trim(),
    'city': city.trim(),
    'brand': brand.trim(),
    'latitude': latitude?.toStringAsFixed(6) ?? '',
    'longitude': longitude?.toStringAsFixed(6) ?? '',
    'is_repairable': isRepairable,
    'is_upcycled': isUpcycled,
    'is_locally_available': isLocallyAvailable,
    'extends_clothing_life': extendsClothingLife,
  };
}
