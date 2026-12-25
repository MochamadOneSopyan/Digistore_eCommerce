import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/features/home/domain/banner_model.dart';
import 'package:digistore/features/home/domain/brand_model.dart';
import 'package:digistore/features/home/domain/product_model.dart';
import 'package:digistore/features/orders/domain/stock_calculator.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepository(firestore: FirebaseFirestore.instance);
});

final bannersProvider = StreamProvider<List<BannerModel>>((ref) {
  return ref.watch(catalogRepositoryProvider).getBanners();
});

final brandsProvider = StreamProvider<List<BrandModel>>((ref) {
  return ref.watch(catalogRepositoryProvider).getBrands();
});

final featuredProductsProvider = StreamProvider<List<ProductModel>>((ref) {
  return ref.watch(catalogRepositoryProvider).getFeaturedProducts();
});

final productsProvider = StreamProvider.autoDispose.family<List<ProductModel>, ProductFilter>((ref, filter) {
  return ref.watch(catalogRepositoryProvider).getProducts(filter);
});

class ProductFilter {
  final String? brandId;
  final String? category;
  final String? searchQuery;

  const ProductFilter({
    this.brandId,
    this.category,
    this.searchQuery,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductFilter &&
          runtimeType == other.runtimeType &&
          brandId == other.brandId &&
          category == other.category &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => brandId.hashCode ^ category.hashCode ^ searchQuery.hashCode;
}

class CatalogRepository {
  final FirebaseFirestore firestore;

  CatalogRepository({required this.firestore});

  Stream<List<BannerModel>> getBanners() {
    return firestore
        .collection('banners')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => BannerModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      return list;
    });
  }

  Stream<List<BrandModel>> getBrands() {
    return firestore
        .collection('brands')
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => BrandModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      return list;
    });
  }

  Stream<List<ProductModel>> getFeaturedProducts() {
    return firestore
        .collection('products')
        .where('isFeatured', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  Stream<List<ProductModel>> getProducts(ProductFilter filter) {
    Query query = firestore.collection('products');

    if (filter.brandId != null && filter.brandId!.isNotEmpty) {
      query = query.where('brandId', isEqualTo: filter.brandId);
    }

    if (filter.category != null && filter.category!.isNotEmpty && filter.category != 'Semua') {
      query = query.where('category', isEqualTo: filter.category);
    }

    return query.snapshots().map((snapshot) {
      var products = snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();

      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final queryLower = filter.searchQuery!.trim().toLowerCase();
        products = products.where((p) {
          return p.name.toLowerCase().contains(queryLower) ||
              p.category.toLowerCase().contains(queryLower) ||
              p.description.toLowerCase().contains(queryLower);
        }).toList();
      }

      return products;
    });
  }

  Future<ProductModel?> getProductById(String id) async {
    final doc = await firestore.collection('products').doc(id).get();
    if (doc.exists && doc.data() != null) {
      return ProductModel.fromMap(doc.data()!, doc.id);
    }
    return null;
  }

  /// Menambah stok produk secara atomik (khusus admin).
  Future<void> addProductStock({
    required String productId,
    required int amount,
  }) async {
    if (amount <= 0) {
      throw 'Jumlah stok yang ditambahkan harus lebih dari 0.';
    }
    await _changeTotalStock(productId, (current) => current + amount);
  }

  /// Mengatur ulang jumlah stok produk ke angka tertentu (khusus admin).
  Future<void> setProductStock({
    required String productId,
    required int newStock,
  }) async {
    final safeStock = newStock < 0 ? 0 : newStock;
    await _changeTotalStock(productId, (_) => safeStock);
  }

  Future<void> _changeTotalStock(
    String productId,
    int Function(int current) newTotal,
  ) {
    final productRef = firestore.collection('products').doc(productId);
    return firestore.runTransaction((transaction) async {
      final data = (await transaction.get(productRef)).data();
      if (data == null) throw 'Produk tidak ditemukan.';
      final current = (data['stock'] as num?)?.toInt() ?? 0;
      transaction.update(productRef, setTotalStock(data, newTotal(current)));
    });
  }
}
