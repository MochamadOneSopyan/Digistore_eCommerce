import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/checkout/data/midtrans_service.dart';
import 'package:digistore/features/checkout/presentation/midtrans_payment_screen.dart';
import 'package:digistore/features/orders/data/order_repository.dart';
import 'package:digistore/features/orders/domain/order_model.dart';
import 'package:digistore/features/orders/presentation/order_detail_screen.dart';

class OrderTrackingScreen extends ConsumerStatefulWidget {
  const OrderTrackingScreen({super.key});

  @override
  ConsumerState<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends ConsumerState<OrderTrackingScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  /// Pesanan yang halaman pembayarannya sedang dibuka.
  String? _payingOrderId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Diproses':
        return const Color(0xFF0057FF);
      case 'Dikirim':
        return const Color(0xFF7A5AF8);
      case 'Selesai':
        return const Color(0xFF067647);
      case 'Dibatalkan':
        return DigiTheme.inkSecondary;
      case 'Menunggu Pembayaran':
      default:
        return const Color(0xFFF04438);
    }
  }

  Future<void> _resumePayment(
    BuildContext context,
    WidgetRef ref,
    OrderModel order,
  ) async {
    if (_payingOrderId != null) return;
    setState(() => _payingOrderId = order.id);
    try {
      final repository = ref.read(orderRepositoryProvider);
      final savedUrl = order.paymentUrl ?? '';
      final paymentUrl = savedUrl.isNotEmpty
          ? savedUrl
          : await repository.createPaymentLink(order);
      if (!context.mounted) return;

      final result = await Navigator.push<MidtransTransactionStatus?>(
        context,
        MaterialPageRoute(
          builder: (_) => MidtransPaymentScreen(
            orderNumber: order.orderNumber,
            snapUrl: paymentUrl,
          ),
        ),
      );
      if (result == null) return;

      final mappedStatus = await repository.syncMidtransStatus(
        orderId: order.id,
        status: result,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status pesanan ${order.orderNumber}: $mappedStatus')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pembayaran belum bisa dibuka: $e'),
            backgroundColor: DigiTheme.discountRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _payingOrderId = null);
    }
  }

  Future<void> _refreshPaymentStatus(
    BuildContext context,
    WidgetRef ref,
    OrderModel order,
  ) async {
    try {
      final result = await ref
          .read(midtransServiceProvider)
          .getTransactionStatus(order.orderNumber);
      if (result == null) return;

      final mappedStatus = await ref
          .read(orderRepositoryProvider)
          .syncMidtransStatus(orderId: order.id, status: result);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status terbaru: $mappedStatus')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memeriksa status: $e'),
            backgroundColor: DigiTheme.discountRed,
          ),
        );
      }
    }
  }

  Future<void> _cancelOrder(
    BuildContext context,
    WidgetRef ref,
    OrderModel order,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pesanan'),
        content: Text(
          'Batalkan pesanan ${order.orderNumber}? Stok produk akan dikembalikan otomatis.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: DigiTheme.discountRed),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref
          .read(orderRepositoryProvider)
          .cancelOrderAndRestoreStock(order.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pesanan ${order.orderNumber} dibatalkan & stok dikembalikan.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membatalkan pesanan: $e'),
            backgroundColor: DigiTheme.discountRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(userOrdersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Lacak Pesanan Saya')),
      body: ordersAsync.when(
        data: (allOrders) {
          if (allOrders.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 72,
                      color: DigiTheme.inkSecondary,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Belum Ada Pesanan',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: DigiTheme.inkPrimary,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Pesanan perangkat resmi Anda akan muncul di sini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: DigiTheme.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final orders = allOrders
              .where((order) => order.matchesQuery(_searchQuery))
              .toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Cari nomor order, nomor resi, atau kurir...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                    filled: true,
                    fillColor: DigiTheme.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: DigiTheme.borderSubtle),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: DigiTheme.borderSubtle),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: orders.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Tidak ditemukan pesanan atau resi untuk "$_searchQuery".',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: DigiTheme.inkSecondary),
                          ),
                        ),
                      )
                    : ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (context, index) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final order = orders[index];
              final dateStr = order.createdAt != null
                  ? DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(order.createdAt!)
                  : '-';
              final statusColor = _getStatusColor(order.status);

              return InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderDetailScreen(initialOrder: order),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: DigiTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: DigiTheme.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Order Header
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            order.orderNumber,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              order.status,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tanggal: $dateStr',
                      style: const TextStyle(
                        fontSize: 12,
                        color: DigiTheme.inkSecondary,
                      ),
                    ),
                    if (order.trackingNumber != null &&
                        order.trackingNumber!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.local_shipping_outlined,
                            size: 14,
                            color: DigiTheme.accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${order.shippingMethod} • ${order.trackingNumber}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: DigiTheme.accent,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(
                                ClipboardData(text: order.trackingNumber!),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Nomor resi ${order.trackingNumber} disalin.',
                                  ),
                                ),
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(2),
                              child: Icon(
                                Icons.copy_rounded,
                                size: 14,
                                color: DigiTheme.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (order.lastLocation != null &&
                        order.lastLocation!.isNotEmpty &&
                        order.status != 'Menunggu Pembayaran') ...[
                      const SizedBox(height: 3),
                      Text(
                        'Posisi terakhir: ${order.lastLocation}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: DigiTheme.inkSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (order.status == 'Menunggu Pembayaran' &&
                        order.remainingPaymentTime() != null) ...[
                      const SizedBox(height: 4),
                      Builder(
                        builder: (context) {
                          final remaining = order.remainingPaymentTime()!;
                          final hours = remaining.inHours;
                          final minutes = remaining.inMinutes.remainder(60);
                          return Text(
                            remaining == Duration.zero
                                ? 'Batas waktu pembayaran berakhir (dibatalkan otomatis)'
                                : 'Bayar sebelum 24 jam berakhir (${hours}j ${minutes}m tersisa)',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFF04438),
                            ),
                          );
                        },
                      ),
                    ],
                    if (order.status == 'Dibatalkan' &&
                        order.cancelReason != null &&
                        order.cancelReason!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Alasan: ${order.cancelReason}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: DigiTheme.inkSecondary,
                        ),
                      ),
                    ],

                    const Divider(height: 20, color: DigiTheme.borderSubtle),

                    // Items Preview
                    Column(
                      children: order.items.map((item) {
                        final validImg = (item.imageUrl.isNotEmpty && item.imageUrl.startsWith('http'))
                            ? item.imageUrl
                            : 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=500';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: CachedNetworkImage(
                                  imageUrl: validImg,
                                  height: 48,
                                  width: 48,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    color: DigiTheme.canvas,
                                    child: const Center(
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    ),
                                  ),
                                  errorWidget: (context, url, error) => Container(
                                    color: DigiTheme.canvas,
                                    child: const Icon(Icons.devices_other_rounded, size: 20),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.productName,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${item.quantity}x @ ${item.price.toRupiah()}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: DigiTheme.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                item.totalPrice.toRupiah(),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),

                    const Divider(height: 16, color: DigiTheme.borderSubtle),

                    // Shipping & Total
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 16, color: DigiTheme.inkSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${order.shippingMethod} • ${order.shippingAddress}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: DigiTheme.inkSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Transaksi:',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: DigiTheme.inkSecondary,
                          ),
                        ),
                        Text(
                          order.totalAmount.toRupiah(),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: DigiTheme.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    if (order.status == 'Menunggu Pembayaran') ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          OutlinedButton(
                            onPressed: () => _cancelOrder(context, ref, order),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: DigiTheme.discountRed,
                              side: const BorderSide(color: DigiTheme.discountRed),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text('Batal'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _refreshPaymentStatus(context, ref, order),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: DigiTheme.inkPrimary,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                side: const BorderSide(color: DigiTheme.borderSubtle),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text('Cek Status'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _payingOrderId == null
                                  ? () => _resumePayment(context, ref, order)
                                  : null,
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size.fromHeight(40),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text('Bayar'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              );
            },
          ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Gagal memuat pesanan: $err')),
      ),
    );
  }
}
