import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/orders/data/order_repository.dart';
import 'package:digistore/features/orders/domain/order_model.dart';
import 'package:digistore/features/orders/presentation/order_detail_screen.dart';

class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  String _selectedFilter = 'Semua';

  static const List<String> _filters = [
    'Semua',
    'Menunggu Pembayaran',
    'Diproses',
    'Dikirim',
    'Selesai',
    'Dibatalkan',
  ];

  Future<void> _changeStatus(OrderModel order, String newStatus) async {
    try {
      await ref.read(orderRepositoryProvider).updateOrderStatus(
            orderId: order.id,
            newStatus: newStatus,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Status ${order.orderNumber} diubah menjadi "$newStatus".'),
          backgroundColor: const Color(0xFF067647),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengubah status: $e'),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    }
  }

  Future<void> _showTrackingUpdateDialog(OrderModel order) async {
    final resiCtrl = TextEditingController(text: order.trackingNumber ?? '');
    final locationCtrl = TextEditingController(text: order.lastLocation ?? '');
    final titleCtrl = TextEditingController(text: 'Paket dalam Perjalanan');
    final descCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update Resi • ${order.orderNumber}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: resiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nomor Resi',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Judul Status',
                  hintText: 'Mis. Paket Tiba di Hub Bandung',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: locationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Lokasi Saat Ini',
                  hintText: 'Mis. Sorting Center Bandung',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true &&
        titleCtrl.text.trim().isNotEmpty &&
        locationCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(orderRepositoryProvider).addTrackingUpdate(
              orderId: order.id,
              title: titleCtrl.text.trim(),
              location: locationCtrl.text.trim(),
              description: descCtrl.text.trim(),
              trackingNumber: resiCtrl.text.trim(),
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Riwayat pelacakan paket berhasil diperbarui.'),
            backgroundColor: Color(0xFF067647),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui resi: $e'),
            backgroundColor: DigiTheme.discountRed,
          ),
        );
      }
    }

    resiCtrl.dispose();
    locationCtrl.dispose();
    titleCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(allOrdersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Panel Admin • Pesanan')),
      body: Column(
        children: [
          // Filter Status
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _filters.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final filter = _filters[index];
                final selected = _selectedFilter == filter;
                return ChoiceChip(
                  label: Text(filter),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedFilter = filter),
                  selectedColor: DigiTheme.inkPrimary,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : DigiTheme.inkPrimary,
                  ),
                );
              },
            ),
          ),

          Expanded(
            child: ordersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Gagal memuat pesanan: $err')),
              data: (allOrders) {
                final orders = _selectedFilter == 'Semua'
                    ? allOrders
                    : allOrders.where((o) => o.status == _selectedFilter).toList();

                if (orders.isEmpty) {
                  return const Center(
                    child: Text(
                      'Tidak ada pesanan pada filter ini.',
                      style: TextStyle(color: DigiTheme.inkSecondary),
                    ),
                  );
                }

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final dateStr = order.createdAt != null
                        ? DateFormat('dd MMM yyyy, HH:mm', 'id_ID')
                            .format(order.createdAt!)
                        : '-';

                    return InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderDetailScreen(
                              initialOrder: order,
                              isAdminView: true,
                            ),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(14),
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
                                Text(
                                  order.orderNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: DigiTheme.inkPrimary,
                                  ),
                                ),
                                Text(
                                  order.status,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: DigiTheme.accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$dateStr • ${order.items.length} item • ${order.totalAmount.toRupiah()}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: DigiTheme.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${order.shippingMethod} • ${order.shippingAddress}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: DigiTheme.inkSecondary,
                              ),
                            ),
                            if (order.trackingNumber != null &&
                                order.trackingNumber!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Resi: ${order.trackingNumber}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: DigiTheme.accent,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            _AdminActionButtons(
                              order: order,
                              onChangeStatus: (s) => _changeStatus(order, s),
                              onUpdateTracking: () => _showTrackingUpdateDialog(order),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminActionButtons extends StatelessWidget {
  final OrderModel order;
  final ValueChanged<String> onChangeStatus;
  final VoidCallback onUpdateTracking;

  const _AdminActionButtons({
    required this.order,
    required this.onChangeStatus,
    required this.onUpdateTracking,
  });

  @override
  Widget build(BuildContext context) {
    switch (order.status) {
      case 'Menunggu Pembayaran':
        return Row(
          children: [
            OutlinedButton(
              onPressed: () => onChangeStatus('Dibatalkan'),
              style: OutlinedButton.styleFrom(
                foregroundColor: DigiTheme.discountRed,
                side: const BorderSide(color: DigiTheme.discountRed),
              ),
              child: const Text('Batalkan'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(40),
                ),
                onPressed: () => onChangeStatus('Diproses'),
                child: const Text('Proses Pesanan'),
              ),
            ),
          ],
        );
      case 'Diproses':
        return Row(
          children: [
            OutlinedButton.icon(
              onPressed: onUpdateTracking,
              icon: const Icon(Icons.local_shipping_outlined, size: 16),
              label: const Text('Resi'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(40),
                  backgroundColor: const Color(0xFF7A5AF8),
                ),
                onPressed: () => onChangeStatus('Dikirim'),
                child: const Text('Tandai Dikirim'),
              ),
            ),
          ],
        );
      case 'Dikirim':
        return Row(
          children: [
            OutlinedButton.icon(
              onPressed: onUpdateTracking,
              icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
              label: const Text('Lokasi'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(40),
                  backgroundColor: const Color(0xFF067647),
                ),
                onPressed: () => onChangeStatus('Selesai'),
                child: const Text('Tandai Selesai'),
              ),
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
