class ProductColorVariant {
  final String name;
  final String? hex;
  final String imageUrl;
  final int stock;

  const ProductColorVariant({
    required this.name,
    this.hex,
    required this.imageUrl,
    required this.stock,
  });

  factory ProductColorVariant.fromMap(Map<String, dynamic> map) {
    return ProductColorVariant(
      name: map['name'] as String? ?? 'Default',
      hex: map['hex'] as String?,
      imageUrl: map['imageUrl'] as String? ?? '',
      stock: (map['stock'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      if (hex != null) 'hex': hex,
      'imageUrl': imageUrl,
      'stock': stock,
    };
  }
}

class ProductModel {
  final String id;
  final String name;
  final String brandId;
  final String category;
  final int price;
  final int? discountPrice;
  final int stock;
  final List<String> images;
  final List<String> variants;
  final List<ProductColorVariant> colorVariants;
  final List<String> capacities;
  final Map<String, int> capacityPriceOffsets;
  final String description;
  final bool isFeatured;

  const ProductModel({
    required this.id,
    required this.name,
    required this.brandId,
    required this.category,
    required this.price,
    this.discountPrice,
    required this.stock,
    required this.images,
    required this.variants,
    this.colorVariants = const [],
    this.capacities = const [],
    this.capacityPriceOffsets = const {},
    required this.description,
    required this.isFeatured,
  });

  int get effectivePrice => discountPrice ?? price;

  int? get discountPercentage {
    if (discountPrice != null && price > 0 && discountPrice! < price) {
      final diff = price - discountPrice!;
      return ((diff / price) * 100).round();
    }
    return null;
  }

  /// Mengembalikan daftar varian warna siap pakai.
  /// Jika dokumen Firestore belum memiliki `colorVariants`, otomatis dibuat
  /// fallback dari `variants`, `images`, dan `stock` agar produk lama tetap
  /// memiliki pilihan warna, gambar, dan stok per warna.
  List<ProductColorVariant> get resolvedColorVariants {
    if (colorVariants.isNotEmpty) return colorVariants;
    if (variants.isEmpty) return const [];

    final count = variants.length;
    final baseStock = stock ~/ count;
    final remainder = stock % count;

    return List.generate(count, (i) {
      final name = variants[i];
      final img = images.isNotEmpty ? images[i % images.length] : '';
      final variantStock = baseStock + (i < remainder ? 1 : 0);
      return ProductColorVariant(
        name: name,
        hex: guessColorHex(name),
        imageUrl: img,
        stock: variantStock,
      );
    });
  }

  ProductColorVariant? findColorVariant(String? variantName) {
    if (variantName == null) return null;
    for (final v in resolvedColorVariants) {
      if (v.name == variantName) return v;
    }
    return null;
  }

  int getStockForVariant(String? variantName) {
    final found = findColorVariant(variantName);
    return found != null ? found.stock : stock;
  }

  String getImageForVariant(String? variantName) {
    final found = findColorVariant(variantName);
    if (found != null && found.imageUrl.isNotEmpty) {
      return found.imageUrl;
    }
    return images.isNotEmpty ? images.first : '';
  }

  /// Mengembalikan daftar kapasitas penyimpanan siap pakai.
  /// Jika dokumen Firestore belum memiliki `capacities`, otomatis dibuat
  /// fallback berdasarkan kategori produk.
  List<String> get resolvedCapacities {
    if (capacities.isNotEmpty) return capacities;
    final lowerCat = category.toLowerCase();
    if (lowerCat.contains('laptop')) {
      return const ['256 GB', '512 GB', '1 TB'];
    }
    if (lowerCat.contains('tablet')) {
      return const ['128 GB', '256 GB', '512 GB'];
    }
    return const ['128 GB', '256 GB', '512 GB'];
  }

  /// Mengembalikan selisih harga per kapasitas.
  /// Jika dokumen Firestore belum memiliki `capacityPriceOffsets`, otomatis
  /// dihitung fallback berdasarkan kapasitas dasar (elemen pertama = 0).
  Map<String, int> get resolvedCapacityPriceOffsets {
    if (capacityPriceOffsets.isNotEmpty) return capacityPriceOffsets;
    final caps = resolvedCapacities;
    if (caps.isEmpty) return const {};

    final isLaptop = category.toLowerCase().contains('laptop');
    int tierPrice(String cap) {
      final normalized = cap.toUpperCase().replaceAll(' ', '');
      if (isLaptop) {
        if (normalized.contains('2TB')) return 13000000;
        if (normalized.contains('1TB')) return 7000000;
        if (normalized.contains('512GB')) return 3000000;
        if (normalized.contains('256GB')) return 0;
        return 0;
      }
      if (normalized.contains('2TB')) return 15000000;
      if (normalized.contains('1TB')) return 9000000;
      if (normalized.contains('512GB')) return 5000000;
      if (normalized.contains('256GB')) return 2000000;
      if (normalized.contains('128GB')) return 0;
      return 0;
    }

    final baseTier = tierPrice(caps.first);
    return {
      for (final cap in caps) cap: tierPrice(cap) - baseTier,
    };
  }

  int getPriceForCapacity(String? capacity) {
    final offsets = resolvedCapacityPriceOffsets;
    if (capacity != null && offsets.containsKey(capacity)) {
      return effectivePrice + offsets[capacity]!;
    }
    return effectivePrice;
  }

  /// Harga untuk label varian di keranjang, misalnya "Hitam • 256 GB".
  int getPriceForVariantLabel(String label) {
    final offsets = resolvedCapacityPriceOffsets;
    for (final part in label.split(' • ').reversed) {
      if (offsets.containsKey(part)) return effectivePrice + offsets[part]!;
    }
    return effectivePrice;
  }

  int getOriginalPriceForCapacity(String? capacity) {
    final offsets = resolvedCapacityPriceOffsets;
    if (capacity != null && offsets.containsKey(capacity)) {
      return price + offsets[capacity]!;
    }
    return price;
  }

  static String guessColorHex(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('desert')) return '#C6A387';
    if (lower.contains('starlight')) return '#E8E3D9';
    if (lower.contains('natural') && lower.contains('titanium')) return '#8F8D88';
    if (lower.contains('black') || lower.contains('hitam') || lower.contains('midnight')) {
      return '#1C1C1E';
    }
    if (lower.contains('white') || lower.contains('putih')) return '#F5F5F7';
    if (lower.contains('silver') || lower.contains('perak')) return '#D1D5DB';
    if (lower.contains('graphite') || lower.contains('space grey') || lower.contains('space gray')) {
      return '#4B5563';
    }
    if (lower.contains('gray') || lower.contains('grey') || lower.contains('abu')) {
      return '#7B7F86';
    }
    if (lower.contains('navy')) return '#1E3A5F';
    if (lower.contains('blue') || lower.contains('biru')) return '#3B82F6';
    if (lower.contains('purple') || lower.contains('violet') || lower.contains('ungu')) {
      return '#7C6A9F';
    }
    if (lower.contains('pink') || lower.contains('rose')) return '#F4A7B9';
    if (lower.contains('yellow') || lower.contains('kuning')) return '#E5C66B';
    if (lower.contains('gold') || lower.contains('emas')) return '#D4AF37';
    if (lower.contains('green') || lower.contains('hijau')) return '#4B7F52';
    if (lower.contains('red') || lower.contains('merah')) return '#DC2626';
    return '#9CA3AF';
  }

  factory ProductModel.fromMap(Map<String, dynamic> map, String docId) {
    final rawColorVariants = map['colorVariants'] as List<dynamic>?;
    final parsedColorVariants = rawColorVariants
            ?.whereType<Map<String, dynamic>>()
            .map(ProductColorVariant.fromMap)
            .toList() ??
        const <ProductColorVariant>[];

    final parsedCapacities = (map['capacities'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];

    final rawOffsets = map['capacityPriceOffsets'] as Map<String, dynamic>?;
    final parsedOffsets = rawOffsets?.map(
          (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
        ) ??
        const <String, int>{};

    return ProductModel(
      id: docId,
      name: map['name'] as String? ?? '',
      brandId: map['brandId'] as String? ?? '',
      category: map['category'] as String? ?? 'Smartphone',
      price: (map['price'] as num?)?.toInt() ?? 0,
      discountPrice: (map['discountPrice'] as num?)?.toInt(),
      stock: (map['stock'] as num?)?.toInt() ?? 0,
      images: (map['images'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      variants: (map['variants'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      colorVariants: parsedColorVariants,
      capacities: parsedCapacities,
      capacityPriceOffsets: parsedOffsets,
      description: map['description'] as String? ?? '',
      isFeatured: map['isFeatured'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'brandId': brandId,
      'category': category,
      'price': price,
      'discountPrice': discountPrice,
      'stock': stock,
      'images': images,
      'variants': variants,
      if (colorVariants.isNotEmpty)
        'colorVariants': colorVariants.map((e) => e.toMap()).toList(),
      if (capacities.isNotEmpty) 'capacities': capacities,
      if (capacityPriceOffsets.isNotEmpty)
        'capacityPriceOffsets': capacityPriceOffsets,
      'description': description,
      'isFeatured': isFeatured,
    };
  }
}
