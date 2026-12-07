import '../../core/api_session.dart';
import '../models/order_models.dart';

/// Gagal bayar karena barang sudah dibeli orang lain lebih dulu (409).
/// Server sudah membatalkan pesanan ini.
class PurchaseConflict implements Exception {
  const PurchaseConflict(this.message);

  final String message;
}

/// Semua request keranjang dan pesanan. Pembayaran hanya simulasi:
/// aplikasi tidak pernah mengirim atau menyimpan data kartu.
class OrderService {
  OrderService([ApiSession? session])
    : session = session ?? ApiSession.instance;

  final ApiSession session;

  Future<Cart> fetchCart() async =>
      Cart.fromJson(await session.getJson('cart/'));

  /// Mengembalikan id item keranjang (item lama bila sudah ada).
  Future<int> addToCart(int listingId) async {
    final data = await session.sendJson(
      'POST',
      'cart/',
      body: {'listing_id': listingId},
    );
    return CartItem.fromJson(data).id;
  }

  Future<void> removeFromCart(int cartItemId) async {
    await session.sendJson('DELETE', 'cart/$cartItemId/');
  }

  /// Buat pesanan dari keranjang. Tanpa [cartItemIds]: semua item tersedia.
  Future<Order> checkout({List<int>? cartItemIds}) async => Order.fromJson(
    await session.sendJson(
      'POST',
      'orders/checkout/',
      body: {'cart_item_ids': ?cartItemIds},
    ),
  );

  /// Bayar (simulasi). [simulateFailure] dipakai untuk mencoba alur gagal.
  Future<Order> pay(
    int orderId, {
    required String method,
    bool simulateFailure = false,
  }) async {
    try {
      return Order.fromJson(
        await session.sendJson(
          'POST',
          'orders/$orderId/pay/',
          body: {
            'method': method,
            'simulate': simulateFailure ? 'failure' : 'success',
          },
        ),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 409 && e.message.contains('dibeli orang lain')) {
        throw PurchaseConflict(e.message);
      }
      rethrow;
    }
  }

  Future<Order> cancel(int orderId) async =>
      Order.fromJson(await session.sendJson('POST', 'orders/$orderId/cancel/'));

  Future<Order> complete(int orderId) async => Order.fromJson(
    await session.sendJson('POST', 'orders/$orderId/complete/'),
  );

  Future<Paged<Order>> fetchOrders({int page = 1}) async {
    final data = await session.getJson(
      'orders/',
      query: {if (page > 1) 'page': '$page'},
    );
    final json = data is Map ? data : const {};
    final results = json['results'] is List
        ? json['results'] as List
        : const [];
    return Paged(
      results: [for (final row in results) Order.fromJson(row)],
      hasNext: json['next'] != null,
    );
  }

  Future<Paged<Sale>> fetchSales({int page = 1}) async {
    final data = await session.getJson(
      'orders/sales/',
      query: {if (page > 1) 'page': '$page'},
    );
    final json = data is Map ? data : const {};
    final results = json['results'] is List
        ? json['results'] as List
        : const [];
    return Paged(
      results: [for (final row in results) Sale.fromJson(row)],
      hasNext: json['next'] != null,
    );
  }
}
