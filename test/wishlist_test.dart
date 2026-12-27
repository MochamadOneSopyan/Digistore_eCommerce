import 'package:digistore/core/database/local_database_service.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/home/data/catalog_repository.dart';
import 'package:digistore/features/home/domain/product_model.dart';
import 'package:digistore/features/profile/data/profile_repository.dart';
import 'package:digistore/features/profile/presentation/profile_screen.dart';
import 'package:digistore/features/rewards/data/points_repository.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';
import 'package:digistore/features/wishlist/presentation/wishlist_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeDatabase extends Fake implements LocalDatabaseService {
  final List<WishlistItem> items;
  final bool fails;
  _FakeDatabase(this.items, {this.fails = false});

  @override
  Future<List<WishlistItem>> getWishlistItems() async {
    if (fails) throw 'rusak';
    return List.of(items);
  }

  @override
  Future<int> deleteWishlist(String productId) async {
    items.removeWhere((item) => item.productId == productId);
    return 1;
  }
}

class _FakeCatalog extends Fake implements CatalogRepository {
  final bool offline;
  _FakeCatalog({this.offline = false});

  @override
  Future<ProductModel?> getProductById(String id) async =>
      offline ? throw 'offline' : null;
}

WishlistItem _item() => WishlistItem(
  productId: 'p',
  productName: 'iPhone 16 Pro',
  brandId: 'apple',
  price: 23499000,
  imageUrl: '',
  note: 'Tunggu gajian',
  createdAt: DateTime(2026),
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    List<WishlistItem>? items,
    bool brokenDatabase = false,
    bool offline = false,
  }) async {
    tester.view.physicalSize = const Size(360, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          userProfileProvider.overrideWith(
            (ref) => Stream.value({'name': 'Budi', 'email': 'budi@example.com'}),
          ),
          userAddressesProvider.overrideWith((ref) => Stream.value([])),
          pointsWalletProvider.overrideWith(
            (ref) => Stream.value(const PointsWallet()),
          ),
          localDatabaseServiceProvider.overrideWithValue(
            _FakeDatabase(items ?? [_item()], fails: brokenDatabase),
          ),
          catalogRepositoryProvider.overrideWithValue(
            _FakeCatalog(offline: offline),
          ),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('menu Favorit Saya di profil membuka daftar favorit', (
    tester,
  ) async {
    await pump(tester, const ProfileScreen());
    await tester.tap(find.text('Favorit Saya'));
    await settle(tester);
    expect(find.byType(WishlistScreen), findsOneWidget);
    expect(find.text('iPhone 16 Pro'), findsOneWidget);
    expect(find.text('Catatan: Tunggu gajian'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await settle(tester);
    expect(find.text('Belum Ada Perangkat Favorit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('produk yang sudah tidak dijual diberi keterangan', (
    tester,
  ) async {
    await pump(tester, const WishlistScreen());
    await tester.tap(find.text('iPhone 16 Pro'));
    await settle(tester);
    expect(find.text('iPhone 16 Pro sudah tidak dijual.'), findsOneWidget);
  });

  testWidgets('daftar tetap tampil dan ada pesan saat offline', (tester) async {
    await pump(tester, const WishlistScreen(), offline: true);
    await tester.tap(find.text('iPhone 16 Pro'));
    await settle(tester);
    expect(find.textContaining('Periksa koneksi internet'), findsOneWidget);
  });

  testWidgets('gagal membaca database tidak memutar terus', (tester) async {
    await pump(tester, const WishlistScreen(), brokenDatabase: true);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Gagal memuat favorit'), findsOneWidget);
  });
}
