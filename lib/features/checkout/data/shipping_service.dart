import 'dart:math';

class ShippingOption {
  final String code;
  final String prefix;
  final String name;
  final String subtitle;
  final String eta;
  final int baseCost;
  final int perKmCost;
  final int maxCost;
  final bool isPickup;

  const ShippingOption({
    required this.code,
    required this.prefix,
    required this.name,
    required this.subtitle,
    required this.eta,
    required this.baseCost,
    required this.perKmCost,
    required this.maxCost,
    this.isPickup = false,
  });
}

class ShippingService {
  /// Lokasi pusat gudang DigiStore (Jakarta Pusat)
  static const double originLat = -6.175392;
  static const double originLng = 106.827153;
  static const String originName = 'Gudang DigiStore Pusat, Jakarta';

  static const List<ShippingOption> options = [
    ShippingOption(
      code: 'JNE_REG',
      prefix: 'JNE',
      name: 'JNE Reguler',
      subtitle: 'Layanan reguler ke seluruh Indonesia',
      eta: '2–3 hari',
      baseCost: 12000,
      perKmCost: 500,
      maxCost: 85000,
    ),
    ShippingOption(
      code: 'JNE_YES',
      prefix: 'JNEY',
      name: 'JNE YES',
      subtitle: 'Yakin Esok Sampai (Prioritas)',
      eta: '1 hari',
      baseCost: 22000,
      perKmCost: 800,
      maxCost: 130000,
    ),
    ShippingOption(
      code: 'JNT_EXP',
      prefix: 'JNT',
      name: 'J&T Express',
      subtitle: 'Pengiriman cepat & update resi otomatis',
      eta: '2–3 hari',
      baseCost: 13000,
      perKmCost: 500,
      maxCost: 85000,
    ),
    ShippingOption(
      code: 'SCP_REG',
      prefix: 'SCP',
      name: 'SiCepat REG',
      subtitle: 'Hemat & aman bergaransi resmi',
      eta: '2–3 hari',
      baseCost: 11000,
      perKmCost: 450,
      maxCost: 80000,
    ),
    ShippingOption(
      code: 'SAME_DAY',
      prefix: 'EXP',
      name: 'Kurir Ekspres (Same Day)',
      subtitle: 'Pengiriman instan hari yang sama',
      eta: 'Hari ini',
      baseCost: 20000,
      perKmCost: 1000,
      maxCost: 150000,
    ),
    ShippingOption(
      code: 'PICKUP',
      prefix: 'PKP',
      name: 'Ambil di Gerai Resmi DigiStore',
      subtitle: 'Pengambilan langsung tanpa biaya ongkir',
      eta: 'Siap diambil',
      baseCost: 0,
      perKmCost: 0,
      maxCost: 0,
      isPickup: true,
    ),
  ];

  static ShippingOption findByCode(String? code) {
    if (code == null) return options.first;
    return options.firstWhere(
      (o) => o.code == code,
      orElse: () => options.first,
    );
  }

  static ShippingOption findByName(String? name) {
    if (name == null) return options.first;
    return options.firstWhere(
      (o) => o.name == name,
      orElse: () => options.first,
    );
  }

  /// Menghitung jarak garis lurus (km) menggunakan rumus Haversine.
  static double calculateDistanceKm({
    required double targetLat,
    required double targetLng,
  }) {
    const double earthRadiusKm = 6371.0;
    final dLat = _degToRad(targetLat - originLat);
    final dLng = _degToRad(targetLng - originLng);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(originLat)) *
            cos(_degToRad(targetLat)) *
            sin(dLng / 2) *
            sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (pi / 180.0);

  /// Menghitung biaya ongkir (dibulatkan ke kelipatan Rp 1.000).
  static int calculateCost(
    ShippingOption option, {
    double? targetLat,
    double? targetLng,
  }) {
    if (option.isPickup) return 0;
    if (targetLat == null || targetLng == null) {
      return option.baseCost;
    }

    final km = calculateDistanceKm(targetLat: targetLat, targetLng: targetLng);
    final raw = option.baseCost + (km * option.perKmCost).round();
    final rounded = ((raw + 500) ~/ 1000) * 1000;
    return rounded.clamp(option.baseCost, option.maxCost);
  }

  /// Membuat nomor resi unik berdasarkan kode kurir & nomor pesanan.
  static String generateTrackingNumber({
    required String courierCode,
    required String orderNumber,
  }) {
    final option = findByCode(courierCode);
    final digits = orderNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final suffix = digits.length >= 6
        ? digits.substring(digits.length - 6)
        : (100000 + Random().nextInt(899999)).toString();
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${option.prefix}-$y$m$d-$suffix';
  }
}
