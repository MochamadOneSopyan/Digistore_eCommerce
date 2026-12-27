import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Nama senjata untuk level 1 sampai 4.
const List<String> weaponNames = [
  'Senapan Serbu',
  'Senapan Mesin',
  'Minigun',
  'Meriam Plasma',
];

String weaponName(int level) => weaponNames[level.clamp(1, 4) - 1];

String weaponAsset(int level) => 'assets/game/weapon_${level.clamp(1, 4)}.webp';

/// Jumlah gambar dalam satu putaran langkah lari.
const int runFrames = 16;

/// Lembar sprite berisi beberapa frame berukuran sama.
class SpriteSheet {
  final ui.Image image;
  final int columns;
  final int rows;

  const SpriteSheet(this.image, {this.columns = 1, this.rows = 1});

  double get frameWidth => image.width / columns;
  double get frameHeight => image.height / rows;
  double get aspect => frameWidth / frameHeight;

  ui.Rect frame(int index, {int row = 0}) {
    final i = row * columns + index;
    return ui.Rect.fromLTWH(
      (i % columns) * frameWidth,
      (i ~/ columns) * frameHeight,
      frameWidth,
      frameHeight,
    );
  }
}

/// Seluruh gambar mini-game. Dibuat oleh tool/game_art/build_assets.py.
class GameSprites {
  final Map<String, ui.Image> _images;

  GameSprites._(this._images);

  static const _names = [
    'skyline', 'road', 'ground', //
    'leader', 'soldier', //
    'zombie_a', 'zombie_b', 'zombie_tank', 'zombie_boss', //
    'barrel', 'car_a', 'car_b', 'lamp', 'barrier', 'tree', //
    'weapon_1', 'weapon_2', 'weapon_3', 'weapon_4', //
    'explosion', 'glow', 'muzzle', 'splat',
  ];

  static Future<GameSprites> load() async {
    final images = await Future.wait(_names.map(_loadImage));
    return GameSprites._(Map.fromIterables(_names, images));
  }

  static Future<ui.Image> _loadImage(String name) async {
    final data = await rootBundle.load('assets/game/$name.webp');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
  }

  ui.Image operator [](String name) => _images[name]!;

  late final leader = SpriteSheet(this['leader'], columns: runFrames, rows: 4);
  late final soldier =
      SpriteSheet(this['soldier'], columns: runFrames, rows: 4);
  late final zombies = [
    SpriteSheet(this['zombie_a'], columns: 8, rows: 2),
    SpriteSheet(this['zombie_b'], columns: 8, rows: 2),
  ];
  late final tank = SpriteSheet(this['zombie_tank'], columns: 8, rows: 2);
  late final boss = SpriteSheet(this['zombie_boss'], columns: 4, rows: 4);
  late final explosion = SpriteSheet(this['explosion'], columns: 4, rows: 4);
}
