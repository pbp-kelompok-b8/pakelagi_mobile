import 'listing.dart';

/// Pengurutan katalog, sama dengan `SORT_ORDER` di `listings/filters.py`.
enum ListingSort {
  terbaru('terbaru', 'Terbaru'),
  hargaTerendah('harga_terendah', 'Harga terendah'),
  hargaTertinggi('harga_tertinggi', 'Harga tertinggi');

  const ListingSort(this.value, this.label);

  final String value;
  final String label;
}

/// Tag keberlanjutan untuk filter (`TAG_FIELDS` di backend).
class ListingTag {
  const ListingTag._();

  static const labels = {
    'repairable': 'Bisa diperbaiki',
    'upcycled': 'Upcycled',
    'local': 'Tersedia lokal',
    'extends': 'Memperpanjang usia pakaian',
  };
}

/// Pencarian dan filter katalog. Semua field opsional, persis seperti
/// parameter `GET /api/v1/listings/`.
class ListingFilter {
  const ListingFilter({
    this.query = '',
    this.category = '',
    this.sizes = const {},
    this.conditions = const {},
    this.priceMin,
    this.priceMax,
    this.city = '',
    this.tags = const {},
    this.sort = ListingSort.terbaru,
  });

  final String query;
  final String category;
  final Set<String> sizes;
  final Set<String> conditions;
  final int? priceMin;
  final int? priceMax;
  final String city;
  final Set<String> tags;
  final ListingSort sort;

  /// Jumlah filter di bottom sheet yang aktif (pencarian, kategori, dan
  /// urutan tidak dihitung karena tampil langsung di halaman).
  int get sheetFilterCount =>
      sizes.length +
      conditions.length +
      tags.length +
      (priceMin != null ? 1 : 0) +
      (priceMax != null ? 1 : 0) +
      (city.trim().isNotEmpty ? 1 : 0);

  bool get isFiltered =>
      query.trim().isNotEmpty || category.isNotEmpty || sheetFilterCount > 0;

  ListingFilter copyWith({
    String? query,
    String? category,
    Set<String>? sizes,
    Set<String>? conditions,
    int? Function()? priceMin,
    int? Function()? priceMax,
    String? city,
    Set<String>? tags,
    ListingSort? sort,
  }) => ListingFilter(
    query: query ?? this.query,
    category: category ?? this.category,
    sizes: sizes ?? this.sizes,
    conditions: conditions ?? this.conditions,
    priceMin: priceMin != null ? priceMin() : this.priceMin,
    priceMax: priceMax != null ? priceMax() : this.priceMax,
    city: city ?? this.city,
    tags: tags ?? this.tags,
    sort: sort ?? this.sort,
  );

  /// Filter tanpa isi bottom sheet; pencarian, kategori, dan urutan tetap.
  ListingFilter clearSheetFilters() =>
      ListingFilter(query: query, category: category, sort: sort);

  /// Parameter query untuk `GET listings/`. Urutan nilai berulang mengikuti
  /// daftar resmi supaya URL selalu sama untuk pilihan yang sama.
  Map<String, dynamic> toQuery({int page = 1}) {
    final params = <String, dynamic>{};
    final q = query.trim();
    if (q.isNotEmpty) params['q'] = q;
    if (category.isNotEmpty) params['category'] = category;
    final sizeList = [
      for (final s in ListingChoices.sizes)
        if (sizes.contains(s)) s,
    ];
    if (sizeList.isNotEmpty) params['size'] = sizeList;
    final conditionList = [
      for (final c in ListingChoices.conditions)
        if (conditions.contains(c)) c,
    ];
    if (conditionList.isNotEmpty) params['condition'] = conditionList;
    if (priceMin != null) params['price_min'] = '$priceMin';
    if (priceMax != null) params['price_max'] = '$priceMax';
    final cityText = city.trim();
    if (cityText.isNotEmpty) params['city'] = cityText;
    final tagList = [
      for (final t in ListingTag.labels.keys)
        if (tags.contains(t)) t,
    ];
    if (tagList.isNotEmpty) params['tag'] = tagList;
    if (sort != ListingSort.terbaru) params['sort'] = sort.value;
    if (page > 1) params['page'] = '$page';
    return params;
  }
}
