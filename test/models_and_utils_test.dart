import 'package:flutter_test/flutter_test.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/checkout/data/midtrans_service.dart';
import 'package:digistore/features/home/domain/product_model.dart';
import 'package:digistore/features/orders/domain/order_model.dart';
import 'package:digistore/features/profile/domain/address_model.dart';

void main() {
  group('CurrencyFormatterExt', () {
    test('formats numbers to Indonesian Rupiah without decimals', () {
      expect(0.toRupiah(), 'Rp 0');
      expect(25000.toRupiah(), 'Rp 25.000');
      expect(24999000.toRupiah(), 'Rp 24.999.000');
    });
  });

  group('ProductModel', () {
    test('calculates effectivePrice and discountPercentage accurately', () {
      const discounted = ProductModel(
        id: 'p1',
        name: 'iPhone 16 Pro',
        brandId: 'apple',
        category: 'Smartphone',
        price: 20000000,
        discountPrice: 18000000,
        stock: 5,
        images: ['https://example.com/1.jpg'],
        variants: ['Black'],
        description: 'Flagship',
        isFeatured: true,
      );

      expect(discounted.effectivePrice, 18000000);
      expect(discounted.discountPercentage, 10);

      const regular = ProductModel(
        id: 'p2',
        name: 'iPad Air',
        brandId: 'apple',
        category: 'Tablet',
        price: 10000000,
        stock: 3,
        images: [],
        variants: [],
        description: 'Tablet',
        isFeatured: false,
      );

      expect(regular.effectivePrice, 10000000);
      expect(regular.discountPercentage, isNull);
    });

    test('round-trips fromMap and toMap', () {
      final map = {
        'name': 'Galaxy S25',
        'brandId': 'samsung',
        'category': 'Smartphone',
        'price': 15000000,
        'discountPrice': 14000000,
        'stock': 8,
        'images': ['https://example.com/s25.jpg'],
        'variants': ['Gray', 'Black'],
        'description': 'Galaxy AI',
        'isFeatured': true,
      };

      final model = ProductModel.fromMap(map, 'doc-1');
      expect(model.id, 'doc-1');
      expect(model.name, 'Galaxy S25');
      expect(model.toMap()['price'], 15000000);
      expect(model.toMap()['variants'], ['Gray', 'Black']);
    });
  });

  group('AddressModel', () {
    test('serializes and copies address with coordinates', () {
      const address = AddressModel(
        id: 'addr-1',
        label: 'Rumah',
        recipientName: 'Budi',
        phone: '08123456789',
        fullAddress: 'Jl. Sudirman No. 1, Jakarta',
        latitude: -6.200000,
        longitude: 106.816666,
        isDefault: true,
      );

      final mapped = address.toMap();
      final restored = AddressModel.fromMap(mapped, 'addr-1');

      expect(restored.label, 'Rumah');
      expect(restored.latitude, -6.2);
      expect(restored.isDefault, isTrue);

      final updated = restored.copyWith(label: 'Kantor', isDefault: false);
      expect(updated.label, 'Kantor');
      expect(updated.isDefault, isFalse);
      expect(updated.recipientName, 'Budi');
    });
  });

  group('OrderModel', () {
    test('parses items, coordinates, paymentUrl, and stockRestored', () {
      final order = OrderModel.fromMap({
        'orderNumber': 'DGS-20261207-1234',
        'userId': 'user-1',
        'items': [
          {
            'productId': 'p1',
            'productName': 'MacBook Pro',
            'variant': 'Silver',
            'price': 29999000,
            'quantity': 1,
            'imageUrl': 'https://example.com/mbp.jpg',
          }
        ],
        'shippingMethod': 'Kurir Ekspres',
        'shippingAddress': 'Jl. Thamrin No. 10',
        'latitude': -6.193,
        'longitude': 106.823,
        'totalAmount': 30024000,
        'status': 'Menunggu Pembayaran',
        'paymentUrl': 'https://app.sandbox.midtrans.com/snap/v2/vtweb/abc',
        'stockRestored': false,
      }, 'order-doc-1');

      expect(order.id, 'order-doc-1');
      expect(order.items.length, 1);
      expect(order.items.first.productName, 'MacBook Pro');
      expect(order.latitude, -6.193);
      expect(order.paymentUrl, contains('midtrans.com'));
      expect(order.stockRestored, isFalse);
    });
  });

  group('MidtransTransactionStatus', () {
    test('maps Midtrans transaction statuses to DigiStore order statuses', () {
      expect(
        const MidtransTransactionStatus(
          orderId: 'O1',
          transactionStatus: 'settlement',
        ).toOrderStatus(),
        'Diproses',
      );
      expect(
        const MidtransTransactionStatus(
          orderId: 'O2',
          transactionStatus: 'capture',
          fraudStatus: 'accept',
        ).toOrderStatus(),
        'Diproses',
      );
      expect(
        const MidtransTransactionStatus(
          orderId: 'O3',
          transactionStatus: 'capture',
          fraudStatus: 'challenge',
        ).toOrderStatus(),
        'Menunggu Pembayaran',
      );
      expect(
        const MidtransTransactionStatus(
          orderId: 'O4',
          transactionStatus: 'pending',
        ).toOrderStatus(),
        'Menunggu Pembayaran',
      );
      for (final cancelled in ['deny', 'cancel', 'expire']) {
        expect(
          MidtransTransactionStatus(
            orderId: 'O5',
            transactionStatus: cancelled,
          ).toOrderStatus(),
          'Dibatalkan',
        );
      }
    });
  });
}
