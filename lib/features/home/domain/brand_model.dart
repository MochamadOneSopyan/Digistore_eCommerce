class BrandModel {
  final String id;
  final String name;
  final String logoUrl;
  final int orderIndex;

  const BrandModel({
    required this.id,
    required this.name,
    required this.logoUrl,
    required this.orderIndex,
  });

  factory BrandModel.fromMap(Map<String, dynamic> map, String docId) {
    return BrandModel(
      id: docId,
      name: map['name'] as String? ?? '',
      logoUrl: map['logoUrl'] as String? ?? '',
      orderIndex: (map['orderIndex'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'logoUrl': logoUrl,
      'orderIndex': orderIndex,
    };
  }
}
