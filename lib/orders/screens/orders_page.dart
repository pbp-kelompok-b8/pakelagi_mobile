import 'package:flutter/material.dart';

import '../../core/api_session.dart';
import '../../listings/utils/format.dart';
import '../../listings/widgets/listing_image.dart';
import '../../listings/widgets/listing_style.dart';
import '../models/order_models.dart';
import '../services/order_service.dart';
import 'checkout_page.dart';

/// Riwayat pesanan (Pembelian) dan barang terjual lewat aplikasi (Penjualan).
class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key, required this.service});

  final OrderService service;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Pesanan'),
        backgroundColor: const Color(0xFFFBF8F3),
        surfaceTintColor: Colors.transparent,
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Pembelian'),
            Tab(text: 'Penjualan'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _PurchasesTab(service: service),
          _SalesTab(service: service),
        ],
      ),
    ),
  );
}

class _PurchasesTab extends StatefulWidget {
  const _PurchasesTab({required this.service});

  final OrderService service;

  @override
  State<_PurchasesTab> createState() => _PurchasesTabState();
}

class _PurchasesTabState extends State<_PurchasesTab> {
  late Future<Paged<Order>> _future = widget.service.fetchOrders();

  Future<void> _reload() async {
    setState(() => _future = widget.service.fetchOrders());
    await _future.then((_) {}, onError: (_) {});
  }

  Future<void> _act(Future<Order> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) await _reload();
  }

  Future<void> _openCheckout(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CheckoutPage(service: widget.service, order: order),
      ),
    );
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) => _PagedList<Order>(
    future: _future,
    onRefresh: _reload,
    emptyTitle: 'Belum ada pesanan',
    emptyMessage: 'Pesanan dari keranjang akan muncul di sini.',
    itemBuilder: (order) => _OrderCard(
      order: order,
      actions: [
        if (order.isPending) ...[
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ListingColors.brand),
            onPressed: () => _openCheckout(order),
            child: const Text('Bayar'),
          ),
          TextButton(
            onPressed: () => _act(() => widget.service.cancel(order.id)),
            child: const Text('Batalkan'),
          ),
        ],
        if (order.isPaid)
          OutlinedButton(
            onPressed: () => _act(() => widget.service.complete(order.id)),
            child: const Text('Barang sudah diterima'),
          ),
      ],
    ),
  );
}

class _SalesTab extends StatefulWidget {
  const _SalesTab({required this.service});

  final OrderService service;

  @override
  State<_SalesTab> createState() => _SalesTabState();
}

class _SalesTabState extends State<_SalesTab> {
  late Future<Paged<Sale>> _future = widget.service.fetchSales();

  Future<void> _reload() async {
    setState(() => _future = widget.service.fetchSales());
    await _future.then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) => _PagedList<Sale>(
    future: _future,
    onRefresh: _reload,
    emptyTitle: 'Belum ada penjualan',
    emptyMessage: 'Barang yang dibeli lewat aplikasi akan muncul di sini.',
    itemBuilder: (sale) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox.square(
        dimension: 52,
        child: ListingImage(url: sale.imageUrl, radius: 10),
      ),
      title: Text(sale.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${OrderStatus.label(sale.orderStatus)} · Pembeli: ${sale.buyerName}',
      ),
      trailing: Text(
        formatRupiah(sale.price),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// Daftar dari satu `Future` dengan keadaan loading, error, dan kosong.
class _PagedList<T> extends StatelessWidget {
  const _PagedList({
    required this.future,
    required this.onRefresh,
    required this.itemBuilder,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final Future<Paged<T>> future;
  final Future<void> Function() onRefresh;
  final Widget Function(T item) itemBuilder;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) => FutureBuilder<Paged<T>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      final Widget content;
      if (snapshot.hasError) {
        final error = snapshot.error;
        content = ListingMessage(
          icon: Icons.wifi_off_rounded,
          title: 'Gagal memuat',
          message: error is ApiException ? error.message : 'Terjadi kesalahan.',
          actionLabel: 'Coba lagi',
          onAction: onRefresh,
        );
      } else if (snapshot.data!.results.isEmpty) {
        content = ListingMessage(
          icon: Icons.receipt_long_outlined,
          title: emptyTitle,
          message: emptyMessage,
        );
      } else {
        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: snapshot.data!.results.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                itemBuilder(snapshot.data!.results[index]),
          ),
        );
      }
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(children: [content]),
      );
    },
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.actions});

  final Order order;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: ListingColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Pesanan #${order.id}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              OrderStatus.label(order.status),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: ListingColors.brand,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final item in order.items)
          Text(
            '• ${item.title} — ${formatRupiah(item.price)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        const SizedBox(height: 6),
        Text(
          'Total ${formatRupiah(order.total)}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ],
    ),
  );
}
