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

  Future<void> _changeStatus(
    OrderModel order,
    String newStatus, {
    String? cancelReason,
  }) async {
    try {
      await ref.read(orderRepositoryProvider).updateOrderStatus(
            orderId: order.id,
            newStatus: newStatus,
            cancelReason: cancelReason,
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

  Future<void> _confirmCancel(OrderModel order) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelOrderDialog(order: order),
    );
    if (reason == null || !mounted) return;
    await _changeStatus(order, 'Dibatalkan', cancelReason: reason);
  }

  Future<void> _showTrackingUpdateDialog(OrderModel order) async {
    final result = await showDialog<_TrackingInput>(
      context: context,
      builder: (_) => _TrackingUpdateDialog(order: order),
    );

    if (result != null &&
        result.title.isNotEmpty &&
        result.location.isNotEmpty) {
      try {
        await ref.read(orderRepositoryProvider).addTrackingUpdate(
              orderId: order.id,
              title: result.title,
              location: result.location,
              description: result.description,
              trackingNumber: result.trackingNumber,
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
                              onCancel: () => _confirmCancel(order),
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
  final VoidCallback onCancel;
  final VoidCallback onUpdateTracking;

  const _AdminActionButtons({
    required this.order,
    required this.onChangeStatus,
    required this.onCancel,
    required this.onUpdateTracking,
  });

  static const _buttonSize = Size.fromHeight(44);
  static const _buttonPadding = EdgeInsets.symmetric(horizontal: 12);
  static const _buttonTextStyle = TextStyle(
    fontWeight: FontWeight.w600,
    fontSize: 13,
    letterSpacing: -0.2,
  );
  static final _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
  );

  Widget _primary(String label, Color color, VoidCallback onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        minimumSize: _buttonSize,
        padding: _buttonPadding,
        shape: _buttonShape,
        textStyle: _buttonTextStyle,
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }

  Widget _secondary(
    String label,
    VoidCallback onPressed, {
    Color color = DigiTheme.inkPrimary,
    Color borderColor = DigiTheme.borderSubtle,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: borderColor),
        minimumSize: _buttonSize,
        padding: _buttonPadding,
        shape: _buttonShape,
        textStyle: _buttonTextStyle,
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }

  Widget _cancelButton() => _secondary(
        'Batalkan Pesanan',
        onCancel,
        color: DigiTheme.discountRed,
        borderColor: DigiTheme.discountRed,
      );

  Widget _pair(Widget left, Widget right) {
    return Row(
      children: [
        Expanded(child: left),
        const SizedBox(width: 8),
        Expanded(child: right),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (order.status) {
      case 'Menunggu Pembayaran':
        return _pair(
          _cancelButton(),
          _primary(
            'Proses Pesanan',
            DigiTheme.inkPrimary,
            () => onChangeStatus('Diproses'),
          ),
        );
      case 'Diproses':
        return Column(
          children: [
            _pair(
              _secondary('Update Resi', onUpdateTracking),
              _primary(
                'Tandai Dikirim',
                const Color(0xFF7A5AF8),
                () => onChangeStatus('Dikirim'),
              ),
            ),
            const SizedBox(height: 4),
            _cancelButton(),
          ],
        );
      case 'Dikirim':
        return _pair(
          _secondary('Update Lokasi', onUpdateTracking),
          _primary(
            'Tandai Selesai',
            const Color(0xFF067647),
            () => onChangeStatus('Selesai'),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

/// Konfirmasi pembatalan oleh admin. Mengembalikan alasan pembatalan, atau
/// null jika admin mengurungkan niatnya.
class _CancelOrderDialog extends StatefulWidget {
  final OrderModel order;

  const _CancelOrderDialog({required this.order});

  @override
  State<_CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  final _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reasonCtrl.text.trim();
    Navigator.pop(context, reason.isEmpty ? 'Dibatalkan oleh admin' : reason);
  }

  @override
  Widget build(BuildContext context) {
    final isPaid = widget.order.status == 'Diproses';
    return AlertDialog(
      title: const Text('Batalkan Pesanan?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.order.orderNumber} akan dibatalkan dan stok produk '
              'dikembalikan. Tindakan ini tidak dapat diurungkan.',
            ),
            if (isPaid) ...[
              const SizedBox(height: 12),
              const Text(
                'Pesanan ini sudah diproses. Jika pelanggan sudah membayar, '
                'dana harus dikembalikan secara manual.',
                style: TextStyle(
                  color: DigiTheme.discountRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _reasonCtrl,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Alasan (opsional)',
                hintText: 'Mis. Stok barang rusak',
                helperText: 'Alasan ini dapat dilihat pelanggan.',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Kembali'),
        ),
        TextButton(
          onPressed: _submit,
          style: TextButton.styleFrom(foregroundColor: DigiTheme.discountRed),
          child: const Text('Ya, Batalkan'),
        ),
      ],
    );
  }
}

typedef _TrackingInput = ({
  String trackingNumber,
  String title,
  String location,
  String description,
});

/// Controller dimiliki oleh State dialog ini, sehingga baru di-dispose setelah
/// animasi tutup selesai dan TextField benar-benar dilepas dari widget tree.
class _TrackingUpdateDialog extends StatefulWidget {
  final OrderModel order;

  const _TrackingUpdateDialog({required this.order});

  @override
  State<_TrackingUpdateDialog> createState() => _TrackingUpdateDialogState();
}

class _TrackingUpdateDialogState extends State<_TrackingUpdateDialog> {
  late final _resiCtrl =
      TextEditingController(text: widget.order.trackingNumber ?? '');
  late final _locationCtrl =
      TextEditingController(text: widget.order.lastLocation ?? '');
  final _titleCtrl = TextEditingController(text: 'Paket dalam Perjalanan');
  final _descCtrl = TextEditingController();

  @override
  void dispose() {
    _resiCtrl.dispose();
    _locationCtrl.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop<_TrackingInput>(context, (
      trackingNumber: _resiCtrl.text.trim(),
      title: _titleCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      description: _descCtrl.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Update Resi • ${widget.order.orderNumber}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _resiCtrl,
              decoration: const InputDecoration(
                labelText: 'Nomor Resi',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Judul Status',
                hintText: 'Mis. Paket Tiba di Hub Bandung',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _locationCtrl,
              decoration: const InputDecoration(
                labelText: 'Lokasi Saat Ini',
                hintText: 'Mis. Sorting Center Bandung',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
