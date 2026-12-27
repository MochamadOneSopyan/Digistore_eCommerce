import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/cart/domain/cart_item_model.dart';
import 'package:digistore/features/checkout/data/midtrans_service.dart';
import 'package:digistore/features/checkout/data/shipping_service.dart';
import 'package:digistore/features/home/data/catalog_repository.dart';
import 'package:digistore/features/home/domain/product_model.dart';
import 'package:digistore/features/orders/data/order_repository.dart';
import 'package:digistore/features/orders/domain/order_model.dart';
import 'package:digistore/features/orders/domain/stock_calculator.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuth extends Fake implements FirebaseAuth {}

class _FakeUser extends Fake implements User {
  @override
  final String uid;
  _FakeUser(this.uid);
}

class _FakeMidtrans extends MidtransService {
  final String? status;
  final bool synced;
  final bool fails;
  _FakeMidtrans(this.status, {this.synced = false, this.fails = false});

  Map<String, Object>? requested;

  @override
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
    if (fails) throw 'offline';
    requested = {
      'orderId': orderId,
      'grossAmount': grossAmount,
      'items': items.length,
      'pointsDiscount': pointsDiscount,
    };
    return const MidtransSnapResponse(
      token: 't',
      redirectUrl: 'https://app.sandbox.midtrans.com/snap/v4/t',
    );
  }

  @override
  Future<MidtransTransactionStatus?> getTransactionStatus(String id) async {
    if (fails) throw 'offline';
    if (status == null) return null;
    return MidtransTransactionStatus(
      orderId: id,
      transactionStatus: status!,
      syncedByServer: synced,
    );
  }
}

List<Map<String, dynamic>> _colors(int black, int white) => [
  {'name': 'Hitam', 'stock': black},
  {'name': 'Putih', 'stock': white},
];

