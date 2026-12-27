import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:digistore/core/config/midtrans_config.dart';
import 'package:digistore/features/cart/domain/cart_item_model.dart';

final midtransServiceProvider = Provider<MidtransService>((ref) {
  return MidtransService();
});

class MidtransSnapResponse {
  final String token;
  final String redirectUrl;

  const MidtransSnapResponse({
    required this.token,
    required this.redirectUrl,
  });
}

class MidtransTransactionStatus {
  final String orderId;
  final String transactionStatus;
  final String? paymentType;
  final String? fraudStatus;
  final String? statusMessage;

  /// True jika server sudah memperbarui pesanan di Firestore.
  final bool syncedByServer;

  const MidtransTransactionStatus({
    required this.orderId,
    required this.transactionStatus,
    this.paymentType,
    this.fraudStatus,
    this.statusMessage,
    this.syncedByServer = false,
  });

  /// Memetakan status Midtrans ke status pesanan di DigiStore.
  String toOrderStatus() {
    switch (transactionStatus) {
      case 'capture':
        if (fraudStatus == 'challenge') return 'Menunggu Pembayaran';
        return 'Diproses';
      case 'settlement':
        return 'Diproses';
      case 'pending':
        return 'Menunggu Pembayaran';
      case 'deny':
      case 'cancel':
      case 'expire':
        return 'Dibatalkan';
      default:
        return 'Menunggu Pembayaran';
    }
  }
}

class MidtransService {
  /// Membuat transaksi Snap Midtrans melalui backend Vercel
  /// sehingga MIDTRANS_SERVER_KEY tidak pernah disimpan di aplikasi client.
  Future<MidtransSnapResponse> createSnapTransaction({
    required String orderId,
    required int grossAmount,
    required List<CartItemModel> items,
    required int shippingCost,
    required String shippingMethod,
    required String customerName,
    required String customerEmail,
    required String customerAddress,
    int pointsDiscount = 0,
  }) async {
    if (!MidtransConfig.isConfigured) {
      throw 'URL backend Midtrans belum dikonfigurasi.';
    }

    final payload = {
      'orderId': orderId,
      'grossAmount': grossAmount,
      'items': items
          .map((item) => {
                'id': item.productId,
                'price': item.price,
                'quantity': item.quantity,
                'name': item.productName.length > 50
                    ? item.productName.substring(0, 50)
                    : item.productName,
              })
          .toList(),
      'shippingCost': shippingCost,
      'shippingMethod': shippingMethod,
      'customerName':
          customerName.isNotEmpty ? customerName : 'Pelanggan DigiStore',
      'customerEmail':
          customerEmail.isNotEmpty ? customerEmail : 'customer@digistore.app',
      'customerAddress': customerAddress,
      if (pointsDiscount > 0) 'pointsDiscount': pointsDiscount,
    };

    final response = await http.post(
      Uri.parse(MidtransConfig.createTransactionUrl),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final token = body['token'] as String? ?? '';
      final redirectUrl = body['redirect_url'] as String? ?? '';
      if (token.isEmpty || redirectUrl.isEmpty) {
        throw 'Respons backend Midtrans tidak lengkap.';
      }
      return MidtransSnapResponse(token: token, redirectUrl: redirectUrl);
    }

    final errorMessages = (body['error_messages'] as List<dynamic>?)?.join(', ') ??
        body['error'] as String?;
    throw errorMessages ??
        'Gagal membuat transaksi Midtrans (HTTP ${response.statusCode}).';
  }

  /// Mengecek status pembayaran transaksi melalui backend Vercel.
  Future<MidtransTransactionStatus?> getTransactionStatus(String orderId) async {
    if (!MidtransConfig.isConfigured) return null;

    final response = await http.get(
      Uri.parse(MidtransConfig.statusApiUrl(orderId)),
      headers: {
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 404) {
      return MidtransTransactionStatus(
        orderId: orderId,
        transactionStatus: 'pending',
        statusMessage: 'Menunggu pemilihan metode pembayaran.',
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return MidtransTransactionStatus(
        orderId: body['order_id'] as String? ?? orderId,
        transactionStatus: body['transaction_status'] as String? ?? 'pending',
        paymentType: body['payment_type'] as String?,
        fraudStatus: body['fraud_status'] as String?,
        statusMessage: body['status_message'] as String?,
        syncedByServer: body['synced'] == true,
      );
    }

    return null;
  }
}
