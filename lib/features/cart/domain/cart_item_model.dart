class CartItemModel {
  final String id;
  final String productId;
  final String productName;
  final String variant;
  final int price;
  final int quantity;
  final String imageUrl;

  const CartItemModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.variant,
    required this.price,
    required this.quantity,
    required this.imageUrl,
  });

  int get totalPrice => price * quantity;

  factory CartItemModel.fromMap(Map<String, dynamic> map, String docId) {
    final rawImg = map['imageUrl'] as String? ?? '';
    final validImg = (rawImg.isNotEmpty && rawImg.startsWith('http'))
        ? rawImg
        : 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=500';

    return CartItemModel(
      id: docId,
      productId: map['productId'] as String? ?? '',
      productName: map['productName'] as String? ?? '',
      variant: map['variant'] as String? ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      imageUrl: validImg,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'productName': productName,
      'variant': variant,
      'price': price,
      'quantity': quantity,
      'imageUrl': imageUrl,
    };
  }

  CartItemModel copyWith({
    String? id,
    String? productId,
    String? productName,
    String? variant,
    int? price,
    int? quantity,
    String? imageUrl,
  }) {
    return CartItemModel(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      variant: variant ?? this.variant,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}
