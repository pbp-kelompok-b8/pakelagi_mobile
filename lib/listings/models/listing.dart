/// Model listing yang mengikuti serializer di `listings/serializers.py` backend.
library;

/// Pilihan field listing, sama dengan `TextChoices` di model Django.
class ListingChoices {
  const ListingChoices._();

  static const categories = [
    'Top',
    'Bottom',
    'Dress',
    'Outerwear',
    'Modest Wear',
  ];
  static const sizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'Free Size'];
  static const conditions = ['Like New', 'Good', 'Fair', 'Needs Repair'];

  static const statusAvailable = 'Available';
  static const statusSold = 'Sold';
  static const statusHidden = 'Hidden';

  static const statusLabels = {
    statusAvailable: 'Dijual',
    statusSold: 'Terjual',
    statusHidden: 'Disembunyikan',
  };

  static const maxPrice = 100000000;

  static String statusLabel(String status) => statusLabels[status] ?? status;
}

int _toInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

String _toText(Object? value) => value?.toString() ?? '';

DateTime? _toDate(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

double? _toDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

/// Satu kartu katalog (`ListingCardSerializer`, ditambah field `mine`).
class Listing {
  const Listing({
    required this.id,
    required this.title,
    required this.brand,
    required this.category,
    required this.size,
    required this.condition,
    required this.price,
    required this.imageUrl,
    required this.city,
    required this.status,
    this.sustainabilityTags = const [],
    this.isFavorited = false,
    this.createdAt,
    this.updatedAt,
    this.soldAt,
    this.sellerName,
  });

  factory Listing.fromJson(Map<String, dynamic> json) => Listing(
    id: _toInt(json['id']),
    title: _toText(json['title']),
    brand: _toText(json['brand']),
    category: _toText(json['category']),
    size: _toText(json['size']),
    condition: _toText(json['condition']),
    price: _toInt(json['price']),
    imageUrl: _toText(json['image_url']),
    city: _toText(json['city']),
    status: json['status'] == null
        ? ListingChoices.statusAvailable
        : _toText(json['status']),
    sustainabilityTags: json['sustainability_tags'] is List
        ? [for (final tag in json['sustainability_tags'] as List) '$tag']
        : const [],
    isFavorited: json['is_favorited'] == true,
    createdAt: _toDate(json['created_at']),
    updatedAt: _toDate(json['updated_at']),
    soldAt: _toDate(json['sold_at']),
    // Hanya ada di daftar moderasi; kartu katalog tidak membawa data penjual.
    sellerName: json['seller'] is Map
        ? _toText((json['seller'] as Map)['display_name'])
        : null,
  );

  final int id;
  final String title;
  final String brand;
  final String category;
  final String size;
  final String condition;
  final int price;
  final String imageUrl;
  final String city;
  final String status;
  final List<String> sustainabilityTags;
  final bool isFavorited;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? soldAt;
  final String? sellerName;

  bool get isAvailable => status == ListingChoices.statusAvailable;
  bool get isSold => status == ListingChoices.statusSold;
  bool get isHidden => status == ListingChoices.statusHidden;
}

/// Ringkasan penjual pada detail listing.
class ListingSeller {
  const ListingSeller({
    required this.id,
    required this.displayName,
    required this.activeListings,
  });

  factory ListingSeller.fromJson(Object? raw) {
    final json = raw is Map ? raw : const {};
    final name = _toText(json['display_name']).trim();
    return ListingSeller(
      id: _toInt(json['id']),
      displayName: name.isEmpty ? 'Penjual Pakelagi' : name,
      activeListings: _toInt(json['active_listings']),
    );
  }

  final int id;
  final String displayName;
  final int activeListings;
}

/// Data halaman detail (`ListingDetailSerializer`).
class ListingDetail extends Listing {
  const ListingDetail({
    required super.id,
    required super.title,
    required super.brand,
    required super.category,
    required super.size,
    required super.condition,
    required super.price,
    required super.imageUrl,
    required super.city,
    required super.status,
    super.sustainabilityTags,
    super.isFavorited,
    super.createdAt,
    super.updatedAt,
    super.soldAt,
    required this.description,
    required this.isRepairable,
    required this.isUpcycled,
    required this.isLocallyAvailable,
    required this.extendsClothingLife,
    required this.seller,
    required this.isOwner,
    this.latitude,
    this.longitude,
    this.cartItemId,
    this.chatId,
  });

  factory ListingDetail.fromJson(Map<String, dynamic> json) {
    final card = Listing.fromJson(json);
    return ListingDetail(
      id: card.id,
      title: card.title,
      brand: card.brand,
      category: card.category,
      size: card.size,
      condition: card.condition,
      price: card.price,
      imageUrl: card.imageUrl,
      city: card.city,
      status: card.status,
      sustainabilityTags: card.sustainabilityTags,
      isFavorited: card.isFavorited,
      createdAt: card.createdAt,
      updatedAt: card.updatedAt,
      soldAt: card.soldAt,
      description: _toText(json['description']),
      isRepairable: json['is_repairable'] == true,
      isUpcycled: json['is_upcycled'] == true,
      isLocallyAvailable: json['is_locally_available'] == true,
      extendsClothingLife: json['extends_clothing_life'] == true,
      seller: ListingSeller.fromJson(json['seller']),
      isOwner: json['is_owner'] == true,
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      cartItemId: json['cart_item_id'] is num
          ? (json['cart_item_id'] as num).toInt()
          : null,
      chatId: json['chat_id'] is num ? (json['chat_id'] as num).toInt() : null,
    );
  }

  final String description;
  final bool isRepairable;
  final bool isUpcycled;
  final bool isLocallyAvailable;
  final bool extendsClothingLife;
  final ListingSeller seller;
  final bool isOwner;

  /// Hanya diisi backend untuk pemilik listing.
  final double? latitude;
  final double? longitude;

  /// Item keranjang milik viewer untuk listing ini (`null` bila belum ada
  /// atau server versi lama).
  final int? cartItemId;

  /// Percakapan viewer sebagai pembeli untuk listing ini.
  final int? chatId;

  ListingDetail copyWith({
    int? Function()? cartItemId,
    int? Function()? chatId,
  }) => ListingDetail(
    id: id,
    title: title,
    brand: brand,
    category: category,
    size: size,
    condition: condition,
    price: price,
    imageUrl: imageUrl,
    city: city,
    status: status,
    sustainabilityTags: sustainabilityTags,
    isFavorited: isFavorited,
    createdAt: createdAt,
    updatedAt: updatedAt,
    soldAt: soldAt,
    description: description,
    isRepairable: isRepairable,
    isUpcycled: isUpcycled,
    isLocallyAvailable: isLocallyAvailable,
    extendsClothingLife: extendsClothingLife,
    seller: seller,
    isOwner: isOwner,
    latitude: latitude,
    longitude: longitude,
    cartItemId: cartItemId != null ? cartItemId() : this.cartItemId,
    chatId: chatId != null ? chatId() : this.chatId,
  );
}

/// Hasil `POST listings/photos/`.
class UploadedPhoto {
  const UploadedPhoto({required this.id, required this.url});

  factory UploadedPhoto.fromJson(Object? raw) {
    final json = raw is Map ? raw : const {};
    return UploadedPhoto(id: _toText(json['id']), url: _toText(json['url']));
  }

  final String id;
  final String url;
}

/// Satu halaman hasil paginasi DRF (`count`, `next`, `previous`, `results`).
class ListingPage {
  const ListingPage({
    required this.count,
    required this.hasNext,
    required this.results,
    this.counts = const {},
  });

  factory ListingPage.fromJson(Object? raw) {
    final json = raw is Map ? raw : const {};
    final results = json['results'];
    final counts = json['counts'];
    return ListingPage(
      count: _toInt(json['count']),
      hasNext: json['next'] != null,
      results: results is List
          ? [
              for (final item in results)
                if (item is Map)
                  Listing.fromJson(Map<String, dynamic>.from(item)),
            ]
          : const [],
      counts: counts is Map
          ? {for (final e in counts.entries) '${e.key}': _toInt(e.value)}
          : const {},
    );
  }

  final int count;
  final bool hasNext;
  final List<Listing> results;

  /// Jumlah per tab dari endpoint `mine` (`all`, `tersedia`, `terjual`,
  /// `disembunyikan`). Kosong untuk katalog.
  final Map<String, int> counts;
}

/// Jumlah listing `Available` per kategori dari `GET /api/v1/categories/`.
class CategoryCount {
  const CategoryCount({
    required this.value,
    required this.label,
    required this.count,
  });

  factory CategoryCount.fromJson(Map<String, dynamic> json) => CategoryCount(
    value: _toText(json['value']),
    label: _toText(json['label']),
    count: _toInt(json['count']),
  );

  /// Nilai untuk filter `category` (bukan `slug`).
  final String value;
  final String label;
  final int count;
}

/// Saran lokasi dari `GET listings/locations/` (Nominatim).
class LocationSuggestion {
  const LocationSuggestion({
    required this.title,
    required this.subtitle,
    required this.city,
    this.latitude,
    this.longitude,
  });

  factory LocationSuggestion.fromJson(Map<String, dynamic> json) =>
      LocationSuggestion(
        title: _toText(json['title']),
        subtitle: _toText(json['subtitle']),
        city: _toText(json['city']),
        latitude: _toDouble(json['lat']),
        longitude: _toDouble(json['lon']),
      );

  final String title;
  final String subtitle;
  final String city;
  final double? latitude;
  final double? longitude;
}

/// Hasil pencarian lokasi beserta status dari backend
/// (`ok`, `short`, `throttled`, `unavailable`).
class LocationSearchResult {
  const LocationSearchResult({
    required this.status,
    required this.results,
    required this.attribution,
  });

  factory LocationSearchResult.fromJson(Object? raw) {
    final json = raw is Map ? raw : const {};
    final results = json['results'];
    return LocationSearchResult(
      status: _toText(json['status']),
      results: results is List
          ? [
              for (final item in results)
                if (item is Map)
                  LocationSuggestion.fromJson(Map<String, dynamic>.from(item)),
            ]
          : const [],
      attribution: _toText(json['attribution']),
    );
  }

  final String status;
  final List<LocationSuggestion> results;
  final String attribution;
}

/// Etalase publik seorang penjual (`GET listings/sellers/<id>/`).
class Storefront {
  const Storefront({
    required this.sellerId,
    required this.sellerName,
    required this.sellerCity,
    this.sellerAvatarUrl = '',
    required this.availableCount,
    required this.soldCount,
    required this.page,
  });

  factory Storefront.fromJson(Object? raw) {
    final json = raw is Map ? raw : const {};
    final seller = json['seller'] is Map ? json['seller'] as Map : const {};
    final counts = json['counts'] is Map ? json['counts'] as Map : const {};
    final name = _toText(seller['display_name']).trim();
    return Storefront(
      sellerId: _toInt(seller['id']),
      sellerName: name.isEmpty ? 'Penjual Pakelagi' : name,
      sellerCity: _toText(seller['city']).trim(),
      sellerAvatarUrl: _toText(seller['avatar_url']).trim(),
      availableCount: _toInt(counts['available']),
      soldCount: _toInt(counts['sold']),
      page: ListingPage.fromJson(json),
    );
  }

  final int sellerId;
  final String sellerName;
  final String sellerCity;
  final String sellerAvatarUrl;
  final int availableCount;
  final int soldCount;

  /// Kartu untuk tab yang diminta (Dijual atau Terjual).
  final ListingPage page;
}
