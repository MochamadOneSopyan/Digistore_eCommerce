import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digistore/features/cart/domain/cart_item_model.dart';

class TrackingEvent {
  final String title;
  final String location;
  final String description;
  final DateTime? timestamp;

  const TrackingEvent({
    required this.title,
    required this.location,
    this.description = '',
    this.timestamp,
  });

  factory TrackingEvent.fromMap(Map<String, dynamic> map) {
    DateTime? ts;
    final rawTs = map['timestamp'];
    if (rawTs is Timestamp) {
      ts = rawTs.toDate();
    } else if (rawTs is String) {
      ts = DateTime.tryParse(rawTs);
    }

    return TrackingEvent(
      title: map['title'] as String? ?? '',
      location: map['location'] as String? ?? '',
      description: map['description'] as String? ?? '',
      timestamp: ts,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'location': location,
      if (description.isNotEmpty) 'description': description,
      'timestamp': timestamp != null
          ? Timestamp.fromDate(timestamp!)
          : Timestamp.now(),
    };
  }
}

class OrderModel {
  final String id;
  final String orderNumber;
  final String userId;
  final String? customerName;
  final String? customerEmail;
  final List<CartItemModel> items;
  final String shippingMethod;
  final String? courierCode;
  final int shippingCost;
  final String? trackingNumber;
  final String? lastLocation;
  final List<TrackingEvent> trackingHistory;
  final String shippingAddress;
  final double? latitude;
  final double? longitude;
  final int totalAmount;

  /// Poin game yang dipakai dan nilai potongannya dalam rupiah.
  final int pointsUsed;
  final int pointsDiscount;
  final String status;
  final String? paymentUrl;
  final String? paymentMethod;
  final String? midtransTransactionStatus;
  final bool stockRestored;
  final String? cancelReason;
  final DateTime? createdAt;

  static const Duration paymentTimeout = Duration(hours: 24);

  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.userId,
    this.customerName,
    this.customerEmail,
    required this.items,
    required this.shippingMethod,
    this.courierCode,
    this.shippingCost = 0,
    this.trackingNumber,
    this.lastLocation,
    this.trackingHistory = const [],
    required this.shippingAddress,
    this.latitude,
    this.longitude,
    required this.totalAmount,
    this.pointsUsed = 0,
    this.pointsDiscount = 0,
    required this.status,
    this.paymentUrl,
    this.paymentMethod,
    this.midtransTransactionStatus,
    this.stockRestored = false,
    this.cancelReason,
    this.createdAt,
  });

  DateTime? get paymentDeadline => createdAt?.add(paymentTimeout);

  bool isPaymentExpired({DateTime? now}) {
    if (status != 'Menunggu Pembayaran') return false;
    final deadline = paymentDeadline;
    if (deadline == null) return false;
    return (now ?? DateTime.now()).isAfter(deadline);
  }

  Duration? remainingPaymentTime({DateTime? now}) {
    if (status != 'Menunggu Pembayaran') return null;
    final deadline = paymentDeadline;
    if (deadline == null) return null;
    final diff = deadline.difference(now ?? DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Mencocokkan kata kunci pencarian terhadap nomor pesanan, nomor resi,
  /// nama kurir, atau nama produk di dalam pesanan.
  bool matchesQuery(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (orderNumber.toLowerCase().contains(q)) return true;
    if ((trackingNumber ?? '').toLowerCase().contains(q)) return true;
    if (shippingMethod.toLowerCase().contains(q)) return true;
    if ((lastLocation ?? '').toLowerCase().contains(q)) return true;
    return items.any((item) => item.productName.toLowerCase().contains(q));
  }

  factory OrderModel.fromMap(Map<String, dynamic> map, String docId) {
    final rawItems = map['items'] as List<dynamic>? ?? [];
    final itemsList = rawItems.map((e) {
      if (e is Map) {
        final stringKeyMap = e.map((key, value) => MapEntry(key.toString(), value));
        return CartItemModel.fromMap(stringKeyMap, '');
      }
      return const CartItemModel(
        id: '',
        productId: '',
        productName: '',
        variant: '',
        price: 0,
        quantity: 1,
        imageUrl: 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=500',
      );
    }).toList();

    final rawHistory = map['trackingHistory'] as List<dynamic>? ?? [];
    final historyList = rawHistory
        .whereType<Map>()
        .map((e) => TrackingEvent.fromMap(
              e.map((key, value) => MapEntry(key.toString(), value)),
            ))
        .toList();

    DateTime? created;
    if (map['createdAt'] is Timestamp) {
      created = (map['createdAt'] as Timestamp).toDate();
    }

    return OrderModel(
      id: docId,
      orderNumber: map['orderNumber'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      customerName: map['customerName'] as String?,
      customerEmail: map['customerEmail'] as String?,
      items: itemsList,
      shippingMethod: map['shippingMethod'] as String? ?? 'Kurir Ekspres',
      courierCode: map['courierCode'] as String?,
      shippingCost: (map['shippingCost'] as num?)?.toInt() ?? 0,
      trackingNumber: map['trackingNumber'] as String?,
      lastLocation: map['lastLocation'] as String?,
      trackingHistory: historyList,
      shippingAddress: map['shippingAddress'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      totalAmount: (map['totalAmount'] as num?)?.toInt() ?? 0,
      pointsUsed: (map['pointsUsed'] as num?)?.toInt() ?? 0,
      pointsDiscount: (map['pointsDiscount'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'Menunggu Pembayaran',
      paymentUrl: map['paymentUrl'] as String?,
      paymentMethod: map['paymentMethod'] as String?,
      midtransTransactionStatus: map['midtransTransactionStatus'] as String?,
      stockRestored: map['stockRestored'] as bool? ?? false,
      cancelReason: map['cancelReason'] as String?,
      createdAt: created,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'orderNumber': orderNumber,
      'userId': userId,
      if (customerName != null) 'customerName': customerName,
      if (customerEmail != null) 'customerEmail': customerEmail,
      'items': items.map((e) => e.toMap()).toList(),
      'shippingMethod': shippingMethod,
      if (courierCode != null) 'courierCode': courierCode,
      'shippingCost': shippingCost,
      if (trackingNumber != null) 'trackingNumber': trackingNumber,
      if (lastLocation != null) 'lastLocation': lastLocation,
      if (trackingHistory.isNotEmpty)
        'trackingHistory': trackingHistory.map((e) => e.toMap()).toList(),
      'shippingAddress': shippingAddress,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'totalAmount': totalAmount,
      if (pointsUsed > 0) 'pointsUsed': pointsUsed,
      if (pointsDiscount > 0) 'pointsDiscount': pointsDiscount,
      'status': status,
      if (paymentUrl != null) 'paymentUrl': paymentUrl,
      if (paymentMethod != null) 'paymentMethod': paymentMethod,
      if (midtransTransactionStatus != null)
        'midtransTransactionStatus': midtransTransactionStatus,
      'stockRestored': stockRestored,
      if (cancelReason != null) 'cancelReason': cancelReason,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }
}
