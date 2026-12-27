import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/core/services/email_service.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/checkout/data/midtrans_service.dart';
import 'package:digistore/features/checkout/data/shipping_service.dart';
import 'package:digistore/features/orders/domain/order_model.dart';
import 'package:digistore/features/orders/domain/stock_calculator.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  return OrderRepository(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
    emailService: ref.watch(emailServiceProvider),
    midtransService: ref.watch(midtransServiceProvider),
  );
});

final userOrdersProvider =
    StreamProvider.autoDispose<List<OrderModel>>((ref) {
  ref.watch(currentUidProvider);
  return ref.watch(orderRepositoryProvider).getUserOrders();
});

final allOrdersProvider =
    StreamProvider.autoDispose<List<OrderModel>>((ref) {
  ref.watch(currentUidProvider);
  return ref.watch(orderRepositoryProvider).getAllOrders();
});

class OrderRepository {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final EmailService? emailService;
  final MidtransService? midtransService;
  final Set<String> _autoCancellingIds = {};

  static const String _waiting = 'Menunggu Pembayaran';

  OrderRepository({
    required this.auth,
    required this.firestore,
    this.emailService,
    this.midtransService,
  });

  Stream<List<OrderModel>> getUserOrders() {
    final uid = auth.currentUser?.uid;
    if (uid == null) return Stream.value([]);

    return firestore
        .collection('orders')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map(_mapAndSortOrders);
  }

  Stream<List<OrderModel>> getAllOrders() {
    return firestore
        .collection('orders')
        .snapshots()
        .map(_mapAndSortOrders);
  }

  List<OrderModel> _mapAndSortOrders(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final now = DateTime.now();
    final list = snapshot.docs
        .map((doc) => OrderModel.fromMap(doc.data(), doc.id))
        .toList();

    for (final order in list) {
      if (order.isPaymentExpired(now: now)) {
        autoCancelExpiredOrder(order);
      }
    }

    list.sort((a, b) {
      if (a.createdAt == null && b.createdAt == null) return 0;
      if (a.createdAt == null) return 1;
      if (b.createdAt == null) return -1;
      return b.createdAt!.compareTo(a.createdAt!);
    });

    return list;
  }

  /// Otomatis membatalkan pesanan yang belum dibayar melewati 24 jam
  /// dan mengembalikan stok produk ke Firestore.
  ///
  /// Status Midtrans dicek lebih dulu. Jika sudah dibayar pesanan diproses,
  /// dan jika statusnya tidak bisa dicek pesanan dibiarkan apa adanya.
  Future<void> autoCancelExpiredOrder(OrderModel order) async {
    final orderId = order.id;
    if (_autoCancellingIds.contains(orderId)) return;
    _autoCancellingIds.add(orderId);
    try {
      final payment = await midtransService?.getTransactionStatus(
        order.orderNumber,
      );
      if (payment == null) return;
      if (payment.toOrderStatus() != _waiting) {
        await syncMidtransStatus(orderId: orderId, status: payment);
        return;
      }
      await _updateStatusWithStockCheck(
        orderId: orderId,
        newStatus: 'Dibatalkan',
        extraFields: {
          'cancelReason': 'Batas waktu pembayaran 24 jam berakhir',
        },
        onlyIfWaiting: true,
      );
    } catch (_) {
      // Diabaikan agar stream daftar pesanan tidak terganggu
    } finally {
      _autoCancellingIds.remove(orderId);
    }
  }

  /// Menyinkronkan status Midtrans ke dokumen order dan mengembalikan stok
  /// secara atomik jika status berubah menjadi 'Dibatalkan'.
  Future<String> syncMidtransStatus({
    required String orderId,
    required MidtransTransactionStatus status,
  }) async {
    final mappedStatus = status.toOrderStatus();
    if (status.syncedByServer) return mappedStatus;

    await _updateStatusWithStockCheck(
      orderId: orderId,
      newStatus: mappedStatus,
      extraFields: {
        if (status.paymentType != null) 'paymentMethod': status.paymentType,
        'midtransTransactionStatus': status.transactionStatus,
      },
      onlyIfWaiting: true,
    );
    return mappedStatus;
  }

  /// Meminta tautan pembayaran untuk pesanan yang belum memilikinya, misalnya
  /// karena koneksi terputus saat checkout, lalu menyimpannya di pesanan.
  Future<String> createPaymentLink(OrderModel order) async {
    final midtrans = midtransService;
    if (midtrans == null) throw 'Layanan pembayaran tidak tersedia.';
    if (order.isPaymentExpired()) throw 'Batas waktu pembayaran sudah berakhir.';

    final snap = await midtrans.createSnapTransaction(
      orderId: order.orderNumber,
      grossAmount: order.totalAmount,
      items: order.items,
      shippingCost: order.shippingCost,
      shippingMethod: order.shippingMethod,
      customerName: order.customerName ?? '',
      customerEmail: order.customerEmail ?? '',
      customerAddress: order.shippingAddress,
      pointsDiscount: order.pointsDiscount,
    );
    await firestore
        .collection('orders')
        .doc(order.id)
        .update({'paymentUrl': snap.redirectUrl});
    return snap.redirectUrl;
  }

