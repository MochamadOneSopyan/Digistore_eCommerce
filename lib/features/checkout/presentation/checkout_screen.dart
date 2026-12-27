import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/core/services/email_service.dart';
import 'package:digistore/core/services/notification_service.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/cart/data/cart_repository.dart';
import 'package:digistore/features/cart/domain/cart_item_model.dart';
import 'package:digistore/features/checkout/data/location_service.dart';
import 'package:digistore/features/checkout/data/midtrans_service.dart';
import 'package:digistore/features/checkout/data/shipping_service.dart';
import 'package:digistore/features/checkout/presentation/midtrans_payment_screen.dart';
import 'package:digistore/features/checkout/presentation/widgets/address_map_picker_screen.dart';
import 'package:digistore/features/home/domain/product_model.dart';
import 'package:digistore/features/orders/data/order_repository.dart';
import 'package:digistore/features/orders/domain/stock_calculator.dart';
import 'package:digistore/features/orders/presentation/order_tracking_screen.dart';
import 'package:digistore/features/rewards/data/points_repository.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';
import 'package:digistore/features/rewards/presentation/points_redeem_tile.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  final List<CartItemModel> cartItems;
  final int totalPrice;

  const CheckoutScreen({
    super.key,
    required this.cartItems,
    required this.totalPrice,
  });

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _addressCtrl = TextEditingController();
  String _selectedCourierCode = ShippingService.options.first.code;
  double? _selectedLatitude;
  double? _selectedLongitude;
  bool _isLocating = false;
  bool _isProcessing = false;
  bool _usePoints = false;

  ShippingOption get _selectedShipping =>
      ShippingService.findByCode(_selectedCourierCode);

  String get _shippingMethod => _selectedShipping.name;

  int get _shippingCost => ShippingService.calculateCost(
        _selectedShipping,
        targetLat: _selectedLatitude,
        targetLng: _selectedLongitude,
      );

  int get _totalBeforePoints => widget.totalPrice + _shippingCost;

  int get _redeemablePoints =>
      (ref.read(pointsWalletProvider).value ?? const PointsWallet())
          .redeemableFor(_totalBeforePoints);

  int get _pointsUsed => _usePoints ? _redeemablePoints : 0;

  int get _pointsDiscount => PointsWallet.toRupiah(_pointsUsed);

  int get _grandTotal => _totalBeforePoints - _pointsDiscount;

  @override
  void initState() {
    super.initState();
    _loadUserAddress();
  }

  Future<void> _loadUserAddress() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final address = data['address'] as String? ?? '';
        final lat = (data['latitude'] as num?)?.toDouble();
        final lng = (data['longitude'] as num?)?.toDouble();
        if (!mounted) return;
        setState(() {
          if (address.isNotEmpty) _addressCtrl.text = address;
          _selectedLatitude = lat;
          _selectedLongitude = lng;
        });
      }
    }
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    super.dispose();
  }

  String _generateOrderNumber() {
    final dateStr = DateFormat('yyyyMMdd').format(DateTime.now());
    // Sekitar 1 juta kombinasi per hari, tanpa huruf yang mirip angka.
    const alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
    final random = Random.secure();
    final suffix = List.generate(
      4,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
    return 'DGS-$dateStr-$suffix';
  }

  Future<void> _pickAddressOnMap() async {
    final result = await Navigator.push<LocationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => AddressMapPickerScreen(
          initialLatitude: _selectedLatitude,
          initialLongitude: _selectedLongitude,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _addressCtrl.text = result.formattedAddress;
        _selectedLatitude = result.latitude;
        _selectedLongitude = result.longitude;
      });
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final locationService = ref.read(locationServiceProvider);
      final pos = await locationService.getCurrentPosition();
      final address = await locationService.reverseGeocode(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _addressCtrl.text = address;
        _selectedLatitude = pos.latitude;
        _selectedLongitude = pos.longitude;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _processCheckout() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sesi pengguna telah berakhir.')),
      );
      return;
    }

    setState(() => _isProcessing = true);
    final changedPrices = <String, int>{};
    // Dikunci di awal: saldo dompet berubah begitu pesanan tersimpan.
    final pointsUsed = _pointsUsed;
    final pointsDiscount = _pointsDiscount;
    final grandTotal = _grandTotal;

    try {
      final firestore = FirebaseFirestore.instance;
      final orderNumber = _generateOrderNumber();
      final orderRef = firestore.collection('orders').doc();

      // Ambil snapshot keranjang sebelum transaksi (aturan Firestore: semua read sebelum write)
      final cartSnapshot = await firestore
          .collection('users')
          .doc(user.uid)
          .collection('cart')
          .get();

      await firestore.runTransaction((transaction) async {
        // 1. Baca & validasi seluruh stok produk terlebih dahulu
        changedPrices.clear();
        final itemsByProduct = <String, List<CartItemModel>>{};
        for (final item in widget.cartItems) {
          itemsByProduct.putIfAbsent(item.productId, () => []).add(item);
        }

        final productUpdates =
            <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};
        for (final entry in itemsByProduct.entries) {
          final productRef = firestore.collection('products').doc(entry.key);
          final data = (await transaction.get(productRef)).data();
          final productName = entry.value.first.productName;

          if (data == null) {
            throw 'Perangkat $productName tidak lagi tersedia.';
          }

          final product = ProductModel.fromMap(data, entry.key);
          for (final item in entry.value) {
            final price = product.getPriceForVariantLabel(item.variant);
            if (price != item.price) changedPrices[item.id] = price;
          }

          productUpdates[productRef] = applyStockChanges(
            data,
            entry.value.map((i) => (variant: i.variant, delta: -i.quantity)),
            productName: productName,
          );
        }

        if (changedPrices.isNotEmpty) {
          throw 'Harga produk di keranjang sudah berubah. '
              'Keranjang telah diperbarui, silakan periksa kembali.';
        }

        final walletRef = ref.read(pointsRepositoryProvider).walletRef(user.uid);
        if (pointsUsed > 0) {
          final wallet =
              PointsWallet.fromMap((await transaction.get(walletRef)).data());
          if (wallet.balance < pointsUsed) {
            throw 'Saldo poin sudah berubah. Silakan periksa kembali.';
          }
        }

        // 2. Kurangi stok semua produk dan poin yang dipakai
        if (pointsUsed > 0) {
          transaction.update(walletRef, {
            'pointsSpent': FieldValue.increment(pointsUsed),
            'lastOrderId': orderRef.id,
          });
        }
        for (final entry in productUpdates.entries) {
          transaction.update(entry.key, {
            ...entry.value,
            'lastStockOrderId': orderRef.id,
          });
        }

        // 3. Buat dokumen pesanan baru
        final trackingNumber = ShippingService.generateTrackingNumber(
          courierCode: _selectedCourierCode,
          orderNumber: orderNumber,
        );
        transaction.set(orderRef, {
          'orderNumber': orderNumber,
          'userId': user.uid,
          'customerName': user.displayName ?? 'Pelanggan DigiStore',
          'customerEmail': user.email ?? '',
          'items': widget.cartItems.map((item) => item.toMap()).toList(),
          'shippingMethod': _shippingMethod,
          'courierCode': _selectedCourierCode,
          'shippingCost': _shippingCost,
          'trackingNumber': trackingNumber,
          'lastLocation': ShippingService.originName,
          'trackingHistory': [
            {
              'title': 'Pesanan Dibuat',
              'location': ShippingService.originName,
              'description':
                  'Pesanan berhasil dibuat dengan kurir $_shippingMethod. Menunggu pembayaran.',
              'timestamp': Timestamp.now(),
            },
          ],
          'shippingAddress': _addressCtrl.text.trim(),
          if (_selectedLatitude != null) 'latitude': _selectedLatitude,
          if (_selectedLongitude != null) 'longitude': _selectedLongitude,
          'totalAmount': grandTotal,
          if (pointsUsed > 0) 'pointsUsed': pointsUsed,
          if (pointsUsed > 0) 'pointsDiscount': pointsDiscount,
          'status': 'Menunggu Pembayaran',
          'variantStockTracked': true,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // 4. Simpan alamat & koordinat terakhir pengguna
        final userRef = firestore.collection('users').doc(user.uid);
        transaction.set(
          userRef,
          {
            'address': _addressCtrl.text.trim(),
            if (_selectedLatitude != null) 'latitude': _selectedLatitude,
            if (_selectedLongitude != null) 'longitude': _selectedLongitude,
          },
          SetOptions(merge: true),
        );

        // 5. Kosongkan keranjang belanja user
        for (final doc in cartSnapshot.docs) {
          transaction.delete(doc.reference);
        }
      });

      // Tampilkan Notifikasi Native System Tray Android
      await ref.read(notificationServiceProvider).showNotification(
            title: 'Pesanan Dibuat ($orderNumber)',
            body: 'Pesanan perangkat Anda telah berhasil dibuat. Silakan selesaikan pembayaran.',
          );

      // 6. Buat transaksi Midtrans Sandbox Snap & buka halaman pembayaran
      String finalStatusMessage = 'Pesanan $orderNumber berhasil dibuat!';
      Color snackbarColor = const Color(0xFF067647);

      try {
        final snap = await ref.read(midtransServiceProvider).createSnapTransaction(
              orderId: orderNumber,
              grossAmount: grandTotal,
              pointsDiscount: pointsDiscount,
              items: widget.cartItems,
              shippingCost: _shippingCost,
              shippingMethod: _shippingMethod,
              customerName: user.displayName ?? 'Pelanggan DigiStore',
              customerEmail: user.email ?? 'customer@digistore.app',
              customerAddress: _addressCtrl.text.trim(),
            );

        await orderRef.update({'paymentUrl': snap.redirectUrl});

        // SP019 - Awaiting Payment email
        final customerEmail = user.email ?? '';
        final customerName = user.displayName ?? 'Pelanggan DigiStore';
        ref.read(emailServiceProvider).sendAwaitingPayment(
              to: customerEmail,
              customerName: customerName,
              orderNumber: orderNumber,
              totalAmount: grandTotal,
              shippingMethod: _shippingMethod,
              paymentUrl: snap.redirectUrl,
            );

        if (!mounted) return;
        final paymentResult = await Navigator.push<MidtransTransactionStatus?>(
          context,
          MaterialPageRoute(
            builder: (_) => MidtransPaymentScreen(
              orderNumber: orderNumber,
              snapUrl: snap.redirectUrl,
            ),
          ),
        );

        if (paymentResult != null) {
          // Memperbarui status, mengembalikan stok bila batal, dan mengirim
          // email pembayaran berhasil atau pembatalan.
          final mappedStatus = await ref
              .read(orderRepositoryProvider)
              .syncMidtransStatus(orderId: orderRef.id, status: paymentResult);

          final emailService = ref.read(emailServiceProvider);
          final payType = (paymentResult.paymentType ?? '').toLowerCase();
          final isVaPayment = payType.contains('bank_transfer') ||
              payType.contains('echannel') ||
              payType.contains('va');

          if (mappedStatus == 'Diproses') {
            finalStatusMessage = 'Pembayaran $orderNumber berhasil! Pesanan sedang diproses.';
            await ref.read(notificationServiceProvider).showNotification(
                  title: 'Pembayaran Berhasil',
                  body: 'Pembayaran $orderNumber telah diverifikasi. Pesanan sedang diproses.',
                );
          } else if (mappedStatus == 'Dibatalkan') {
            finalStatusMessage = 'Pembayaran $orderNumber dibatalkan atau kedaluwarsa.';
            snackbarColor = DigiTheme.discountRed;
          } else {
            finalStatusMessage = 'Pesanan $orderNumber menunggu penyelesaian pembayaran.';
            snackbarColor = DigiTheme.accent;
            // SP034 - Virtual Account Notification email
            if (isVaPayment) {
              emailService.sendVirtualAccountNotification(
                to: customerEmail,
                customerName: customerName,
                orderNumber: orderNumber,
                totalAmount: grandTotal,
                paymentMethod: paymentResult.paymentType,
                paymentUrl: snap.redirectUrl,
              );
            }
          }
        }
      } catch (midtransError) {
        finalStatusMessage = 'Pesanan $orderNumber dibuat, namun Midtrans gagal dimuat: $midtransError';
        snackbarColor = const Color(0xFFB54708);
      }

      if (!mounted) return;

      // Navigasi ke Layar Lacak Pesanan
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const OrderTrackingScreen()),
        (route) => route.isFirst,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(finalStatusMessage),
          backgroundColor: snackbarColor,
        ),
      );
    } catch (e) {
      for (final entry in changedPrices.entries) {
        await ref
            .read(cartRepositoryProvider)
            .updatePrice(entry.key, entry.value);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
      // Total di layar ini sudah usang; kembali ke keranjang.
      if (changedPrices.isNotEmpty) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet =
        ref.watch(pointsWalletProvider).value ?? const PointsWallet();

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout Transaksi')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Alamat Pengiriman & Pinpoint Peta
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Alamat Pengiriman',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                          if (_selectedLatitude != null && _selectedLongitude != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF067647).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF067647)),
                                  SizedBox(width: 4),
                                  Text(
                                    'Titik GPS Terpasang',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF067647),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isProcessing ? null : _pickAddressOnMap,
                              icon: const Icon(Icons.map_outlined, size: 18),
                              label: const Text('Pinpoint di Peta'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: DigiTheme.inkPrimary,
                                side: const BorderSide(color: DigiTheme.borderSubtle),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: (_isProcessing || _isLocating) ? null : _useCurrentLocation,
                              icon: _isLocating
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.my_location_rounded, size: 18),
                              label: Text(_isLocating ? 'Mencari...' : 'Lokasi Saya'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: DigiTheme.accent,
                                side: const BorderSide(color: DigiTheme.borderSubtle),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _addressCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          hintText: 'Jalan, Nomor Rumah, Kelurahan, Kecamatan, Kota, Kode Pos',
                        ),
                        validator: (val) {
                          if (val == null || val.trim().length < 10) {
                            return 'Masukkan alamat pengiriman yang lengkap (minimal 10 karakter)';
                          }
                          return null;
                        },
                      ),
                      if (_selectedLatitude != null && _selectedLongitude != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Koordinat pengantaran: ${_selectedLatitude!.toStringAsFixed(5)}, ${_selectedLongitude!.toStringAsFixed(5)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: DigiTheme.inkSecondary,
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // 2. Metode Pengiriman
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Jasa Pengiriman',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                          if (_selectedLatitude != null &&
                              _selectedLongitude != null)
                            Builder(
                              builder: (context) {
                                final km = ShippingService.calculateDistanceKm(
                                  targetLat: _selectedLatitude!,
                                  targetLng: _selectedLongitude!,
                                );
                                return Text(
                                  'Jarak ≈ ${km.toStringAsFixed(1)} km',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: DigiTheme.accent,
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: DigiTheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: DigiTheme.borderSubtle),
                        ),
                        child: Column(
                          children: List.generate(ShippingService.options.length, (i) {
                            final option = ShippingService.options[i];
                            final isSelected = _selectedCourierCode == option.code;
                            final cost = ShippingService.calculateCost(
                              option,
                              targetLat: _selectedLatitude,
                              targetLng: _selectedLongitude,
                            );
                            final isFirst = i == 0;
                            final isLast = i == ShippingService.options.length - 1;

                            return Column(
                              children: [
                                if (!isFirst)
                                  const Divider(height: 1, color: DigiTheme.borderSubtle),
                                InkWell(
                                  onTap: () => setState(() => _selectedCourierCode = option.code),
                                  borderRadius: BorderRadius.vertical(
                                    top: isFirst ? const Radius.circular(10) : Radius.zero,
                                    bottom: isLast ? const Radius.circular(10) : Radius.zero,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isSelected
                                              ? Icons.radio_button_checked_rounded
                                              : Icons.radio_button_unchecked_rounded,
                                          color: isSelected
                                              ? DigiTheme.accent
                                              : DigiTheme.inkSecondary,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                option.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${option.eta} • ${option.subtitle}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: DigiTheme.inkSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          option.isPickup ? 'Gratis' : cost.toRupiah(),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                            color: option.isPickup
                                                ? const Color(0xFF067647)
                                                : DigiTheme.inkPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // 3. Rincian Item Pesanan
                      const Text(
                        'Ringkasan Pesanan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: DigiTheme.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: DigiTheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: DigiTheme.borderSubtle),
                        ),
                        child: Column(
                          children: widget.cartItems.map((item) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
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
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // 4. Tukar poin dari game
                      PointsRedeemTile(
                        balance: wallet.balance,
                        redeemable: _redeemablePoints,
                        value: _usePoints && _redeemablePoints > 0,
                        onChanged: _isProcessing
                            ? null
                            : (value) => setState(() => _usePoints = value),
                      ),

                      const SizedBox(height: 24),

                      // 5. Rincian Pembayaran
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: DigiTheme.canvas,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: DigiTheme.borderSubtle),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Subtotal Perangkat', style: TextStyle(color: DigiTheme.inkSecondary)),
                                Text(widget.totalPrice.toRupiah(), style: const TextStyle(fontWeight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Biaya Pengiriman', style: TextStyle(color: DigiTheme.inkSecondary)),
                                Text(_shippingCost.toRupiah(), style: const TextStyle(fontWeight: FontWeight.w600)),
                              ],
                            ),
                            if (_pointsDiscount > 0) ...[
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Potongan $_pointsUsed poin', style: const TextStyle(color: DigiTheme.inkSecondary)),
                                  Text(
                                    '-${_pointsDiscount.toRupiah()}',
                                    style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF067647)),
                                  ),
                                ],
                              ),
                            ],
                            const Divider(height: 20, color: DigiTheme.borderSubtle),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total Tagihan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: DigiTheme.inkPrimary,
                                  ),
                                ),
                                Text(
                                  _grandTotal.toRupiah(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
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
                ),
              ),
            ),

            // Bottom Confirm Button
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: DigiTheme.surface,
                border: Border(top: BorderSide(color: DigiTheme.borderSubtle)),
              ),
              child: MotionSpringTap(
                onTap: _isProcessing ? null : _processCheckout,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : _processCheckout,
                  child: _isProcessing
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Buat Pesanan & Bayar (Midtrans)'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
