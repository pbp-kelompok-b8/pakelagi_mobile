import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/utils/format.dart';
import '../../listings/widgets/listing_image.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/order_models.dart';
import '../services/order_service.dart';
import 'checkout_page.dart';

/// Keranjang: item yang sudah Sold/Hidden tetap tampil tetapi ditandai dan
/// tidak ikut checkout.
class CartPage extends StatefulWidget {
  const CartPage({super.key, required this.service});

  final OrderService service;

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  Cart? _cart;
  ApiException? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cart = await widget.service.fetchCart();
      if (!mounted) return;
      setState(() {
        _cart = cart;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _remove(CartItem item) async {
    setState(() => _busy = true);
    try {
      await widget.service.removeFromCart(item.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkout() async {
    setState(() => _busy = true);
    try {
      final order = await widget.service.checkout();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CheckoutPage(service: widget.service, order: order),
        ),
      );
      if (mounted) await _load();
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang'),
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
      ),
      bottomNavigationBar: cart == null || cart.availableCount == 0
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total ${cart.availableCount} barang',
                            style: const TextStyle(
                              color: ListingColors.muted,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            formatRupiah(cart.totalAvailable),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ListingColors.brand,
                      ),
                      onPressed: _busy ? null : _checkout,
                      child: const Text('Checkout'),
                    ),
                  ],
                ),
              ),
            ),
      body: RefreshIndicator(onRefresh: _load, child: _body(cart)),
    );
  }

  Widget _body(Cart? cart) {
    if (_loading && cart == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (cart == null) {
      return ListView(
        children: [
          ListingMessage(
            icon: Icons.wifi_off_rounded,
            title: 'Keranjang gagal dimuat',
            message: _error?.message ?? 'Terjadi kesalahan.',
            actionLabel: 'Coba lagi',
            onAction: _load,
          ),
        ],
      );
    }
    if (cart.items.isEmpty) {
      return ListView(
        children: const [
          ListingMessage(
            icon: Icons.shopping_bag_outlined,
            title: 'Keranjang masih kosong',
            message: 'Tambahkan pakaian dari halaman detail listing.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: cart.items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) => _row(cart.items[index]),
    );
  }

  Widget _row(CartItem item) {
    final listing = item.listing;
    return Opacity(
      opacity: item.available ? 1 : 0.6,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 76,
            child: ListingImage(url: listing.imageUrl, radius: 14),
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
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  listing.details,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ListingColors.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatRupiah(listing.price),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (!item.available)
                  Text(
                    item.unavailableLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF9A2E22),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Hapus dari keranjang',
            onPressed: _busy ? null : () => _remove(item),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }
}
