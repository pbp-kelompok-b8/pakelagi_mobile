import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/utils/format.dart';
import '../../listings/widgets/listing_image.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/order_models.dart';
import '../services/order_service.dart';

/// Checkout satu pesanan `pending_payment`: pilih metode lalu bayar.
/// Pembayaran hanya **simulasi**; halaman berubah menjadi status pembayaran
/// (berhasil, gagal, atau barang sudah dibeli orang lain).
class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key, required this.service, required this.order});

  final OrderService service;
  final Order order;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

enum _Outcome { none, success, failed, conflict, cancelled }

class _CheckoutPageState extends State<CheckoutPage> {
  late Order _order = widget.order;
  String _method = paymentMethods.keys.first;
  _Outcome _outcome = _Outcome.none;
  String? _message;
  bool _busy = false;

  Future<void> _pay({bool simulateFailure = false}) async {
    setState(() => _busy = true);
    try {
      final order = await widget.service.pay(
        _order.id,
        method: _method,
        simulateFailure: simulateFailure,
      );
      if (!mounted) return;
      setState(() {
        _order = order;
        _outcome = order.isPaid ? _Outcome.success : _Outcome.failed;
        _message = null;
      });
    } on PurchaseConflict catch (e) {
      if (!mounted) return;
      setState(() {
        _outcome = _Outcome.conflict;
        _message = e.message;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _outcome = _Outcome.failed;
        _message = e.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    setState(() => _busy = true);
    try {
      final order = await widget.service.cancel(_order.id);
      if (!mounted) return;
      setState(() {
        _order = order;
        _outcome = _Outcome.cancelled;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done =
        _outcome == _Outcome.success ||
        _outcome == _Outcome.conflict ||
        _outcome == _Outcome.cancelled;
    return Scaffold(
      appBar: AppBar(
        title: Text(done ? 'Status pembayaran' : 'Checkout'),
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_outcome != _Outcome.none) _statusCard(),
            const SizedBox(height: 16),
            const Text(
              'Ringkasan pesanan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (final item in _order.items) _itemRow(item),
            const Divider(height: 28),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  formatRupiah(_order.total),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            if (!done) ...[
              const SizedBox(height: 24),
              const Text(
                'Metode pembayaran',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Mode simulasi: tidak ada uang yang ditarik dan aplikasi tidak '
                'meminta data kartu.',
                style: TextStyle(fontSize: 12, color: ListingColors.muted),
              ),
              const SizedBox(height: 10),
              for (final entry in paymentMethods.entries)
                _methodTile(entry.key, entry.value),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ListingColors.brand,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _busy ? null : () => _pay(),
                child: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text('Bayar ${formatRupiah(_order.total)}'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _pay(simulateFailure: true),
                child: const Text('Simulasikan pembayaran gagal'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF9A2E22),
                ),
                onPressed: _busy ? null : _cancel,
                child: const Text('Batalkan pesanan'),
              ),
            ] else ...[
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ListingColors.ink,
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Selesai'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusCard() {
    final (icon, color, title, text) = switch (_outcome) {
      _Outcome.success => (
        Icons.check_circle_rounded,
        ListingColors.green,
        'Pembayaran berhasil',
        'Nomor referensi ${_order.paymentReference ?? '-'}. Barang sudah '
            'ditandai terjual untuk penjual.',
      ),
      _Outcome.failed => (
        Icons.error_outline_rounded,
        const Color(0xFF9A2E22),
        'Pembayaran gagal',
        _message ??
            'Pesanan masih menunggu pembayaran. Kamu bisa mencoba lagi.',
      ),
      _Outcome.conflict => (
        Icons.remove_shopping_cart_outlined,
        const Color(0xFF9A2E22),
        'Barang sudah dibeli orang lain',
        _message ?? 'Pesanan ini dibatalkan.',
      ),
      _Outcome.cancelled => (
        Icons.cancel_outlined,
        ListingColors.muted,
        'Pesanan dibatalkan',
        'Barang tidak jadi dibeli.',
      ),
      _Outcome.none => (Icons.info_outline, ListingColors.muted, '', ''),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ListingColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _methodTile(String value, String label) {
    final selected = _method == value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? ListingColors.brandSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? ListingColors.brand : ListingColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: selected ? ListingColors.brand : ListingColors.subtle,
          ),
          title: Text(label),
          onTap: _busy ? null : () => setState(() => _method = value),
        ),
      ),
    );
  }

  Widget _itemRow(OrderItem item) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 56,
          child: ListingImage(url: item.imageUrl, radius: 12),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                'Penjual: ${item.sellerName}',
                style: const TextStyle(
                  fontSize: 12,
                  color: ListingColors.muted,
                ),
              ),
            ],
          ),
        ),
        Text(formatRupiah(item.price)),
      ],
    ),
  );
}
