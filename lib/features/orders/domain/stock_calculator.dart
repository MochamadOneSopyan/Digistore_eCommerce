import 'dart:math';

/// Perubahan stok untuk satu baris pesanan. Negatif berarti stok berkurang.
typedef StockChange = ({String variant, int delta});

/// Nama warna dari label varian seperti "Black Titanium • 256 GB".
String colorOfVariant(String variant) => variant.split(' • ').first;

/// Menghitung isi baru field `stock` dan `colorVariants` sebuah produk.
///
/// Semua baris untuk produk yang sama harus diproses dalam satu panggilan,
/// supaya dua varian dari produk yang sama tidak saling menimpa.
Map<String, dynamic> applyStockChanges(
  Map<String, dynamic> product,
  Iterable<StockChange> changes, {
  String productName = 'produk',
  bool trackVariants = true,
}) {
  final currentStock = (product['stock'] as num?)?.toInt() ?? 0;
  final newStock = changes.fold(currentStock, (sum, c) => sum + c.delta);
  if (newStock < 0) {
    throw 'Stok $productName tidak mencukupi (Tersisa: $currentStock).';
  }

  final update = <String, dynamic>{'stock': newStock};
  final rawVariants = product['colorVariants'];
  if (!trackVariants || rawVariants is! List || rawVariants.isEmpty) {
    return update;
  }

  update['colorVariants'] = rawVariants.map((raw) {
    if (raw is! Map) return raw;
    final variant = Map<String, dynamic>.from(raw);
    final delta = changes
        .where((c) => colorOfVariant(c.variant) == variant['name'])
        .fold(0, (sum, c) => sum + c.delta);
    if (delta == 0) return variant;

    final current = (variant['stock'] as num?)?.toInt() ?? 0;
    if (delta < 0 && current + delta < 0) {
      throw 'Stok $productName warna ${variant['name']} tidak mencukupi '
          '(Tersisa: $current).';
    }
    return variant..['stock'] = current + delta;
  }).toList();
  return update;
}

/// Menetapkan stok total baru dan membagikan selisihnya ke stok per warna:
/// penambahan ke warna yang paling sedikit, pengurangan dari yang terbanyak.
Map<String, dynamic> setTotalStock(Map<String, dynamic> product, int newTotal) {
  final update = <String, dynamic>{'stock': newTotal};
  final rawVariants = product['colorVariants'];
  if (rawVariants is! List ||
      rawVariants.isEmpty ||
      rawVariants.any((v) => v is! Map)) {
    return update;
  }

  final variants = [
    for (final v in rawVariants) Map<String, dynamic>.from(v as Map),
  ];
  final stocks = <int>[
    for (final v in variants)
      max((v['stock'] as num?)?.toInt() ?? 0, 0),
  ];

  int diff = newTotal - stocks.fold<int>(0, (sum, s) => sum + s);
  while (diff != 0) {
    var target = 0;
    for (var i = 1; i < stocks.length; i++) {
      final better = diff > 0
          ? stocks[i] < stocks[target]
          : stocks[i] > stocks[target];
      if (better) target = i;
    }
    stocks[target] += diff.sign;
    diff -= diff.sign;
  }

  for (var i = 0; i < variants.length; i++) {
    variants[i]['stock'] = stocks[i];
  }
  update['colorVariants'] = variants;
  return update;
}