  /// Membatalkan pesanan yang masih menunggu pembayaran dan mengembalikan stok produk.
  Future<void> cancelOrderAndRestoreStock(String orderId) async {
    final snap = await firestore.collection('orders').doc(orderId).get();
    final orderNumber = snap.data()?['orderNumber'] as String?;
    if (orderNumber != null) {
      MidtransTransactionStatus? payment;
      try {
        payment = await midtransService?.getTransactionStatus(orderNumber);
      } catch (_) {
        // Pembatalan tetap boleh saat status pembayaran tidak bisa dicek
      }
      if (payment != null && payment.toOrderStatus() == 'Diproses') {
        await syncMidtransStatus(orderId: orderId, status: payment);
        throw 'Pesanan ini sudah dibayar.';
      }
    }

    await _updateStatusWithStockCheck(
      orderId: orderId,
      newStatus: 'Dibatalkan',
      onlyIfWaiting: true,
    );
  }

  /// Memperbarui status pesanan oleh admin (Diproses -> Dikirim -> Selesai / Dibatalkan).
  Future<void> updateOrderStatus({
    required String orderId,
    required String newStatus,
    String? cancelReason,
  }) async {
    await _updateStatusWithStockCheck(
      orderId: orderId,
      newStatus: newStatus,
      extraFields: {
        if (cancelReason != null) 'cancelReason': cancelReason,
      },
    );
  }

  /// Menambahkan riwayat pelacakan paket / update nomor resi oleh admin.
  Future<void> addTrackingUpdate({
    required String orderId,
    required String title,
    required String location,
    String description = '',
    String? trackingNumber,
  }) async {
    final orderRef = firestore.collection('orders').doc(orderId);
    final event = TrackingEvent(
      title: title,
      location: location,
      description: description,
      timestamp: DateTime.now(),
    );

    await orderRef.update({
      if (trackingNumber != null && trackingNumber.trim().isNotEmpty)
        'trackingNumber': trackingNumber.trim(),
      'lastLocation': location,
      'trackingHistory': FieldValue.arrayUnion([event.toMap()]),
    });
  }

  TrackingEvent _defaultEventForStatus(String status, Map<String, dynamic> orderData) {
    final courier = orderData['shippingMethod']?.toString() ?? 'Kurir';
    final address = orderData['shippingAddress']?.toString() ?? 'Alamat Tujuan';
    switch (status) {
      case 'Diproses':
        return const TrackingEvent(
          title: 'Pesanan Sedang Dikemas',
          location: ShippingService.originName,
          description: 'Pembayaran diterima. Paket sedang disiapkan di gudang.',
        );
      case 'Dikirim':
        return TrackingEvent(
          title: 'Paket Diserahkan ke Kurir',
          location: ShippingService.originName,
          description: 'Paket dalam perjalanan bersama $courier.',
        );
      case 'Selesai':
        return TrackingEvent(
          title: 'Paket Telah Diterima',
          location: address,
          description: 'Pengiriman selesai. Terima kasih telah berbelanja di DigiStore.',
        );
      case 'Dibatalkan':
        return const TrackingEvent(
          title: 'Pesanan Dibatalkan',
          location: ShippingService.originName,
          description: 'Pesanan dibatalkan dan stok produk dikembalikan.',
        );
      default:
        return const TrackingEvent(
          title: 'Menunggu Pembayaran',
          location: ShippingService.originName,
        );
    }
  }