void main() {
  group('Perhitungan stok', () {
    test('dua varian dari produk yang sama sama-sama mengurangi stok', () {
      final result = applyStockChanges(
        {'stock': 10, 'colorVariants': _colors(5, 5)},
        [
          (variant: 'Hitam • 256 GB', delta: -1),
          (variant: 'Hitam • 512 GB', delta: -2),
          (variant: 'Putih • 256 GB', delta: -1),
        ],
      );
      expect(result['stock'], 6);
      expect(result['colorVariants'], _colors(2, 4));
    });

    test('menolak pembelian melebihi stok total atau stok warna', () {
      final product = {'stock': 10, 'colorVariants': _colors(1, 9)};
      expect(
        () => applyStockChanges(product, [(variant: 'Putih', delta: -11)]),
        throwsA(contains('tidak mencukupi')),
      );
      expect(
        () => applyStockChanges(product, [(variant: 'Hitam', delta: -2)]),
        throwsA(contains('warna Hitam')),
      );
    });

    test('produk tanpa stok per warna tetap bekerja', () {
      expect(applyStockChanges({'stock': 3}, [(variant: 'X', delta: -1)]), {
        'stock': 2,
      });
    });

    test('stok total baru dibagi sehingga jumlahnya cocok', () {
      final up = setTotalStock({'colorVariants': _colors(0, 4)}, 10);
      expect(up['colorVariants'], _colors(5, 5));
      final down = setTotalStock({'colorVariants': _colors(9, 1)}, 4);
      expect(down['colorVariants'], _colors(3, 1));
      expect(setTotalStock({'colorVariants': _colors(2, 2)}, 0)['colorVariants'],
          _colors(0, 0));
    });
  });

  test('harga dan ongkir sama dengan backend', () {
    final fixture =
        jsonDecode(File('test/fixtures/pricing.json').readAsStringSync())
            as Map<String, dynamic>;
    for (final c in fixture['prices'] as List) {
      final product = ProductModel.fromMap(
        c['product'] as Map<String, dynamic>,
        'p',
      );
      expect(product.getPriceForVariantLabel(c['label'] as String), c['expected'],
          reason: '$c');
    }
    for (final c in fixture['ships'] as List) {
      expect(
        ShippingService.calculateCost(
          ShippingService.findByCode(c['courier'] as String),
          targetLat: c['lat'] as double?,
          targetLng: c['lng'] as double?,
        ),
        c['expected'],
        reason: '$c',
      );
    }
  });

  test('nomor resi pesanan lama tidak berubah, format baru tetap unik', () {
    String resi(String number) => ShippingService.generateTrackingNumber(
      courierCode: 'JNE_REG',
      orderNumber: number,
    );
    expect(resi('DGS-20261226-1234'), endsWith('-261234'));
    expect(resi('DGS-20261226-7K3Q'), endsWith('-267K3Q'));
  });

  group('Status pesanan', () {
    late FakeFirebaseFirestore db;

    Future<OrderModel> seed({
      String status = 'Menunggu Pembayaran',
      bool tracked = true,
    }) async {
      db = FakeFirebaseFirestore();
      await db.doc('products/p').set({
        'stock': 7,
        'colorVariants': _colors(4, 3),
      });
      await db.doc('orders/o').set({
        'orderNumber': 'DGS-20261226-7K3Q',
        'userId': 'u',
        'status': status,
        'variantStockTracked': tracked,
        'totalAmount': 1,
        'shippingMethod': 'JNE Reguler',
        'shippingAddress': 'Jl',
        'items': [
          {'productId': 'p', 'variant': 'Hitam • 256 GB', 'quantity': 1},
          {'productId': 'p', 'variant': 'Putih • 256 GB', 'quantity': 2},
        ],
        'createdAt': Timestamp.fromDate(
          DateTime.now().subtract(const Duration(hours: 25)),
        ),
      });
      final doc = await db.doc('orders/o').get();
      return OrderModel.fromMap(doc.data()!, 'o');
    }

    OrderRepository repo(MidtransService midtrans) => OrderRepository(
      auth: _FakeAuth(),
      firestore: db,
      midtransService: midtrans,
    );
    Future<Map<String, dynamic>> read(String path) async =>
        (await db.doc(path).get()).data()!;

    test('pesanan lewat 24 jam yang sudah dibayar tidak dibatalkan', () async {
      final order = await seed();
      await repo(_FakeMidtrans('settlement')).autoCancelExpiredOrder(order);
      expect((await read('orders/o'))['status'], 'Diproses');
      expect((await read('products/p'))['stock'], 7);
    });

    test('pesanan lewat 24 jam dibiarkan jika status tidak bisa dicek',
        () async {
      final order = await seed();
      await repo(_FakeMidtrans(null)).autoCancelExpiredOrder(order);
      await repo(_FakeMidtrans(null, fails: true)).autoCancelExpiredOrder(order);
      expect((await read('orders/o'))['status'], 'Menunggu Pembayaran');
    });

    test('pesanan lewat 24 jam yang belum dibayar batal, stok kembali',
        () async {
      final order = await seed();
      final repository = repo(_FakeMidtrans('pending'));
      await repository.autoCancelExpiredOrder(order);
      await repository.autoCancelExpiredOrder(order);
      expect((await read('orders/o'))['status'], 'Dibatalkan');
      final product = await read('products/p');
      expect(product['stock'], 10);
      expect(product['colorVariants'], _colors(5, 5));
    });

    test('tautan bayar yang hilang bisa diminta ulang', () async {
      await seed();
      await db.doc('orders/o').update({
        'createdAt': Timestamp.now(),
        'pointsUsed': 10,
        'pointsDiscount': 10,
      });
      final order = OrderModel.fromMap(await read('orders/o'), 'o');
      await expectLater(
        repo(_FakeMidtrans(null, fails: true)).createPaymentLink(order),
        throwsA('offline'),
      );
      expect((await read('orders/o'))['paymentUrl'], isNull);

      final midtrans = _FakeMidtrans(null);
      final url = await repo(midtrans).createPaymentLink(order);
      expect((await read('orders/o'))['paymentUrl'], url);
      expect(midtrans.requested, {
        'orderId': 'DGS-20261226-7K3Q',
        'grossAmount': 1,
        'items': 2,
        'pointsDiscount': 10,
      });
    });

    test('tautan bayar tidak dibuat setelah lewat 24 jam', () async {
      final order = await seed();
      final midtrans = _FakeMidtrans(null);
      await expectLater(
        repo(midtrans).createPaymentLink(order),
        throwsA(contains('berakhir')),
      );
      expect(midtrans.requested, isNull);
    });

    test('poin yang dipakai kembali sekali saat pesanan batal', () async {
      await seed();
      await db.doc('orders/o').update({'pointsUsed': 10, 'pointsDiscount': 10});
      await db.doc('wallets/u').set({'playSeconds': 7200, 'pointsSpent': 10});
      final repository = repo(_FakeMidtrans(null));
      await repository.cancelOrderAndRestoreStock('o');
      await repository.updateOrderStatus(orderId: 'o', newStatus: 'Dibatalkan');
      final wallet = PointsWallet.fromMap(await read('wallets/u'));
      expect(wallet.balance, 20);
    });

    test('pembayaran gagal mengembalikan stok; pesanan lama tanpa stok warna',
        () async {
      await seed(tracked: false);
      const failed = MidtransTransactionStatus(
        orderId: 'x',
        transactionStatus: 'deny',
      );
      await repo(_FakeMidtrans(null))
          .syncMidtransStatus(orderId: 'o', status: failed);
      final product = await read('products/p');
      expect(product['stock'], 10);
      expect(product['colorVariants'], _colors(4, 3));
    });

    test('cek status tidak memundurkan pesanan yang sudah dikirim', () async {
      await seed(status: 'Dikirim');
      const paid = MidtransTransactionStatus(
        orderId: 'x',
        transactionStatus: 'settlement',
      );
      await repo(_FakeMidtrans(null))
          .syncMidtransStatus(orderId: 'o', status: paid);
      expect((await read('orders/o'))['status'], 'Dikirim');
    });

    test('pelanggan bisa membatalkan, juga saat backend mati', () async {
      await seed();
      await repo(_FakeMidtrans(null, fails: true)).cancelOrderAndRestoreStock('o');
      expect((await read('orders/o'))['status'], 'Dibatalkan');
      expect((await read('products/p'))['stock'], 10);
    });

    test('pembatalan ditolak jika ternyata sudah dibayar', () async {
      await seed();
      await expectLater(
        repo(_FakeMidtrans('settlement')).cancelOrderAndRestoreStock('o'),
        throwsA(contains('sudah dibayar')),
      );
      expect((await read('orders/o'))['status'], 'Diproses');
    });

    test('aplikasi tidak menulis ulang jika server sudah memperbarui',
        () async {
      final order = await seed();
      await repo(_FakeMidtrans('expire', synced: true))
          .autoCancelExpiredOrder(order);
      expect((await read('products/p'))['stock'], 7);
    });

    test('admin tetap bisa mengubah status secara berurutan', () async {
      await seed(status: 'Diproses');
      final repository = repo(_FakeMidtrans(null));
      for (final status in ['Dikirim', 'Selesai']) {
        await repository.updateOrderStatus(orderId: 'o', newStatus: status);
        expect((await read('orders/o'))['status'], status);
      }
      await seed(status: 'Diproses');
      await repo(_FakeMidtrans(null))
          .updateOrderStatus(orderId: 'o', newStatus: 'Dibatalkan');
      expect((await read('products/p'))['stock'], 10);
    });

    test('admin menambah dan mengatur stok', () async {
      await seed();
      final catalog = CatalogRepository(firestore: db);
      await catalog.addProductStock(productId: 'p', amount: 5);
      expect((await read('products/p'))['colorVariants'], _colors(6, 6));
      await catalog.setProductStock(productId: 'p', newStock: 0);
      expect((await read('products/p'))['stock'], 0);
    });
  });

  test('data pengguna dimuat ulang saat akun berganti', () async {
    final users = Stream<User?>.fromIterable([_FakeUser('a'), _FakeUser('b')])
        .asyncMap((u) => Future.delayed(const Duration(milliseconds: 5), () => u));
    final container = ProviderContainer(
      overrides: [authStateProvider.overrideWith((ref) => users)],
    );
    addTearDown(container.dispose);
    final seen = <String?>[];
    container.listen(currentUidProvider, (_, uid) => seen.add(uid));
    // Menunggu hasilnya, bukan jeda tetap, agar tidak gagal di mesin lambat.
    final elapsed = Stopwatch()..start();
    while (seen.length < 2 && elapsed.elapsed < const Duration(seconds: 5)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(seen, ['a', 'b']);
  });
}
