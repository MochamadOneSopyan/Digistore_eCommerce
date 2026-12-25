import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:digistore/core/config/midtrans_config.dart';

final emailServiceProvider = Provider<EmailService>((ref) => EmailService());

class EmailService {
  String get _endpoint => '${MidtransConfig.backendBaseUrl}/api/send-email';

  /// Mengirim email template melalui backend Vercel.
  /// Bersifat non-blocking/safe: kegagalan jaringan tidak akan menggagalkan
  /// alur transaksi, autentikasi, atau update pesanan.
  Future<void> sendTemplate({
    required String template,
    required String to,
    Map<String, dynamic> data = const {},
  }) async {
    final cleanEmail = to.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return;

    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              if (idToken != null) 'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'template': template,
              'to': cleanEmail,
              'data': data,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('EmailService ($template) failed: $e');
    }
  }

  /// SP017 - Email successful registration
  Future<void> sendRegistrationSuccess({
    required String to,
    required String name,
  }) =>
      sendTemplate(
        template: 'SP017',
        to: to,
        data: {'name': name, 'email': to},
      );

  /// SP026 - Reset password notification
  Future<void> sendPasswordResetNotice({
    required String to,
    String name = 'Pelanggan DigiStore',
  }) =>
      sendTemplate(
        template: 'SP026',
        to: to,
        data: {'name': name, 'email': to},
      );

  /// SP019 - Awaiting Payment
  Future<void> sendAwaitingPayment({
    required String to,
    required String customerName,
    required String orderNumber,
    required int totalAmount,
    required String shippingMethod,
    String? paymentUrl,
    String? deadline,
  }) =>
      sendTemplate(
        template: 'SP019',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'totalAmount': totalAmount,
          'shippingMethod': shippingMethod,
          if (paymentUrl != null) 'paymentUrl': paymentUrl,
          if (deadline != null) 'deadline': deadline,
        },
      );

  /// SP020 - Successful Payment
  Future<void> sendPaymentSuccess({
    required String to,
    required String customerName,
    required String orderNumber,
    required int totalAmount,
    String? paymentMethod,
    String? shippingMethod,
  }) =>
      sendTemplate(
        template: 'SP020',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'totalAmount': totalAmount,
          if (paymentMethod != null) 'paymentMethod': paymentMethod,
          if (shippingMethod != null) 'shippingMethod': shippingMethod,
        },
      );

  /// SP021 - Order Shipped
  Future<void> sendOrderShipped({
    required String to,
    required String customerName,
    required String orderNumber,
    required String shippingMethod,
    required String trackingNumber,
    required String shippingAddress,
  }) =>
      sendTemplate(
        template: 'SP021',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'shippingMethod': shippingMethod,
          'trackingNumber': trackingNumber,
          'shippingAddress': shippingAddress,
        },
      );

  /// SP030 - Order Completed
  Future<void> sendOrderCompleted({
    required String to,
    required String customerName,
    required String orderNumber,
    required int totalAmount,
    String? shippingMethod,
    String? trackingNumber,
  }) =>
      sendTemplate(
        template: 'SP030',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'totalAmount': totalAmount,
          if (shippingMethod != null) 'shippingMethod': shippingMethod,
          if (trackingNumber != null) 'trackingNumber': trackingNumber,
        },
      );

  /// SP031 - Order Cancellation
  Future<void> sendOrderCancelled({
    required String to,
    required String customerName,
    required String orderNumber,
    required int totalAmount,
    String? cancelReason,
  }) =>
      sendTemplate(
        template: 'SP031',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'totalAmount': totalAmount,
          if (cancelReason != null) 'cancelReason': cancelReason,
        },
      );

  /// SP034 - Virtual Account Notification
  Future<void> sendVirtualAccountNotification({
    required String to,
    required String customerName,
    required String orderNumber,
    required int totalAmount,
    String? paymentMethod,
    String? bank,
    String? vaNumber,
    String? paymentUrl,
    String? deadline,
  }) =>
      sendTemplate(
        template: 'SP034',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'totalAmount': totalAmount,
          if (paymentMethod != null) 'paymentMethod': paymentMethod,
          if (bank != null) 'bank': bank,
          if (vaNumber != null) 'vaNumber': vaNumber,
          if (paymentUrl != null) 'paymentUrl': paymentUrl,
          if (deadline != null) 'deadline': deadline,
        },
      );

  /// SP036 - Awaiting Payment guest user
  Future<void> sendGuestAwaitingPayment({
    required String to,
    required String customerName,
    required String orderNumber,
    required int totalAmount,
    required String shippingMethod,
    String? paymentUrl,
    String? deadline,
  }) =>
      sendTemplate(
        template: 'SP036',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'totalAmount': totalAmount,
          'shippingMethod': shippingMethod,
          if (paymentUrl != null) 'paymentUrl': paymentUrl,
          if (deadline != null) 'deadline': deadline,
        },
      );

  /// SP025 - Track Order for Guest Checkout
  Future<void> sendGuestTrackOrder({
    required String to,
    required String customerName,
    required String orderNumber,
    required String shippingMethod,
    String? trackingNumber,
    String? status,
    String? trackUrl,
  }) =>
      sendTemplate(
        template: 'SP025',
        to: to,
        data: {
          'customerName': customerName,
          'orderNumber': orderNumber,
          'shippingMethod': shippingMethod,
          if (trackingNumber != null) 'trackingNumber': trackingNumber,
          if (status != null) 'status': status,
          if (trackUrl != null) 'trackUrl': trackUrl,
        },
      );
}