  Future<void> _updateStatusWithStockCheck({
    required String orderId,
    required String newStatus,
    Map<String, dynamic> extraFields = const {},
    bool onlyIfWaiting = false,
  }) async {
    final orderRef = firestore.collection('orders').doc(orderId);
    Map<String, dynamic>? emailPayload;

    await firestore.runTransaction((transaction) async {
      emailPayload = null;
      final orderSnap = await transaction.get(orderRef);
      if (!orderSnap.exists || orderSnap.data() == null) {
        throw 'Pesanan tidak ditemukan.';
      }

      final orderData = orderSnap.data()!;
      final currentStatus = orderData['status'] as String? ?? '';
      // Status dari pembayaran tidak boleh memundurkan pesanan yang sudah
      // diproses, dikirim, selesai, atau dibatalkan.
      if (onlyIfWaiting && currentStatus != _waiting) return;

      final alreadyRestored = orderData['stockRestored'] as bool? ?? false;
      final shouldRestore = newStatus == 'Dibatalkan' && !alreadyRestored;

      // Generate resi otomatis jika belum punya saat status Diproses / Dikirim
      String? generatedResi;
      final existingResi = orderData['trackingNumber'] as String?;
      if ((existingResi == null || existingResi.isEmpty) &&
          (newStatus == 'Diproses' || newStatus == 'Dikirim')) {
        final courierCode = orderData['courierCode'] as String? ??
            ShippingService.findByName(orderData['shippingMethod'] as String?).code;
        generatedResi = ShippingService.generateTrackingNumber(
          courierCode: courierCode,
          orderNumber: orderData['orderNumber']?.toString() ?? orderId,
        );
      }

      // Kumpulkan seluruh operasi baca produk sebelum melakukan write apa pun
      final stockUpdates =
          <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};
      if (shouldRestore) {
        final changesByProduct = <String, List<StockChange>>{};
        for (final raw in orderData['items'] as List<dynamic>? ?? []) {
          if (raw is! Map) continue;
          final productId = raw['productId']?.toString() ?? '';
          final qty = (raw['quantity'] as num?)?.toInt() ?? 0;
          if (productId.isEmpty || qty <= 0) continue;
          changesByProduct.putIfAbsent(productId, () => []).add(
            (variant: raw['variant']?.toString() ?? '', delta: qty),
          );
        }

        for (final entry in changesByProduct.entries) {
          final productRef = firestore.collection('products').doc(entry.key);
          final product = (await transaction.get(productRef)).data();
          if (product == null) continue;
          stockUpdates[productRef] = applyStockChanges(
            product,
            entry.value,
            // Pesanan lama tidak mengurangi stok warna saat dibuat.
            trackVariants: orderData['variantStockTracked'] == true,
          );
        }
      }

      for (final entry in stockUpdates.entries) {
        transaction.update(entry.key, {
          ...entry.value,
          'lastStockOrderId': orderId,
        });
      }

      // Poin yang dipakai kembali ke dompet pembeli bersama stoknya.
      final pointsUsed = (orderData['pointsUsed'] as num?)?.toInt() ?? 0;
      if (shouldRestore && pointsUsed > 0) {
        transaction.update(
          firestore.collection('wallets').doc(orderData['userId'] as String),
          {
            'pointsSpent': FieldValue.increment(-pointsUsed),
            'lastOrderId': orderId,
          },
        );
      }

      final statusChanged = currentStatus != newStatus;
      final event = _defaultEventForStatus(newStatus, orderData);

      transaction.update(orderRef, {
        'status': newStatus,
        ...extraFields,
        if (generatedResi != null) 'trackingNumber': generatedResi,
        if (statusChanged) 'lastLocation': event.location,
        if (statusChanged)
          'trackingHistory': FieldValue.arrayUnion([
            TrackingEvent(
              title: event.title,
              location: event.location,
              description: extraFields['cancelReason']?.toString() ?? event.description,
              timestamp: DateTime.now(),
            ).toMap(),
          ]),
        if (shouldRestore) 'stockRestored': true,
      });

      if (statusChanged) {
        emailPayload = {
          'to': orderData['customerEmail']?.toString() ?? '',
          'customerName': orderData['customerName']?.toString() ?? 'Pelanggan DigiStore',
          'orderNumber': orderData['orderNumber']?.toString() ?? orderId,
          'totalAmount': (orderData['totalAmount'] as num?)?.toInt() ?? 0,
          'shippingMethod': orderData['shippingMethod']?.toString() ?? '',
          'shippingAddress': orderData['shippingAddress']?.toString() ?? '',
          'trackingNumber': generatedResi ?? existingResi ?? '',
          'paymentMethod': extraFields['paymentMethod']?.toString() ??
              orderData['paymentMethod']?.toString(),
          'paymentUrl': orderData['paymentUrl']?.toString(),
          'cancelReason': extraFields['cancelReason']?.toString(),
        };
      }
    });

    final payload = emailPayload;
    final recipient = payload?['to']?.toString() ?? '';
    if (payload != null && recipient.isNotEmpty && emailService != null) {
      final customerName = payload['customerName'] as String;
      final orderNumber = payload['orderNumber'] as String;
      final totalAmount = payload['totalAmount'] as int;
      final shippingMethod = payload['shippingMethod'] as String;
      final shippingAddress = payload['shippingAddress'] as String;
      final trackingNumber = payload['trackingNumber'] as String;

      switch (newStatus) {
        case 'Diproses':
          // SP020 - Successful Payment
          emailService!.sendPaymentSuccess(
            to: recipient,
            customerName: customerName,
            orderNumber: orderNumber,
            totalAmount: totalAmount,
            paymentMethod: payload['paymentMethod'] as String?,
            shippingMethod: shippingMethod,
          );
          break;
        case 'Dikirim':
          // SP021 - Order Shipped
          emailService!.sendOrderShipped(
            to: recipient,
            customerName: customerName,
            orderNumber: orderNumber,
            shippingMethod: shippingMethod,
            trackingNumber: trackingNumber,
            shippingAddress: shippingAddress,
          );
          break;
        case 'Selesai':
          // SP030 - Order Completed
          emailService!.sendOrderCompleted(
            to: recipient,
            customerName: customerName,
            orderNumber: orderNumber,
            totalAmount: totalAmount,
            shippingMethod: shippingMethod,
            trackingNumber: trackingNumber,
          );
          break;
        case 'Dibatalkan':
          // SP031 - Order Cancellation
          emailService!.sendOrderCancelled(
            to: recipient,
            customerName: customerName,
            orderNumber: orderNumber,
            totalAmount: totalAmount,
            cancelReason: payload['cancelReason'] as String?,
          );
          break;
      }
    }
  }
}
