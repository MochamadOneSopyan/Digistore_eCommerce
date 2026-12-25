import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/features/home/domain/product_model.dart';

final localDatabaseServiceProvider = Provider<LocalDatabaseService>((ref) {
  return LocalDatabaseService();
});

class WishlistItem {
  final int? id;
  final String productId;
  final String productName;
  final String brandId;
  final int price;
  final String imageUrl;
  final String note;
  final DateTime createdAt;

  const WishlistItem({
    this.id,
    required this.productId,
    required this.productName,
    required this.brandId,
    required this.price,
    required this.imageUrl,
    required this.note,
    required this.createdAt,
  });

  factory WishlistItem.fromMap(Map<String, dynamic> map) {
    return WishlistItem(
      id: map['id'] as int?,
      productId: map['productId'] as String? ?? '',
      productName: map['productName'] as String? ?? '',
      brandId: map['brandId'] as String? ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      imageUrl: map['imageUrl'] as String? ?? '',
      note: map['note'] as String? ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'productId': productId,
      'productName': productName,
      'brandId': brandId,
      'price': price,
      'imageUrl': imageUrl,
      'note': note,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}

class LocalDatabaseService {
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'digistore_local.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE wishlist (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            productId TEXT UNIQUE NOT NULL,
            productName TEXT NOT NULL,
            brandId TEXT NOT NULL,
            price INTEGER NOT NULL,
            imageUrl TEXT NOT NULL,
            note TEXT NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
      },
    );
  }

  // --- SQLite CRUD Operations ---

  // 1. Create (C)
  Future<int> insertWishlist(ProductModel product, [String note = '']) async {
    final db = await database;
    final primaryImg = product.images.isNotEmpty ? product.images.first : '';

    return await db.insert(
      'wishlist',
      {
        'productId': product.id,
        'productName': product.name,
        'brandId': product.brandId,
        'price': product.effectivePrice,
        'imageUrl': primaryImg,
        'note': note,
        'createdAt': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // 2. Read (R)
  Future<List<WishlistItem>> getWishlistItems() async {
    final db = await database;
    final maps = await db.query('wishlist', orderBy: 'id DESC');
    return maps.map((map) => WishlistItem.fromMap(map)).toList();
  }

  Future<bool> isWishlisted(String productId) async {
    final db = await database;
    final maps = await db.query(
      'wishlist',
      where: 'productId = ?',
      whereArgs: [productId],
      limit: 1,
    );
    return maps.isNotEmpty;
  }

  // 3. Update (U)
  Future<int> updateWishlistNote(String productId, String newNote) async {
    final db = await database;
    return await db.update(
      'wishlist',
      {'note': newNote},
      where: 'productId = ?',
      whereArgs: [productId],
    );
  }

  // 4. Delete (D)
  Future<int> deleteWishlist(String productId) async {
    final db = await database;
    return await db.delete(
      'wishlist',
      where: 'productId = ?',
      whereArgs: [productId],
    );
  }

  Future<int> clearWishlist() async {
    final db = await database;
    return await db.delete('wishlist');
  }
}
