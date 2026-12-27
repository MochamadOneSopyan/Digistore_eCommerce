import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/cart/domain/cart_item_model.dart';
import 'package:digistore/features/orders/data/order_repository.dart';
import 'package:digistore/features/orders/domain/order_model.dart';
import 'package:digistore/features/orders/presentation/admin_orders_screen.dart';
import 'package:digistore/features/orders/presentation/order_detail_screen.dart';
import 'package:digistore/features/orders/presentation/order_tracking_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuth extends Fake implements FirebaseAuth {}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  OrderModel orderWith(String status) => OrderModel(
    id: 'o1',
    orderNumber: 'DGS-20261226-K7MP',
    userId: 'u1',
    items: const [
      CartItemModel(
        id: 'c1',
        productId: 'p1',
        productName: 'HP',
        variant: '',
        price: 500,
        quantity: 2,
        imageUrl: '',
      ),
    ],
    shippingMethod: 'JNE',
    shippingAddress: 'Bandung',
    totalAmount: 1000,
    status: status,
  );

  Future<FakeFirebaseFirestore> pumpScreen(
    WidgetTester tester,
    String status,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final order = orderWith(status);
    final db = FakeFirebaseFirestore();
    await db.collection('orders').doc('o1').set(order.toMap());
    await db.collection('products').doc('p1').set({'stock': 3});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderRepositoryProvider.overrideWithValue(
            OrderRepository(auth: _FakeAuth(), firestore: db),
          ),
          allOrdersProvider.overrideWith((ref) => Stream.value([order])),
        ],
        child: MaterialApp(
          theme: DigiTheme.lightTheme,
          home: const AdminOrdersScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return db;
  }

  Future<FakeFirebaseFirestore> openDialog(WidgetTester tester) async {
    final db = await pumpScreen(tester, 'Diproses');
    await tester.tap(find.text('Update Resi'));
    await tester.pumpAndSettle();
    // Fokus ke kolom teks, seperti admin yang sedang mengetik.
    await tester.enterText(find.byType(TextField).at(0), 'RESI123');
    await tester.enterText(find.byType(TextField).at(2), 'Hub Bandung');
    await tester.pump();
    return db;
  }

  testWidgets('menutup dialog resi dengan Batal tidak memicu error',
      (tester) async {
    await openDialog(tester);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('menyimpan resi menutup dialog tanpa error dan menulis data',
      (tester) async {
    final db = await openDialog(tester);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final data = (await db.collection('orders').doc('o1').get()).data()!;
    expect(data['trackingNumber'], 'RESI123');
    expect(data['lastLocation'], 'Hub Bandung');
  });

  for (final status in ['Menunggu Pembayaran', 'Diproses']) {
    testWidgets('admin membatalkan pesanan berstatus $status', (tester) async {
      final db = await pumpScreen(tester, status);
      Future<Map<String, dynamic>> read(String path) async =>
          (await db.doc(path).get()).data()!;

      await tester.tap(find.text('Batalkan Pesanan'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('dikembalikan secara manual'),
        status == 'Diproses' ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Kembali'));
      await tester.pumpAndSettle();
      expect((await read('orders/o1'))['status'], status);

      await tester.tap(find.text('Batalkan Pesanan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Barang rusak');
      await tester.tap(find.text('Ya, Batalkan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final data = await read('orders/o1');
      expect(data['status'], 'Dibatalkan');
      expect(data['cancelReason'], 'Barang rusak');
      expect((await read('products/p1'))['stock'], 5);
    });
  }

  for (final (status, left, right) in [
    ('Menunggu Pembayaran', 'Batalkan Pesanan', 'Proses Pesanan'),
    ('Diproses', 'Update Resi', 'Tandai Dikirim'),
    ('Dikirim', 'Update Lokasi', 'Tandai Selesai'),
  ]) {
    testWidgets('tombol $status berukuran dan berbentuk sama', (tester) async {
      await pumpScreen(tester, status);
      final a = find.widgetWithText(OutlinedButton, left);
      final b = find.widgetWithText(ElevatedButton, right);
      expect(tester.getSize(a), tester.getSize(b));
      expect(
        tester.widget<OutlinedButton>(a).style!.shape!.resolve({}),
        tester.widget<ElevatedButton>(b).style!.shape!.resolve({}),
      );
    });
  }

  testWidgets('pesanan tanpa tautan bayar tetap punya tombol Bayar',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 900);
    addTearDown(tester.view.reset);
    final order = orderWith('Menunggu Pembayaran');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Tanpa layanan Midtrans, permintaan tautan pasti gagal.
          orderRepositoryProvider.overrideWithValue(
            OrderRepository(
              auth: _FakeAuth(),
              firestore: FakeFirebaseFirestore(),
            ),
          ),
          userOrdersProvider.overrideWith((ref) => Stream.value([order])),
        ],
        child: MaterialApp(
          theme: DigiTheme.lightTheme,
          home: const OrderTrackingScreen(),
        ),
      ),
    );
    // Gambar produk terus memutar indikator, jadi tidak ditunggu selesai.
    await tester.pump(const Duration(milliseconds: 500));
    final pay = find.widgetWithText(ElevatedButton, 'Bayar');
    await tester.tap(pay);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Pembayaran belum bisa dibuka'), findsOneWidget);
    // Tombol aktif lagi sehingga pelanggan bisa mencoba ulang.
    expect(tester.widget<ElevatedButton>(pay).onPressed, isNotNull);
  });

  testWidgets('pesanan yang sudah dikirim tidak bisa dibatalkan',
      (tester) async {
    await pumpScreen(tester, 'Dikirim');
    expect(find.text('Batalkan Pesanan'), findsNothing);
  });

  // Status terpanjang dan huruf diperbesar tidak boleh membuat header meluber.
  final waiting = orderWith('Menunggu Pembayaran');
  for (final (name, screen) in [
    ('panel admin', const AdminOrdersScreen()),
    ('lacak pesanan', const OrderTrackingScreen()),
    ('detail pesanan', OrderDetailScreen(initialOrder: waiting)),
  ]) {
    testWidgets('header $name muat di layar kecil', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      // Font uji lebih lebar dari font asli, jadi hanya header yang diperiksa.
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (_) {};
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allOrdersProvider.overrideWith((ref) => Stream.value([waiting])),
            userOrdersProvider.overrideWith((ref) => Stream.value([waiting])),
          ],
          child: MaterialApp(theme: DigiTheme.lightTheme, home: screen),
        ),
      );
      await tester.pump();
      await tester.pump();
      FlutterError.onError = oldHandler;
      final number = find.text('DGS-20261226-K7MP');
      expect(number, findsOneWidget);
      final card =
          find.ancestor(of: number, matching: find.byType(Container)).first;
      final status = find.descendant(
        of: card,
        matching: find.text('Menunggu Pembayaran'),
      );
      expect(
        tester.getRect(status).right,
        lessThanOrEqualTo(tester.getRect(card).right),
      );
    });
  }
}
