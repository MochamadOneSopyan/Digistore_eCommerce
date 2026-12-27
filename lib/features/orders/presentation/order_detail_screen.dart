import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/orders/data/order_repository.dart';
import 'package:digistore/features/orders/domain/order_model.dart';

class OrderDetailScreen extends ConsumerWidget {
  final OrderModel initialOrder;
  final bool isAdminView;

  const OrderDetailScreen({
    super.key,
    required this.initialOrder,
    this.isAdminView = false,
  });

  static const List<String> _timelineSteps = [
    'Menunggu Pembayaran',
    'Diproses',
    'Dikirim',
    'Selesai',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersList = isAdminView
        ? ref.watch(allOrdersProvider).value
        : ref.watch(userOrdersProvider).value;

    final order = ordersList?.firstWhere(
          (o) => o.id == initialOrder.id,
          orElse: () => initialOrder,
        ) ??
        initialOrder;

    final dateStr = order.createdAt != null
        ? DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(order.createdAt!)
        : '-';

    return Scaffold(
      appBar: AppBar(title: Text('Detail ${order.orderNumber}')),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Ringkasan Nomor & Status
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DigiTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DigiTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: DigiTheme.inkPrimary,
                        ),
                      ),
                      _StatusBadge(status: order.status),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tanggal Transaksi: $dateStr',
                  style: const TextStyle(
                    fontSize: 12,
                    color: DigiTheme.inkSecondary,
                  ),
                ),
                if (order.paymentMethod != null &&
                    order.paymentMethod!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Metode Pembayaran: ${order.paymentMethod!.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: DigiTheme.inkSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. Nomor Resi & Riwayat Pelacakan Paket
          if ((order.trackingNumber != null && order.trackingNumber!.isNotEmpty) ||
              order.trackingHistory.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: DigiTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: DigiTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pelacakan Resi Pengiriman',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: DigiTheme.inkPrimary,
                        ),
                      ),
                      if (order.trackingNumber != null &&
                          order.trackingNumber!.isNotEmpty)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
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
                          icon: const Icon(Icons.copy_rounded, size: 15),
                          label: const Text('Salin', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                  if (order.trackingNumber != null &&
                      order.trackingNumber!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: DigiTheme.canvas,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: DigiTheme.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.local_shipping_outlined,
                            size: 18,
                            color: DigiTheme.accent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.shippingMethod,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: DigiTheme.inkSecondary,
                                  ),
                                ),
                                Text(
                                  order.trackingNumber!,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: DigiTheme.inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (order.trackingHistory.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    ...order.trackingHistory.reversed.map((event) {
                      final tsStr = event.timestamp != null
                          ? DateFormat('dd MMM yyyy, HH:mm', 'id_ID')
                              .format(event.timestamp!)
                          : '-';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: DigiTheme.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    event.title,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: DigiTheme.inkPrimary,
                                    ),
                                  ),
                                  if (event.location.isNotEmpty)
                                    Text(
                                      event.location,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: DigiTheme.inkSecondary,
                                      ),
                                    ),
                                  if (event.description.isNotEmpty)
                                    Text(
                                      event.description,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: DigiTheme.inkSecondary,
                                      ),
                                    ),
                                  Text(
                                    tsStr,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: DigiTheme.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 3. Timeline Pengiriman
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DigiTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DigiTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Timeline Status Pesanan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DigiTheme.inkPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                if (order.status == 'Dibatalkan')
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DigiTheme.discountRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cancel_outlined,
                          color: DigiTheme.discountRed,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            order.stockRestored
                                ? 'Pesanan dibatalkan. Stok produk telah dikembalikan.'
                                : 'Pesanan ini telah dibatalkan.',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: DigiTheme.discountRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  _OrderTimeline(currentStatus: order.status),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3. Alamat & Peta Titik Koordinat Pengantaran
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DigiTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DigiTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lokasi Pengantaran',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DigiTheme.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  order.shippingMethod,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: DigiTheme.accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  order.shippingAddress,
                  style: const TextStyle(
                    fontSize: 13,
                    color: DigiTheme.inkPrimary,
                  ),
                ),
                if (order.latitude != null && order.longitude != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Koordinat: ${order.latitude!.toStringAsFixed(5)}, ${order.longitude!.toStringAsFixed(5)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: DigiTheme.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      height: 190,
                      child: FlutterMap(
                        options: MapOptions(
                          initialCenter: LatLng(order.latitude!, order.longitude!),
                          initialZoom: 16.0,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.digistore.app',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(order.latitude!, order.longitude!),
                                width: 42,
                                height: 42,
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  size: 40,
                                  color: DigiTheme.accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Tidak ada titik koordinat peta pada pesanan ini.',
                    style: TextStyle(
                      fontSize: 12,
                      color: DigiTheme.inkSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. Rincian Produk & Total
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DigiTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DigiTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Daftar Perangkat',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DigiTheme.inkPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ...order.items.map((item) {
                  final validImg = (item.imageUrl.isNotEmpty &&
                          item.imageUrl.startsWith('http'))
                      ? item.imageUrl
                      : 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=500';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: validImg,
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.productName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              if (item.variant.isNotEmpty)
                                Text(
                                  'Varian: ${item.variant}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: DigiTheme.inkSecondary,
                                  ),
                                ),
                              Text(
                                '${item.quantity}x @ ${item.price.toRupiah()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: DigiTheme.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          item.totalPrice.toRupiah(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 20, color: DigiTheme.borderSubtle),
                if (order.pointsDiscount > 0) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Potongan ${order.pointsUsed} poin',
                        style: const TextStyle(
                          fontSize: 13,
                          color: DigiTheme.inkSecondary,
                        ),
                      ),
                      Text(
                        '-${order.pointsDiscount.toRupiah()}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF067647),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Tagihan',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: DigiTheme.inkSecondary,
                      ),
                    ),
                    Text(
                      order.totalAmount.toRupiah(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: DigiTheme.inkPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderTimeline extends StatelessWidget {
  final String currentStatus;

  const _OrderTimeline({required this.currentStatus});

  static const _steps = [
    (status: 'Menunggu Pembayaran', subtitle: 'Pesanan dibuat & menunggu pembayaran'),
    (status: 'Diproses', subtitle: 'Pembayaran diterima, perangkat sedang disiapkan'),
    (status: 'Dikirim', subtitle: 'Pesanan sedang dalam perjalanan ke lokasi Anda'),
    (status: 'Selesai', subtitle: 'Pesanan telah diterima pelanggan'),
  ];

  @override
  Widget build(BuildContext context) {
    final activeIndex = OrderDetailScreen._timelineSteps.indexOf(currentStatus);
    final currentIdx = activeIndex < 0 ? 0 : activeIndex;

    return Column(
      children: List.generate(_steps.length, (index) {
        final step = _steps[index];
        final isCompleted = index <= currentIdx;
        final isCurrent = index == currentIdx;
        final isLast = index == _steps.length - 1;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCompleted
                        ? DigiTheme.accent
                        : DigiTheme.borderSubtle,
                  ),
                  child: Icon(
                    isCompleted ? Icons.check_rounded : Icons.circle,
                    size: isCompleted ? 14 : 8,
                    color: Colors.white,
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 30,
                    color: index < currentIdx
                        ? DigiTheme.accent
                        : DigiTheme.borderSubtle,
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.status,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                        color: isCompleted
                            ? DigiTheme.inkPrimary
                            : DigiTheme.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      step.subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DigiTheme.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  Color get _color {
    switch (status) {
      case 'Diproses':
        return const Color(0xFF0057FF);
      case 'Dikirim':
        return const Color(0xFF7A5AF8);
      case 'Selesai':
        return const Color(0xFF067647);
      case 'Dibatalkan':
        return DigiTheme.inkSecondary;
      default:
        return const Color(0xFFF04438);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: _color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
