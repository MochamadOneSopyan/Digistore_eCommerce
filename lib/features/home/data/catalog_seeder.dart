import 'package:cloud_firestore/cloud_firestore.dart';

class CatalogSeeder {
  static Future<void> seedIfEmpty() async {
    final firestore = FirebaseFirestore.instance;

    final brandsSnapshot = await firestore.collection('brands').limit(1).get();
    if (brandsSnapshot.docs.isNotEmpty) return; // Already seeded

    // 1. Seed Brands
    final brandApple = firestore.collection('brands').doc('apple');
    final brandSamsung = firestore.collection('brands').doc('samsung');
    final brandXiaomi = firestore.collection('brands').doc('xiaomi');

    await brandApple.set({
      'name': 'Apple',
      'logoUrl': 'https://images.unsplash.com/photo-1611186871348-b1ce696e52c9?w=300',
      'orderIndex': 1,
    });

    await brandSamsung.set({
      'name': 'Samsung',
      'logoUrl': 'https://images.unsplash.com/photo-1610945265064-0e34e5519bbf?w=300',
      'orderIndex': 2,
    });

    await brandXiaomi.set({
      'name': 'Xiaomi',
      'logoUrl': 'https://images.unsplash.com/photo-1598327105666-5b89351aff97?w=300',
      'orderIndex': 3,
    });

    // 2. Seed Banners
    final banners = [
      {
        'title': 'iPhone 16 Pro Max - Titanium Era',
        'imageUrl': 'https://images.unsplash.com/photo-1510557880182-3d4d3cba35a5?w=1200',
        'targetBrandId': 'apple',
        'isActive': true,
        'orderIndex': 1,
      },
      {
        'title': 'Galaxy S25 Ultra - Galaxy AI Resmi',
        'imageUrl': 'https://images.unsplash.com/photo-1580910051074-3eb694886505?w=1200',
        'targetBrandId': 'samsung',
        'isActive': true,
        'orderIndex': 2,
      },
      {
        'title': 'Xiaomi 14 Ultra - Leica Quad Camera',
        'imageUrl': 'https://images.unsplash.com/photo-1546054454-aa26e2b734c7?w=1200',
        'targetBrandId': 'xiaomi',
        'isActive': true,
        'orderIndex': 3,
      },
    ];

    for (var b in banners) {
      await firestore.collection('banners').add(b);
    }

    // 3. Seed Products
    final products = [
      {
        'name': 'iPhone 16 Pro Max 256GB',
        'brandId': 'apple',
        'category': 'Smartphone',
        'price': 24999000,
        'discountPrice': 23499000,
        'stock': 15,
        'images': [
          'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=800',
          'https://images.unsplash.com/photo-1510557880182-3d4d3cba35a5?w=800',
          'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=800',
          'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=800',
        ],
        'variants': ['Natural Titanium', 'Black Titanium', 'White Titanium', 'Desert Titanium'],
        'capacities': ['256 GB', '512 GB', '1 TB'],
        'capacityPriceOffsets': {'256 GB': 0, '512 GB': 4000000, '1 TB': 8000000},
        'colorVariants': [
          {
            'name': 'Natural Titanium',
            'hex': '#8F8D88',
            'imageUrl': 'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=800',
            'stock': 5,
          },
          {
            'name': 'Black Titanium',
            'hex': '#1C1C1E',
            'imageUrl': 'https://images.unsplash.com/photo-1510557880182-3d4d3cba35a5?w=800',
            'stock': 4,
          },
          {
            'name': 'White Titanium',
            'hex': '#F5F5F7',
            'imageUrl': 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=800',
            'stock': 4,
          },
          {
            'name': 'Desert Titanium',
            'hex': '#C6A387',
            'imageUrl': 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=800',
            'stock': 2,
          },
        ],
        'description': 'Layar Super Retina XDR 6.9 inci ProMotion 120Hz. Chip A18 Pro super cepat dengan performa grafis kelas konsol. Sistem kamera Pro 48MP dengan Zoom Optik 5x.',
        'isFeatured': true,
      },
      {
        'name': 'MacBook Pro 14" M3 Pro 18GB/512GB',
        'brandId': 'apple',
        'category': 'Laptop',
        'price': 31999000,
        'discountPrice': 29999000,
        'stock': 8,
        'images': [
          'https://images.unsplash.com/photo-1517336714731-489689fd1ca8?w=800',
          'https://images.unsplash.com/photo-1611186871348-b1ce696e52c9?w=800',
        ],
        'variants': ['Space Black', 'Silver'],
        'capacities': ['512 GB', '1 TB', '2 TB'],
        'capacityPriceOffsets': {'512 GB': 0, '1 TB': 4000000, '2 TB': 10000000},
        'colorVariants': [
          {
            'name': 'Space Black',
            'hex': '#1C1C1E',
            'imageUrl': 'https://images.unsplash.com/photo-1517336714731-489689fd1ca8?w=800',
            'stock': 5,
          },
          {
            'name': 'Silver',
            'hex': '#D1D5DB',
            'imageUrl': 'https://images.unsplash.com/photo-1611186871348-b1ce696e52c9?w=800',
            'stock': 3,
          },
        ],
        'description': 'Komputer jinjing pro paling canggih dengan Chip Apple M3 Pro CPU 11-core dan GPU 14-core. Layar Liquid Retina XDR 14.2 inci dengan daya tahan baterai hingga 18 jam.',
        'isFeatured': true,
      },
      {
        'name': 'iPad Air M2 11" Wi-Fi 128GB',
        'brandId': 'apple',
        'category': 'Tablet',
        'price': 11999000,
        'discountPrice': null,
        'stock': 20,
        'images': [
          'https://images.unsplash.com/photo-1544244015-0df4b3ffc6b0?w=800',
          'https://images.unsplash.com/photo-1561154464-82e9adf32764?w=800',
        ],
        'variants': ['Space Grey', 'Starlight', 'Purple', 'Blue'],
        'capacities': ['128 GB', '256 GB', '512 GB'],
        'capacityPriceOffsets': {'128 GB': 0, '256 GB': 2000000, '512 GB': 5000000},
        'colorVariants': [
          {
            'name': 'Space Grey',
            'hex': '#4B5563',
            'imageUrl': 'https://images.unsplash.com/photo-1544244015-0df4b3ffc6b0?w=800',
            'stock': 6,
          },
          {
            'name': 'Starlight',
            'hex': '#E8E3D9',
            'imageUrl': 'https://images.unsplash.com/photo-1561154464-82e9adf32764?w=800',
            'stock': 5,
          },
          {
            'name': 'Purple',
            'hex': '#7C6A9F',
            'imageUrl': 'https://images.unsplash.com/photo-1544244015-0df4b3ffc6b0?w=800',
            'stock': 5,
          },
          {
            'name': 'Blue',
            'hex': '#3B82F6',
            'imageUrl': 'https://images.unsplash.com/photo-1561154464-82e9adf32764?w=800',
            'stock': 4,
          },
        ],
        'description': 'Layar Liquid Retina 11 inci berakurasi warna tinggi. Ditenagai Chip Apple M2 untuk performa kreasi dan game kelas atas. Kompatibel dengan Apple Pencil Pro.',
        'isFeatured': false,
      },
      {
        'name': 'Samsung Galaxy S25 Ultra 5G 12GB/512GB',
        'brandId': 'samsung',
        'category': 'Smartphone',
        'price': 23999000,
        'discountPrice': 21999000,
        'stock': 12,
        'images': [
          'https://images.unsplash.com/photo-1610945265064-0e34e5519bbf?w=800',
          'https://images.unsplash.com/photo-1580910051074-3eb694886505?w=800',
        ],
        'variants': ['Titanium Black', 'Titanium Gray', 'Titanium Violet', 'Titanium Yellow'],
        'capacities': ['256 GB', '512 GB', '1 TB'],
        'capacityPriceOffsets': {'256 GB': -2000000, '512 GB': 0, '1 TB': 4000000},
        'colorVariants': [
          {
            'name': 'Titanium Black',
            'hex': '#1C1C1E',
            'imageUrl': 'https://images.unsplash.com/photo-1610945265064-0e34e5519bbf?w=800',
            'stock': 4,
          },
          {
            'name': 'Titanium Gray',
            'hex': '#7B7F86',
            'imageUrl': 'https://images.unsplash.com/photo-1580910051074-3eb694886505?w=800',
            'stock': 4,
          },
          {
            'name': 'Titanium Violet',
            'hex': '#7C6A9F',
            'imageUrl': 'https://images.unsplash.com/photo-1610945265064-0e34e5519bbf?w=800',
            'stock': 2,
          },
          {
            'name': 'Titanium Yellow',
            'hex': '#E5C66B',
            'imageUrl': 'https://images.unsplash.com/photo-1580910051074-3eb694886505?w=800',
            'stock': 2,
          },
        ],
        'description': 'Inovasi Galaxy AI tercanggih dengan kamera 200MP Quad Tele System. Bodi Titanium kokoh, S Pen terintegrasi, dan Snapdragon 8 Gen 4 for Galaxy.',
        'isFeatured': true,
      },
      {
        'name': 'Samsung Galaxy Z Fold6 5G 12GB/256GB',
        'brandId': 'samsung',
        'category': 'Smartphone',
        'price': 26499000,
        'discountPrice': 24999000,
        'stock': 6,
        'images': [
          'https://images.unsplash.com/photo-1592899677977-9c10ca588bbd?w=800',
          'https://images.unsplash.com/photo-1610945265064-0e34e5519bbf?w=800',
        ],
        'variants': ['Silver Shadow', 'Navy', 'Pink'],
        'capacities': ['256 GB', '512 GB', '1 TB'],
        'capacityPriceOffsets': {'256 GB': 0, '512 GB': 3000000, '1 TB': 7000000},
        'colorVariants': [
          {
            'name': 'Silver Shadow',
            'hex': '#D1D5DB',
            'imageUrl': 'https://images.unsplash.com/photo-1592899677977-9c10ca588bbd?w=800',
            'stock': 2,
          },
          {
            'name': 'Navy',
            'hex': '#1E3A5F',
            'imageUrl': 'https://images.unsplash.com/photo-1610945265064-0e34e5519bbf?w=800',
            'stock': 3,
          },
          {
            'name': 'Pink',
            'hex': '#F4A7B9',
            'imageUrl': 'https://images.unsplash.com/photo-1592899677977-9c10ca588bbd?w=800',
            'stock': 1,
          },
        ],
        'description': 'Smartphone lipat ultra tipis dan ringan dengan layar lipat Dynamic AMOLED 2X 7.6 inci. Dukungan multi-tasking tanpa batas dengan fitur AI Live Translate.',
        'isFeatured': true,
      },
      {
        'name': 'Xiaomi 14 Ultra 16GB/512GB Leica',
        'brandId': 'xiaomi',
        'category': 'Smartphone',
        'price': 19999000,
        'discountPrice': 18499000,
        'stock': 10,
        'images': [
          'https://images.unsplash.com/photo-1598327105666-5b89351aff97?w=800',
          'https://images.unsplash.com/photo-1546054454-aa26e2b734c7?w=800',
        ],
        'variants': ['Black Vegan Leather', 'White Vegan Leather'],
        'capacities': ['256 GB', '512 GB'],
        'capacityPriceOffsets': {'256 GB': -1500000, '512 GB': 0},
        'colorVariants': [
          {
            'name': 'Black Vegan Leather',
            'hex': '#1C1C1E',
            'imageUrl': 'https://images.unsplash.com/photo-1598327105666-5b89351aff97?w=800',
            'stock': 6,
          },
          {
            'name': 'White Vegan Leather',
            'hex': '#F5F5F7',
            'imageUrl': 'https://images.unsplash.com/photo-1546054454-aa26e2b734c7?w=800',
            'stock': 4,
          },
        ],
        'description': 'Lensa Optik Leica Summilux Quad Camera 50MP dengan sensor utama 1-inci LYT-900. Snapdragon 8 Gen 3 dan pengisian daya 90W HyperCharge.',
        'isFeatured': true,
      },
      {
        'name': 'Xiaomi Pad 6S Pro 12.4" 8GB/256GB',
        'brandId': 'xiaomi',
        'category': 'Tablet',
        'price': 8999000,
        'discountPrice': null,
        'stock': 18,
        'images': [
          'https://images.unsplash.com/photo-1561154464-82e9adf32764?w=800',
        ],
        'variants': ['Graphite Gray'],
        'capacities': ['128 GB', '256 GB', '512 GB'],
        'capacityPriceOffsets': {'128 GB': -1000000, '256 GB': 0, '512 GB': 1500000},
        'colorVariants': [
          {
            'name': 'Graphite Gray',
            'hex': '#4B5563',
            'imageUrl': 'https://images.unsplash.com/photo-1561154464-82e9adf32764?w=800',
            'stock': 18,
          },
        ],
        'description': 'Layar 3K 144Hz berukuran 12.4 inci dengan rasio 3:2 ideal untuk produktivitas. Prosesor Snapdragon 8 Gen 2 dan baterai 10000mAh dengan 120W HyperCharge.',
        'isFeatured': false,
      },
    ];

    for (var p in products) {
      await firestore.collection('products').add(p);
    }
  }
}
