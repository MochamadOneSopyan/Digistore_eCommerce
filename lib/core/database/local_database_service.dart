import 'package:firebase_auth/firebase_auth.dart';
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

  static const String _createWishlistTable = '''
    CREATE TABLE wishlist (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      userId TEXT NOT NULL DEFAULT '',
      productId TEXT NOT NULL,
      productName TEXT NOT NULL,
      brandId TEXT NOT NULL,
      price INTEGER NOT NULL,
      imageUrl TEXT NOT NULL,
      note TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      UNIQUE (userId, productId)
    )
  ''';

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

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
      version: 2,
      onCreate: (db, version) async {
        await db.execute(_createWishlistTable);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Versi 1 belum mencatat pemilik. Data lama disalin tanpa pemilik,
          // lalu menjadi milik akun pertama yang membukanya.
          await db.execute('ALTER TABLE wishlist RENAME TO wishlist_v1');
          await db.execute(_createWishlistTable);
          await db.execute('''
            INSERT INTO wishlist
              (id, productId, productName, brandId, price, imageUrl, note, createdAt)
            SELECT id, productId, productName, brandId, price, imageUrl, note, createdAt
            FROM wishlist_v1
          ''');
          await db.execute('DROP TABLE wishlist_v1');
        }
      },
    );
  }

  /// Database siap pakai untuk [uid], termasuk mengambil alih data lama.
  Future<Database> _databaseFor(String uid) async {
    final db = await database;
    if (uid.isNotEmpty) {
      await db.execute(
        "UPDATE OR IGNORE wishlist SET userId = ? WHERE userId = ''",
        [uid],
      );
    }
    return db;
  }

  // --- SQLite CRUD Operations ---

  // 1. Create (C)
  Future<int> insertWishlist(ProductModel product, [String note = '']) async {
    final uid = _uid;
    final db = await _databaseFor(uid);
    final primaryImg = product.images.isNotEmpty ? product.images.first : '';

    return await db.insert(
      'wishlist',
      {
        'userId': uid,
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
    final uid = _uid;
    final db = await _databaseFor(uid);
    final maps = await db.query(
      'wishlist',
      where: 'userId = ?',
      whereArgs: [uid],
      orderBy: 'id DESC',
    );
    return maps.map((map) => WishlistItem.fromMap(map)).toList();
  }

  Future<bool> isWishlisted(String productId) async {
    final uid = _uid;
    final db = await _databaseFor(uid);
    final maps = await db.query(
      'wishlist',
      where: 'userId = ? AND productId = ?',
      whereArgs: [uid, productId],
      limit: 1,
    );
    return maps.isNotEmpty;
  }

  // 3. Update (U)
  Future<int> updateWishlistNote(String productId, String newNote) async {
    final uid = _uid;
    final db = await _databaseFor(uid);
    return await db.update(
      'wishlist',
      {'note': newNote},
      where: 'userId = ? AND productId = ?',
      whereArgs: [uid, productId],
    );
  }

  // 4. Delete (D)
  Future<int> deleteWishlist(String productId) async {
    final uid = _uid;
    final db = await _databaseFor(uid);
    return await db.delete(
      'wishlist',
      where: 'userId = ? AND productId = ?',
      whereArgs: [uid, productId],
    );
  }

  Future<int> clearWishlist() async {
    final uid = _uid;
    final db = await _databaseFor(uid);
    return await db.delete(
      'wishlist',
      where: 'userId = ?',
      whereArgs: [uid],
    );
  }
}
