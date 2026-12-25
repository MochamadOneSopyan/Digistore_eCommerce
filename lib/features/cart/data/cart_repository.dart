import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/cart/domain/cart_item_model.dart';
import 'package:digistore/features/home/domain/product_model.dart';

final cartRepositoryProvider = Provider<CartRepository>((ref) {
  return CartRepository(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
  );
});

final cartItemsProvider = StreamProvider.autoDispose<List<CartItemModel>>((ref) {
  ref.watch(currentUidProvider);
  return ref.watch(cartRepositoryProvider).getCartItems();
});

final cartCountProvider = StreamProvider.autoDispose<int>((ref) {
  ref.watch(currentUidProvider);
  return ref.watch(cartRepositoryProvider).getCartItems().map(
        (items) => items.fold<int>(0, (total, item) => total + item.quantity),
      );
});

class CartRepository {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;

  CartRepository({
    required this.auth,
    required this.firestore,
  });

  String? get _userId => auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _cartRef {
    final uid = _userId;
    if (uid == null) return null;
    return firestore.collection('users').doc(uid).collection('cart');
  }

  Stream<List<CartItemModel>> getCartItems() {
    final cartRef = _cartRef;
    if (cartRef == null) return Stream.value([]);

    return cartRef.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => CartItemModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  Future<void> addToCart({
    required ProductModel product,
    required String variant,
    int quantity = 1,
    String? imageUrl,
    int? unitPrice,
  }) async {
    final cartRef = _cartRef;
    if (cartRef == null) throw 'Pengguna belum masuk.';

    final existingSnapshot = await cartRef
        .where('productId', isEqualTo: product.id)
        .where('variant', isEqualTo: variant)
        .limit(1)
        .get();

    final primaryImage = (imageUrl != null && imageUrl.isNotEmpty)
        ? imageUrl
        : product.getImageForVariant(variant);
    final effectiveUnitPrice = unitPrice ?? product.effectivePrice;

    if (existingSnapshot.docs.isNotEmpty) {
      final doc = existingSnapshot.docs.first;
      final currentQty = (doc.data()['quantity'] as num?)?.toInt() ?? 1;
      await doc.reference.update({
        'quantity': currentQty + quantity,
        'price': effectiveUnitPrice,
        if (primaryImage.isNotEmpty) 'imageUrl': primaryImage,
      });
    } else {
      await cartRef.add({
        'productId': product.id,
        'productName': product.name,
        'variant': variant,
        'price': effectiveUnitPrice,
        'quantity': quantity,
        'imageUrl': primaryImage,
      });
    }
  }

  Future<void> updateQuantity(String cartItemId, int newQuantity) async {
    final cartRef = _cartRef;
    if (cartRef == null) return;

    if (newQuantity <= 0) {
      await cartRef.doc(cartItemId).delete();
    } else {
      await cartRef.doc(cartItemId).update({'quantity': newQuantity});
    }
  }

  /// Menyamakan harga di keranjang dengan harga produk terbaru.
  Future<void> updatePrice(String cartItemId, int newPrice) async {
    await _cartRef?.doc(cartItemId).update({'price': newPrice});
  }

  Future<void> removeItem(String cartItemId) async {
    final cartRef = _cartRef;
    if (cartRef == null) return;
    await cartRef.doc(cartItemId).delete();
  }

  Future<void> clearCart() async {
    final cartRef = _cartRef;
    if (cartRef == null) return;

    final snapshot = await cartRef.get();
    for (var doc in snapshot.docs) {
      await doc.reference.delete();
    }
  }
}
