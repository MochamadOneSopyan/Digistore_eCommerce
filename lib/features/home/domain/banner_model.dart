class BannerModel {
  final String id;
  final String title;
  final String imageUrl;
  final String targetBrandId;
  final bool isActive;
  final int orderIndex;

  const BannerModel({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.targetBrandId,
    required this.isActive,
    required this.orderIndex,
  });

  factory BannerModel.fromMap(Map<String, dynamic> map, String docId) {
    return BannerModel(
      id: docId,
      title: map['title'] as String? ?? '',
      imageUrl: map['imageUrl'] as String? ?? '',
      targetBrandId: map['targetBrandId'] as String? ?? '',
      isActive: map['isActive'] as bool? ?? true,
      orderIndex: (map['orderIndex'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'imageUrl': imageUrl,
      'targetBrandId': targetBrandId,
      'isActive': isActive,
      'orderIndex': orderIndex,
    };
  }
}
