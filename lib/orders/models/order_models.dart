/// Model keranjang dan pesanan, mengikuti API `/api/v1/cart/` dan
/// `/api/v1/orders/` (docs/feat/listings/mobile-extras-api.md di repo web).
library;

int _toInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

String _toText(Object? value) => value?.toString() ?? '';

DateTime? _toDate(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

Map _map(Object? value) => value is Map ? value : const {};

List _list(Object? value) => value is List ? value : const [];

/// Listing ringkas di dalam keranjang.
class CartListing {
  const CartListing({
    required this.id,
    required this.title,
    required this.price,
    required this.imageUrl,
    required this.details,
    required this.status,
    required this.sellerName,
  });

  factory CartListing.fromJson(Object? raw) {
    final json = _map(raw);
    final details = [
      _toText(json['size']),
      _toText(json['condition']),
      _toText(json['city']),
    ].where((part) => part.isNotEmpty).join(' · ');
    return CartListing(
      id: _toInt(json['id']),
      title: _toText(json['title']),
      price: _toInt(json['price']),
      imageUrl: _toText(json['image_url']),
      details: details,
      status: _toText(json['status']),
      sellerName: _toText(_map(json['seller'])['display_name']),
    );
  }

  final int id;
  final String title;
  final int price;
  final String imageUrl;
  final String details;
  final String status;
  final String sellerName;
}

class CartItem {
  const CartItem({
    required this.id,
    required this.available,
    required this.unavailableReason,
    required this.listing,
  });

  factory CartItem.fromJson(Object? raw) {
    final json = _map(raw);
    return CartItem(
      id: _toInt(json['id']),
      available: json['available'] == true,
      unavailableReason: json['unavailable_reason']?.toString(),
      listing: CartListing.fromJson(json['listing']),
    );
  }

  final int id;
  final bool available;

  /// `sold`, `hidden`, atau `own` bila item tidak bisa dibeli.
  final String? unavailableReason;
  final CartListing listing;

  String get unavailableLabel => switch (unavailableReason) {
    'sold' => 'Sudah terjual',
    'hidden' => 'Disembunyikan moderator',
    'own' => 'Listing milikmu',
    _ => 'Tidak tersedia',
  };
}

class Cart {
  const Cart({required this.items, required this.totalAvailable});

  factory Cart.fromJson(Object? raw) {
    final json = _map(raw);
    return Cart(
      items: [for (final item in _list(json['items'])) CartItem.fromJson(item)],
      totalAvailable: _toInt(json['total_available']),
    );
  }

  final List<CartItem> items;
  final int totalAvailable;

  int get availableCount => items.where((item) => item.available).length;
}

/// Status pesanan dari backend.
class OrderStatus {
  const OrderStatus._();

  static const pendingPayment = 'pending_payment';
  static const paid = 'paid';
  static const cancelled = 'cancelled';
  static const completed = 'completed';

  static String label(String status) => switch (status) {
    pendingPayment => 'Menunggu pembayaran',
    paid => 'Dibayar',
    cancelled => 'Dibatalkan',
    completed => 'Selesai',
    _ => status,
  };
}

/// Metode pembayaran simulasi.
const paymentMethods = {
  'bank_transfer': 'Transfer bank (simulasi)',
  'e_wallet': 'Dompet digital (simulasi)',
};

class OrderItem {
  const OrderItem({
    required this.listingId,
    required this.title,
    required this.price,
    required this.imageUrl,
    required this.sellerName,
  });

  factory OrderItem.fromJson(Object? raw) {
    final json = _map(raw);
    return OrderItem(
      listingId: json['listing_id'] is num
          ? (json['listing_id'] as num).toInt()
          : null,
      title: _toText(json['title']),
      price: _toInt(json['price']),
      imageUrl: _toText(json['image_url']),
      sellerName: _toText(_map(json['seller'])['display_name']),
    );
  }

  /// `null` bila listing sudah dihapus penjual (judul & harga tetap tersimpan).
  final int? listingId;
  final String title;
  final int price;
  final String imageUrl;
  final String sellerName;
}

class Order {
  const Order({
    required this.id,
    required this.status,
    required this.total,
    required this.items,
    this.paymentMethod,
    this.paymentResult,
    this.paymentReference,
    this.createdAt,
    this.paidAt,
  });

  factory Order.fromJson(Object? raw) {
    final json = _map(raw);
    return Order(
      id: _toInt(json['id']),
      status: _toText(json['status']),
      total: _toInt(json['total']),
      items: [
        for (final item in _list(json['items'])) OrderItem.fromJson(item),
      ],
      paymentMethod: json['payment_method']?.toString(),
      paymentResult: json['payment_result']?.toString(),
      paymentReference: json['payment_reference']?.toString(),
      createdAt: _toDate(json['created_at']),
      paidAt: _toDate(json['paid_at']),
    );
  }

  final int id;
  final String status;
  final int total;
  final List<OrderItem> items;
  final String? paymentMethod;

  /// `success`, `failed`, atau `null` bila belum pernah dibayar.
  final String? paymentResult;
  final String? paymentReference;
  final DateTime? createdAt;
  final DateTime? paidAt;

  bool get isPending => status == OrderStatus.pendingPayment;
  bool get isPaid => status == OrderStatus.paid;
}

/// Barang milikku yang terjual lewat aplikasi (`GET orders/sales/`).
class Sale {
  const Sale({
    required this.orderId,
    required this.orderStatus,
    required this.buyerName,
    required this.title,
    required this.price,
    required this.imageUrl,
    this.paidAt,
  });

  factory Sale.fromJson(Object? raw) {
    final json = _map(raw);
    return Sale(
      orderId: _toInt(json['order_id']),
      orderStatus: _toText(json['order_status']),
      buyerName: _toText(_map(json['buyer'])['display_name']),
      title: _toText(json['title']),
      price: _toInt(json['price']),
      imageUrl: _toText(json['image_url']),
      paidAt: _toDate(json['paid_at']),
    );
  }

  final int orderId;
  final String orderStatus;
  final String buyerName;
  final String title;
  final int price;
  final String imageUrl;
  final DateTime? paidAt;
}

/// Satu halaman hasil paginasi.
class Paged<T> {
  const Paged({required this.results, required this.hasNext});

  final List<T> results;
  final bool hasNext;
}
