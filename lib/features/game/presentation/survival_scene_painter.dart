import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:digistore/features/game/domain/fps_game_math.dart';
import 'package:digistore/features/game/presentation/game_entities.dart';
import 'package:digistore/features/game/presentation/game_sprites.dart';

/// Warna cahaya tembakan untuk level senjata 1 sampai 4.
const List<Color> _shotColors = [
  Color(0xFFFFD24A),
  Color(0xFFFF8A2B),
  Color(0xFFFFE45C),
  Color(0xFF2BE4FF),
];

/// Keadaan permainan yang dibaca pelukis pada setiap frame.
abstract interface class GameScene {
  double get playerX;
  int get squadCount;
  int get weaponLevel;
  double get elapsedSeconds;
  bool get muzzleFlashActive;
  Offset get shakeOffset;
  List<ZombieEnemy> get enemies;
  List<GatePair> get gatePairs;
  List<UpgradeBarrel> get barrels;
  List<Bullet> get bullets;
  List<Particle> get particles;
  List<FloatingText> get floatingTexts;
  List<Explosion> get explosions;
  List<FallenZombie> get fallen;
  List<RoadStain> get stains;
}

/// Menggambar seluruh adegan permainan dari sprite HD.
///
/// Dibuat sekali lalu digambar ulang setiap [repaint] berubah, sehingga hasil
/// hitungan yang tetap (permukaan jalan, kabut, teks) bisa disimpan.
class SurvivalScenePainter extends CustomPainter {
  final GameSprites sprites;
  final GameScene scene;

  SurvivalScenePainter({
    required this.sprites,
    required this.scene,
    super.repaint,
  });

  double get playerX => scene.playerX;
  int get squadCount => scene.squadCount;
  int get weaponLevel => scene.weaponLevel;
  double get elapsedSeconds => scene.elapsedSeconds;
  bool get muzzleFlashActive => scene.muzzleFlashActive;
  List<ZombieEnemy> get enemies => scene.enemies;
  List<GatePair> get gatePairs => scene.gatePairs;
  List<UpgradeBarrel> get barrels => scene.barrels;
  List<Bullet> get bullets => scene.bullets;
  List<Particle> get particles => scene.particles;
  List<FloatingText> get floatingTexts => scene.floatingTexts;
  List<Explosion> get explosions => scene.explosions;
  List<FallenZombie> get fallen => scene.fallen;
  List<RoadStain> get stains => scene.stains;

  static const double _horizonY = 0.34;
  static const double _playerLineY = 0.85;

  /// Tinggi satu satuan model (sekitar setengah badan orang) di garis pemain.
  static const double _unitAtPlayer = 45;

  static final Paint _sprite = Paint()..filterQuality = FilterQuality.medium;
  static final Paint _shadow = Paint()
    ..filterQuality = FilterQuality.low
    ..colorFilter = const ColorFilter.mode(Colors.black, BlendMode.srcIn);

  Size _size = Size.zero;
  double _screenScale = 1;

  _RoadPlane? _groundPlane;
  _RoadPlane? _roadPlane;
  final Paint _hazePaint = Paint();
  final Paint _vignettePaint = Paint();
  Rect _hazeRect = Rect.zero;
  final Map<(String, Color, Color?), TextPainter> _labels = {};
  late final _AtlasBatch _glows = _AtlasBatch(sprites['glow'], BlendMode.plus);
  late final _AtlasBatch _shadows =
      _AtlasBatch(sprites['glow'], BlendMode.srcOver);

  /// Faktor perspektif: 1 di garis pemain, mengecil ke arah cakrawala.
  double _depth(double y) =>
      (y - FpsGameMath.vanishingY) / (_playerLineY - FpsGameMath.vanishingY);

  double _unit(double y) => _unitAtPlayer * _screenScale * _depth(y);

  Offset _at(double x, double y) => Offset(x * _size.width, y * _size.height);

  @override
  void paint(Canvas canvas, Size size) {
    if (size != _size) _layout(size);
    final shakeOffset = scene.shakeOffset;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(shakeOffset.dx, shakeOffset.dy);

    _drawSkyline(canvas);
    _drawGround(canvas);
    for (final stain in stains) {
      _drawStain(canvas, stain);
    }

    // Semua benda di atas jalan digambar dari yang terjauh ke yang terdekat.
    final items = <({double y, VoidCallback draw})>[
      ..._sceneryItems(canvas),
      for (final g in gatePairs) (y: g.y, draw: () => _drawGatePair(canvas, g)),
      for (final b in barrels) (y: b.y, draw: () => _drawBarrel(canvas, b)),
      for (final f in fallen) (y: f.y, draw: () => _drawFallen(canvas, f)),
      for (final e in enemies) (y: e.y, draw: () => _drawZombie(canvas, e)),
      (y: _playerLineY, draw: () => _drawSquad(canvas)),
    ]..sort((a, b) => a.y.compareTo(b.y));
    for (final item in items) {
      item.draw();
    }

    bullets.forEach(_addBulletGlow);
    _glows.flush(canvas);
    for (final bullet in bullets) {
      _drawBullet(canvas, bullet);
    }
    for (final explosion in explosions) {
      _drawExplosion(canvas, explosion);
    }
    _addParticles();
    _addEmbers();
    _glows.flush(canvas);
    _drawAtmosphere(canvas);
    if (squadCount > 0) _drawSquadBadge(canvas);
    for (final text in floatingTexts) {
      _drawFloatingText(canvas, text);
    }

    canvas.restore();
  }

  /// Menghitung semua yang hanya bergantung pada ukuran layar.
  void _layout(Size size) {
    _size = size;
    _screenScale = (size.width / 390).clamp(0.8, 1.5);
    _groundPlane = _RoadPlane(
      sprites['ground'],
      size,
      halfWidth: (y) => 2.6 * _depth(y),
      depth: _depth,
      repeatX: 7,
      repeatY: 3.2,
    );
    _roadPlane = _RoadPlane(
      sprites['road'],
      size,
      halfWidth: (y) => FpsGameMath.roadHalfWidthAt(y) * 1.07,
      depth: _depth,
      repeatX: 1,
      repeatY: 1.6,
    );
    _hazeRect = Rect.fromLTRB(
      0,
      size.height * (_horizonY - 0.05),
      size.width,
      size.height * (_horizonY + 0.09),
    );
    _hazePaint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x00FF9A5E), Color(0x66FF9A5E), Color(0x00FF9A5E)],
      stops: [0, 0.36, 1],
    ).createShader(_hazeRect);
    _vignettePaint.shader = const RadialGradient(
      center: Alignment(0, 0.1),
      radius: 1.05,
      colors: [Color(0x00000000), Color(0x00000000), Color(0x8C05060F)],
      stops: [0, 0.62, 1],
    ).createShader(Offset.zero & size);
  }

  // ---------------------------------------------------------------- latar

  void _drawSkyline(Canvas canvas) {
    final image = sprites['skyline'];
    // Dilebihkan sedikit supaya tepinya tidak terlihat saat layar bergetar.
    final target = Rect.fromLTRB(
      -8,
      -8,
      _size.width + 8,
      _size.height * _horizonY + 2,
    );
    final fitted = applyBoxFit(
      BoxFit.cover,
      Size(image.width.toDouble(), image.height.toDouble()),
      target.size,
    );
    final source = Alignment.bottomCenter.inscribe(
      fitted.source,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    );
    canvas.drawImageRect(image, source, target, _sprite);
  }

  /// Tanah dan jalan bertekstur yang bergulir sesuai perspektif.
  void _drawGround(Canvas canvas) {
    final travel = elapsedSeconds * FpsGameMath.roadSpeed;
    _groundPlane!.draw(canvas, travel);
    _roadPlane!.draw(canvas, travel);
  }

  /// Lampu jalan, mobil rusak, pohon mati, dan pembatas di tepi jalan.
  Iterable<({double y, VoidCallback draw})> _sceneryItems(Canvas canvas) sync* {
    const spacing = 0.17;
    final travel = elapsedSeconds * FpsGameMath.roadSpeed;
    final farthest = log(_depth(_horizonY));
    final first = ((travel - 0.62) / spacing).ceil();
    for (var n = first;; n++) {
      final s = travel - n * spacing;
      if (s < farthest) break;
      final depth = exp(s);
      final y = FpsGameMath.vanishingY +
          depth * (_playerLineY - FpsGameMath.vanishingY);
      final random = Random(n * 7919 + 13);
      final side = n.isEven ? -1.0 : 1.0;
      final isLamp = n % 4 < 2;
      final kind = isLamp ? 0 : 1 + random.nextInt(4);
      final distance = isLamp ? 0.055 : 0.12 + random.nextDouble() * 0.16;
      final x = 0.5 +
          side *
              (FpsGameMath.roadHalfWidthAt(y, clampBottom: false) +
                  distance * depth);
      yield (y: y, draw: () => _drawScenery(canvas, kind, x, y, side));
    }
  }

  void _drawScenery(Canvas canvas, int kind, double x, double y, double side) {
    final (name, height, anchor) = switch (kind) {
      0 => ('lamp', 3.7, 0.919),
      1 => ('car_a', 2.4, 0.655),
      2 => ('car_b', 2.4, 0.655),
      3 => ('tree', 3.0, 0.89),
      _ => ('barrier', 1.4, 0.753),
    };
    final image = sprites[name];
    final h = height * _unit(y);
    final w = h * image.width / image.height;
    final foot = _at(x, y);
    final paint = _fadeIn(y);

    _drawShadow(canvas, foot, w * (kind == 0 || kind == 3 ? 0.5 : 1.0), y);
    canvas.save();
    canvas.translate(foot.dx, foot.dy);
    if (side > 0) canvas.scale(-1, 1); // lengan lampu mengarah ke jalan
    // Tiang lampu tidak berada tepat di tengah gambarnya.
    final centerX = kind == 0 ? 0.31 : 0.5;
    canvas.drawImageRect(
      image,
      _full(image),
      Rect.fromLTWH(-w * centerX, -h * anchor, w, h),
      paint,
    );
    if (kind == 0) {
      final head = Offset(w * 0.46, -h * 0.79);
      _drawGlow(canvas, head, h * 0.20, const Color(0xFFFFC46B), 0.85);
      _drawGlow(canvas, head, h * 0.52, const Color(0xFFFF9A3C), 0.28);
      canvas.scale(1, 0.32);
      _drawGlow(
        canvas,
        Offset(w * 0.6, h * 0.05),
        h * 0.55,
        const Color(0xFFFFB45A),
        0.30,
      );
    }
    canvas.restore();
  }

  void _drawStain(Canvas canvas, RoadStain stain) {
    final alpha = (stain.life / 1.2).clamp(0.0, 1.0) * 0.55;
    final r = _unit(stain.y) * stain.size;
    canvas.save();
    final center = _at(stain.x, stain.y);
    canvas.translate(center.dx, center.dy);
    canvas.scale(1, 0.42);
    canvas.rotate(stain.angle);
    final image = sprites['splat'];
    canvas.drawImageRect(
      image,
      _full(image),
      Rect.fromCircle(center: Offset.zero, radius: r),
      Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(
          stain.color.withValues(alpha: alpha),
          BlendMode.srcIn,
        ),
    );
    canvas.restore();
  }

  // ---------------------------------------------------------------- gerbang

  void _drawGatePair(Canvas canvas, GatePair pair) {
    final halfW = _size.width * FpsGameMath.roadHalfWidthAt(pair.y) * 0.94;
    final height = _unit(pair.y) * 1.55;
    final ground = _size.height * pair.y;
    final center = _size.width * 0.5;
    final gap = halfW * 0.03;
    _drawGate(
      canvas,
      Rect.fromLTRB(center - halfW, ground - height, center - gap, ground),
      pair.leftGate,
      pair.y,
    );
    _drawGate(
      canvas,
      Rect.fromLTRB(center + gap, ground - height, center + halfW, ground),
      pair.rightGate,
      pair.y,
    );
  }

  void _drawGate(Canvas canvas, Rect rect, MathGate gate, double y) {
    final positive = gate.isPositive;
    final color = positive ? const Color(0xFF1E8BFF) : const Color(0xFFFF3B3B);
    final light = positive ? const Color(0xFFA6E1FF) : const Color(0xFFFFC2B5);
    final flash = (gate.hitFlash / 0.12).clamp(0.0, 1.0);
    final fade = _visibility(y);

    // Pantulan cahaya di aspal.
    canvas.save();
    canvas.translate(rect.center.dx, rect.bottom);
    canvas.scale(1, 0.24);
    _drawGlow(canvas, Offset.zero, rect.width * 0.72, color, 0.55 * fade);
    canvas.restore();

    // Medan energi.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: (0.34 + 0.3 * flash) * fade),
            color.withValues(alpha: (0.72 + 0.2 * flash) * fade),
          ],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipRect(rect);
    final line = Paint()..strokeWidth = max(1, rect.height * 0.03);
    for (var i = 0; i < 5; i++) {
      final t = (i / 5 + elapsedSeconds * 0.55) % 1.0;
      line.color = light.withValues(alpha: 0.38 * sin(t * pi) * fade);
      final ly = rect.bottom - rect.height * t;
      canvas.drawLine(Offset(rect.left, ly), Offset(rect.right, ly), line);
    }
    canvas.restore();

    // Tiang dan palang logam.
    final post = max(3.0, rect.height * 0.13);
    final beam = max(2.5, rect.height * 0.12);
    Paint metal(Rect r, Alignment from, Alignment to) => Paint()
      ..shader = LinearGradient(
        begin: from,
        end: to,
        colors: [
          const Color(0xFF1B2333).withValues(alpha: fade),
          const Color(0xFFC9D6E8).withValues(alpha: fade),
          const Color(0xFF56647C).withValues(alpha: fade),
          const Color(0xFF141A27).withValues(alpha: fade),
        ],
        stops: const [0, 0.32, 0.62, 1],
      ).createShader(r);
    final top = Rect.fromLTWH(rect.left, rect.top - beam, rect.width, beam);
    canvas.drawRRect(
      RRect.fromRectAndRadius(top, Radius.circular(beam * 0.3)),
      metal(top, Alignment.topCenter, Alignment.bottomCenter),
    );
    canvas.drawRect(
      Rect.fromLTWH(
          rect.left + post, rect.top, rect.width - post * 2, beam * 0.28),
      Paint()..color = light.withValues(alpha: fade),
    );
    for (final x in [rect.left, rect.right - post]) {
      final r = Rect.fromLTWH(
          x, rect.top - beam * 1.5, post, rect.height + beam * 1.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(post * 0.3)),
        metal(r, Alignment.centerLeft, Alignment.centerRight),
      );
      final lamp = Offset(r.center.dx, r.top + post * 0.4);
      _drawGlow(canvas, lamp, post * 1.7, color, 0.95 * fade);
      canvas.drawCircle(
        lamp,
        post * 0.30,
        Paint()..color = light.withValues(alpha: fade),
      );
    }

    _drawLabel(
      canvas,
      gate.label,
      rect.center,
      size: (rect.height * 0.60 * (1 + 0.18 * flash)).clamp(11.0, 46.0),
      color: Colors.white,
      glow: color,
      opacity: fade,
    );
  }

  // ---------------------------------------------------------------- barel

  void _drawBarrel(Canvas canvas, UpgradeBarrel barrel) {
    final foot = _at(barrel.x, barrel.y);
    final image = sprites['barrel'];
    final h = _unit(barrel.y) * 1.65;
    final w = h * image.width / image.height;
    final hit = barrel.hitFlash > 0;
    final wobble = hit ? sin(elapsedSeconds * 90) * 0.05 : 0.0;

    _drawShadow(canvas, foot, w * 1.0, barrel.y);
    _drawGlow(
      canvas,
      foot.translate(0, -h * 0.4),
      h * 0.85,
      const Color(0xFFFFB020),
      0.30 + 0.12 * sin(elapsedSeconds * 5),
    );
    canvas.save();
    canvas.translate(foot.dx, foot.dy);
    canvas.rotate(wobble);
    _drawSprite(
      canvas,
      image,
      _full(image),
      Rect.fromLTWH(-w / 2, -h * 0.8125, w, h),
      barrel.y,
      flash: hit,
    );
    canvas.restore();

    // Hadiah melayang di atas barel: senjata berikutnya atau bantuan pasukan.
    final hover = foot.translate(
      0,
      -h * 1.22 + sin(elapsedSeconds * 3.4) * h * 0.05,
    );
    if (weaponLevel < 4) {
      final weapon = sprites['weapon_${weaponLevel + 1}'];
      final ww = h * 1.45;
      final color = _shotColors[weaponLevel];
      _drawGlow(canvas, hover, ww * 0.62, color, 0.60);
      canvas.drawImageRect(
        weapon,
        _full(weapon),
        Rect.fromCenter(center: hover, width: ww, height: ww / 2),
        _fadeIn(barrel.y),
      );
    } else {
      _drawLabel(
        canvas,
        '+5',
        hover,
        size: h * 0.42,
        color: const Color(0xFF8BE0FF),
      );
    }

    _drawHealthBar(
      canvas,
      foot.translate(0, h * 0.12),
      w * 0.8,
      barrel.health / barrel.maxHealth,
    );
  }

  // ---------------------------------------------------------------- zombie

  SpriteSheet _zombieSheet(bool isBoss, bool isTank, double phase) {
    if (isBoss) return sprites.boss;
    if (isTank) return sprites.tank;
    return sprites.zombies[phase > pi ? 1 : 0];
  }

  /// Tinggi bidang gambar dalam satuan model; sama dengan nilai saat dirender.
  static double _zombieUnits(bool isBoss, bool isTank) =>
      isBoss ? 3.1 * 1.55 : (isTank ? 2.6 * 1.12 : 1.9 * 1.08);

  static double _zombieAnchor(bool isBoss, bool isTank) =>
      isBoss ? 0.816 : (isTank ? 0.831 : 0.868);

  void _drawZombie(Canvas canvas, ZombieEnemy enemy) {
    final foot = _at(enemy.x, enemy.y);
    final sheet = _zombieSheet(enemy.isBoss, enemy.isTank, enemy.phase);
    final h = _unit(enemy.y) * _zombieUnits(enemy.isBoss, enemy.isTank);
    final w = h * sheet.aspect;
    final pace = enemy.isBoss ? 0.85 : (enemy.isTank ? 1.1 : 1.6);
    final frame =
        ((elapsedSeconds * pace + enemy.phase / (2 * pi)) * runFrames).floor() %
            runFrames;

    _drawShadow(canvas, foot, w * 0.62, enemy.y);
    if (enemy.isBoss) {
      canvas.save();
      canvas.translate(foot.dx, foot.dy);
      canvas.scale(1, 0.4);
      _drawGlow(
        canvas,
        Offset.zero,
        w * 0.62,
        const Color(0xFFFF2BB5),
        0.55 + 0.25 * sin(elapsedSeconds * 6),
      );
      canvas.restore();
    }

    _drawSprite(
      canvas,
      sheet.image,
      sheet.frame(frame),
      Rect.fromLTWH(
        foot.dx - w / 2,
        foot.dy - h * _zombieAnchor(enemy.isBoss, enemy.isTank),
        w,
        h,
      ),
      enemy.y,
      flash: enemy.hitFlash > 0,
    );

    if (enemy.maxHealth > 1 && enemy.health < enemy.maxHealth || enemy.isBoss) {
      _drawHealthBar(
        canvas,
        foot.translate(0, -h * (enemy.isBoss ? 0.80 : 0.86)),
        w * (enemy.isBoss ? 0.55 : 0.42),
        enemy.health / enemy.maxHealth,
      );
    }
  }

  /// Zombie yang tumbang: terpental ke belakang, rebah, lalu memudar.
  void _drawFallen(Canvas canvas, FallenZombie body) {
    final t = (body.age / FallenZombie.duration).clamp(0.0, 1.0);
    final sheet = _zombieSheet(body.isBoss, body.isTank, body.phase);
    final h = _unit(body.y) * _zombieUnits(body.isBoss, body.isTank);
    final w = h * sheet.aspect;
    final fall = Curves.easeIn.transform((t * 1.7).clamp(0.0, 1.0));
    final hop = sin((t * 1.7).clamp(0.0, 1.0) * pi) * h * 0.10;
    final foot = _at(body.x, body.y);

    canvas.save();
    canvas.translate(foot.dx, foot.dy - hop);
    canvas.rotate(body.direction * fall * 1.25);
    canvas.scale(1, 1 - fall * 0.35);
    canvas.drawImageRect(
      sheet.image,
      sheet.frame(runFrames ~/ 4),
      Rect.fromLTWH(
        -w / 2,
        -h * _zombieAnchor(body.isBoss, body.isTank),
        w,
        h,
      ),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Colors.white.withValues(
          alpha:
              1 - Curves.easeIn.transform(((t - 0.55) / 0.45).clamp(0.0, 1.0)),
        ),
    );
    canvas.restore();
  }

  void _drawHealthBar(
      Canvas canvas, Offset center, double width, double ratio) {
    final value = ratio.clamp(0.0, 1.0);
    final height = max(3.5, width * 0.10);
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    final color = value > 0.55
        ? const Color(0xFF3BE070)
        : (value > 0.28 ? const Color(0xFFFFC928) : const Color(0xFFFF4A3D));
    final radius = Radius.circular(height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.inflate(1.3), radius),
      Paint()..color = const Color(0xE60A0F1C),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(rect.left, rect.top, rect.width * value, rect.height),
        radius,
      ),
      Paint()..color = color,
    );
  }

  // ---------------------------------------------------------------- pasukan

  /// Posisi moncong senjata pada gambar prajurit, sebagai pecahan lebar/tinggi.
  static const List<Offset> _muzzlePoints = [
    Offset(0.78, 0.09),
    Offset(0.79, 0.05),
    Offset(0.81, 0.15),
    Offset(0.74, 0.06),
  ];

  void _drawSquad(Canvas canvas) {
    if (squadCount <= 0) return;
    final center = _at(playerX, _playerLineY + 0.02);
    final followers = min(30, squadCount) - 1;
    final spacing = 19.0 * _screenScale;

    final soldiers = <({Offset pos, int index})>[];
    // Pasukan kecil langsung berjajar, tidak menumpuk di tengah.
    var ring = followers <= 6 ? 1 : 0;
    while (soldiers.length < followers) {
      final capacity = max(1, ring * 6);
      final count = min(capacity, followers - soldiers.length);
      // Cincin yang belum penuh disebar merata agar formasi tetap seimbang.
      for (var i = 0; i < count; i++) {
        final angle = pi / 2 + (2 * pi * (i + 0.5)) / count;
        soldiers.add((
          pos: center.translate(
            cos(angle) * ring * spacing * 0.92,
            sin(angle) * ring * spacing * 0.62,
          ),
          index: soldiers.length + 1,
        ));
      }
      ring++;
    }
    // Komandan berlari paling depan supaya selalu terlihat.
    final front = soldiers.isEmpty
        ? center.dy
        : soldiers.map((s) => s.pos.dy).reduce(min) - spacing * 0.75;
    soldiers
      ..add((pos: Offset(center.dx, front), index: 0))
      ..sort((a, b) => a.pos.dy.compareTo(b.pos.dy));

    for (final soldier in soldiers) {
      final size = _soldierSize(soldier.index == 0);
      _addShadow(soldier.pos, size.width * 0.62);
    }
    _flushShadows(canvas);

    // Prajurit biasa memakai gambar yang sama, jadi digambar sekaligus.
    final level = weaponLevel.clamp(1, 4) - 1;
    final batch = _AtlasBatch(sprites.soldier.image, BlendMode.srcOver);
    for (var i = 0; i < soldiers.length; i++) {
      final (:pos, :index) = soldiers[i];
      final isLeader = index == 0;
      final sheet = isLeader ? sprites.leader : sprites.soldier;
      final rect = _soldierRect(pos, isLeader, firing: i < 4);
      final source = sheet.frame(
        ((elapsedSeconds * 1.75 + index * 0.37) * runFrames).floor() %
            runFrames,
        row: level,
      );
      if (isLeader) {
        canvas.drawOval(
          Rect.fromCenter(
            center: pos,
            width: rect.width * 0.66,
            height: rect.width * 0.25,
          ),
          Paint()
            ..color = const Color(0xFFFFCF3F)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        canvas.drawImageRect(sheet.image, source, rect, _sprite);
      } else {
        batch.add(source, rect.topLeft, rect.height / source.height);
      }
    }
    batch.flush(canvas);

    if (!muzzleFlashActive) return;
    for (var i = 0; i < min(4, soldiers.length); i++) {
      _drawMuzzleFlash(canvas, soldiers[i].pos, soldiers[i].index == 0, level);
    }
  }

  Size _soldierSize(bool isLeader) {
    final sheet = isLeader ? sprites.leader : sprites.soldier;
    final h = _unitAtPlayer * _screenScale * 2.2 * (isLeader ? 1.22 : 0.86);
    return Size(h * sheet.aspect, h);
  }

  Rect _soldierRect(Offset foot, bool isLeader, {required bool firing}) {
    final Size(width: w, height: h) = _soldierSize(isLeader);
    final recoil = firing && muzzleFlashActive ? h * 0.018 : 0.0;
    // Kaki model sedikit di kiri tengah gambar, dan 89% dari atas.
    return Rect.fromLTWH(
      foot.dx - w * 0.445,
      foot.dy - h * 0.89 + recoil,
      w,
      h,
    );
  }

  void _drawMuzzleFlash(Canvas canvas, Offset foot, bool isLeader, int level) {
    final rect = _soldierRect(foot, isLeader, firing: true);
    final point = _muzzlePoints[level];
    final tip =
        rect.topLeft + Offset(point.dx * rect.width, point.dy * rect.height);
    final size = rect.height * (isLeader ? 0.17 : 0.12);
    _drawGlow(canvas, tip, size * 1.9, _shotColors[level], 0.75);
    final flash = sprites['muzzle'];
    canvas.drawImageRect(
      flash,
      _full(flash),
      Rect.fromCircle(center: tip.translate(0, -size * 0.25), radius: size),
      Paint()
        ..filterQuality = FilterQuality.low
        ..blendMode = BlendMode.plus
        ..colorFilter = level == 3
            ? const ColorFilter.mode(Color(0xFF7DEBFF), BlendMode.srcIn)
            : null,
    );
  }

  void _drawSquadBadge(Canvas canvas) {
    final center = _at(playerX, _playerLineY).translate(
      0,
      (squadCount > 7 ? 52 : 40) * _screenScale,
    );
    final text = '$squadCount';
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: center, width: text.length * 8.8 + 26, height: 24),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      pill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3D9BFF), Color(0xFF1450C8)],
        ).createShader(pill.outerRect),
    );
    canvas.drawRRect(
      pill,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    _drawLabel(canvas, text, center, size: 15, color: Colors.white);
  }

  // ---------------------------------------------------------------- efek

  void _addBulletGlow(Bullet bullet) {
    final level = bullet.level.clamp(1, 4) - 1;
    final color = _shotColors[level];
    final unit = _unit(bullet.y);
    final head = _at(bullet.x, bullet.y);
    if (level < 3) {
      _addGlow(head, unit * 0.42, color, 0.8);
      return;
    }
    final r = unit * 0.24;
    _addGlow(head, r * 3.4, color, 0.9);
    for (var i = 1; i <= 3; i++) {
      _addGlow(
        head.translate(0, unit * 0.34 * i),
        r * (2.6 - i * 0.5),
        color,
        0.6 - i * 0.13,
      );
    }
  }

  void _drawBullet(Canvas canvas, Bullet bullet) {
    final level = bullet.level.clamp(1, 4) - 1;
    final color = _shotColors[level];
    final unit = _unit(bullet.y);
    final head = _at(bullet.x, bullet.y);

    if (level == 3) {
      canvas.drawCircle(
        head,
        unit * 0.24,
        Paint()..color = const Color(0xFFE9FDFF),
      );
      return;
    }

    // Ekor mengikuti arah jalur menurut perspektif.
    final length = unit * (level == 2 ? 0.85 : 0.65);
    final tailY = bullet.y + length / _size.height;
    final tail = _at(FpsGameMath.roadX(bullet.lateral, tailY), tailY);
    final width = unit * (level == 1 ? 0.16 : 0.11);
    canvas.drawLine(
      head,
      tail,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      head,
      Offset.lerp(head, tail, 0.6)!,
      Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      head,
      Offset.lerp(head, tail, 0.35)!,
      Paint()
        ..color = Colors.white
        ..strokeWidth = unit * 0.06
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawExplosion(Canvas canvas, Explosion explosion) {
    final t = explosion.age / Explosion.duration;
    if (t >= 1) return;
    final r = _unit(explosion.y) * explosion.size;
    final center = _at(explosion.x, explosion.y).translate(0, -r * 0.45);
    if (t < 0.45) {
      _drawGlow(
        canvas,
        center,
        r * 2.3,
        const Color(0xFFFFA63A),
        0.9 * (1 - t / 0.45),
      );
    }
    canvas.drawImageRect(
      sprites.explosion.image,
      sprites.explosion.frame((t * 16).floor().clamp(0, 15)),
      Rect.fromCircle(center: center.translate(0, -r * 0.3 * t), radius: r),
      _sprite,
    );
  }

  void _addParticles() {
    for (final p in particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      final center = _at(p.x, p.y);
      final r = p.size * _screenScale * (0.5 + 0.5 * alpha);
      _addGlow(center, r * 2.4, p.color, alpha * 0.6);
      _addGlow(center, r * 1.1, p.color, alpha);
    }
  }

  /// Bara api yang melayang agar udara terasa hidup.
  void _addEmbers() {
    for (var i = 0; i < 16; i++) {
      final speed = 0.05 + (i % 5) * 0.018;
      final t = (elapsedSeconds * speed + i * 0.618) % 1.0;
      final x = (i * 0.377 + 0.04 * sin(elapsedSeconds * 1.3 + i)) % 1.0;
      final center = _at(x, 1.0 - t * 0.85);
      final alpha =
          sin(t * pi) * (0.45 + 0.3 * sin(elapsedSeconds * 7 + i * 2));
      _addGlow(
        center,
        (3.0 + i % 3) * _screenScale,
        const Color(0xFFFF9A45),
        alpha.clamp(0.0, 1.0),
      );
    }
  }

  void _drawAtmosphere(Canvas canvas) {
    canvas.drawRect(_hazeRect, _hazePaint);
    canvas.drawRect(Offset.zero & _size, _vignettePaint);
  }

  void _drawFloatingText(Canvas canvas, FloatingText text) {
    final alpha = (text.life / 0.35).clamp(0.0, 1.0);
    final pop = 1 + 0.5 * ((text.life - 0.62) / 0.13).clamp(0.0, 1.0);
    _drawLabel(
      canvas,
      text.text,
      _at(text.x, text.y),
      size: 19 * _screenScale * pop,
      color: text.color,
      opacity: alpha,
    );
  }

  // ---------------------------------------------------------------- bantuan

  static Rect _full(ui.Image image) =>
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  /// Benda baru muncul perlahan dari kabut di cakrawala.
  static double _visibility(double y) =>
      ((y - _horizonY + 0.02) / 0.05).clamp(0.0, 1.0);

  static Paint _fadeIn(double y) {
    final alpha = _visibility(y);
    if (alpha >= 1) return _sprite;
    return Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: alpha);
  }

  void _drawSprite(
    Canvas canvas,
    ui.Image image,
    Rect source,
    Rect target,
    double y, {
    required bool flash,
  }) {
    canvas.drawImageRect(image, source, target, _fadeIn(y));
    if (!flash) return;
    canvas.drawImageRect(
      image,
      source,
      target,
      Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = const ColorFilter.mode(
          Color(0x59FFFFFF),
          BlendMode.srcIn,
        ),
    );
  }

  void _drawShadow(Canvas canvas, Offset foot, double width, double y) {
    final image = sprites['glow'];
    canvas.drawImageRect(
      image,
      _full(image),
      Rect.fromCenter(
        center: foot,
        width: width * 1.9,
        height: width * 0.72,
      ),
      _shadow..color = Colors.black.withValues(alpha: 0.9 * _visibility(y)),
    );
  }

  void _drawGlow(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
  ) {
    if (opacity <= 0) return;
    final image = sprites['glow'];
    canvas.drawImageRect(
      image,
      _full(image),
      Rect.fromCircle(center: center, radius: radius),
      Paint()
        ..blendMode = BlendMode.plus
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(
          color.withValues(alpha: opacity.clamp(0.0, 1.0)),
          BlendMode.srcIn,
        ),
    );
  }

  void _addGlow(Offset center, double radius, Color color, double opacity) {
    if (opacity <= 0) return;
    final image = _glows.image;
    _glows.add(
      _full(image),
      center.translate(-radius, -radius),
      radius * 2 / image.width,
      color: color.withValues(alpha: opacity.clamp(0.0, 1.0)),
    );
  }

  /// Bayangan pasukan dikumpulkan dalam bidang yang dipipihkan bersama.
  static const double _shadowFlatten = 0.72 / 1.9;

  void _addShadow(Offset foot, double width) {
    final image = _shadows.image;
    final w = width * 1.9;
    _shadows.add(
      _full(image),
      Offset(foot.dx - w / 2, foot.dy / _shadowFlatten - w / 2),
      w / image.width,
      color: const Color(0xE6000000),
    );
  }

  void _flushShadows(Canvas canvas) {
    canvas.save();
    canvas.scale(1, _shadowFlatten);
    _shadows.flush(canvas);
    canvas.restore();
  }

  /// Teks ditata sekali pada ukuran tetap lalu diskalakan saat digambar.
  void _drawLabel(
    Canvas canvas,
    String text,
    Offset center, {
    required double size,
    required Color color,
    Color? glow,
    double opacity = 1,
  }) {
    if (opacity <= 0) return;
    const baseSize = 40.0;
    if (_labels.length > 80) {
      for (final label in _labels.values) {
        label.dispose();
      }
      _labels.clear();
    }
    final label = _labels.putIfAbsent(
      (text, color, glow),
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontFamily: 'Roboto',
            fontSize: baseSize,
            height: 1,
            fontWeight: FontWeight.w900,
            shadows: [
              if (glow != null) Shadow(color: glow, blurRadius: 14),
              const Shadow(
                color: Color(0xDD0A1020),
                offset: Offset(0, 3),
                blurRadius: 6,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    final offset = Offset(-label.width / 2, -label.height / 2);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(size / baseSize);
    if (opacity < 1) {
      canvas.saveLayer(
        (offset & label.size).inflate(20),
        Paint()..color = Colors.white.withValues(alpha: opacity),
      );
    }
    label.paint(canvas, offset);
    if (opacity < 1) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SurvivalScenePainter oldDelegate) =>
      oldDelegate != this;
}

/// Kumpulan potongan dari satu gambar yang dikirim ke GPU dalam satu perintah.
class _AtlasBatch {
  final ui.Image image;
  final Paint _paint;
  final List<RSTransform> _transforms = [];
  final List<Rect> _sources = [];
  final List<Color> _colors = [];

  _AtlasBatch(this.image, BlendMode blendMode)
      : _paint = Paint()
          ..blendMode = blendMode
          ..filterQuality = FilterQuality.medium;

  void add(
    Rect source,
    Offset topLeft,
    double scale, {
    Color color = Colors.white,
  }) {
    _transforms.add(RSTransform(scale, 0, topLeft.dx, topLeft.dy));
    _sources.add(source);
    _colors.add(color);
  }

  void flush(Canvas canvas) {
    if (_transforms.isEmpty) return;
    canvas.drawAtlas(
      image,
      _transforms,
      _sources,
      _colors,
      BlendMode.modulate,
      null,
      _paint,
    );
    _transforms.clear();
    _sources.clear();
    _colors.clear();
  }
}

/// Permukaan bertekstur menurut perspektif. Bentuknya dihitung sekali; tiap
/// frame hanya koordinat teksturnya yang bergeser.
class _RoadPlane {
  static const int _strips = 36;
  static const int _columns = 6;
  static const int _count = (_strips + 1) * (_columns + 1);

  final double _period;
  final Paint _paint;
  final Float32List _positions = Float32List(_count * 2);
  final Float32List _texture = Float32List(_count * 2);
  final Float32List _baseV = Float32List(_strips + 1);
  final Int32List _colors = Int32List(_count);
  final Uint16List _indices = Uint16List(_strips * _columns * 6);

  _RoadPlane(
    ui.Image image,
    Size size, {
    required double Function(double y) halfWidth,
    required double Function(double y) depth,
    required int repeatX,
    required double repeatY,
  })  : _period = image.height * repeatY,
        _paint = Paint()
          ..shader = ImageShader(
            image,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.identity().storage,
            filterQuality: FilterQuality.medium,
          ) {
    const top = SurvivalScenePainter._horizonY;
    _imageHeight = image.height.toDouble();
    var next = 0;
    for (var i = 0; i <= _strips; i++) {
      final y = top + (1.03 - top) * i / _strips;
      _baseV[i] = log(depth(y)) * _period;
      // Makin jauh makin berkabut senja.
      final far = (1 - (y - top) / 0.30).clamp(0.0, 1.0);
      final tint = Color.lerp(
        Colors.white,
        const Color(0xFFB9705E),
        far * far * 0.8,
      )!
          .toARGB32();
      for (var c = 0; c <= _columns; c++) {
        final v = i * (_columns + 1) + c;
        final t = c / _columns;
        _positions[v * 2] = (0.5 + halfWidth(y) * (t * 2 - 1)) * size.width;
        _positions[v * 2 + 1] = y * size.height;
        _texture[v * 2] = t * repeatX * image.width;
        _colors[v] = tint;
        if (i < _strips && c < _columns) {
          final below = v + _columns + 1;
          for (final index in [v, v + 1, below, v + 1, below + 1, below]) {
            _indices[next++] = index;
          }
        }
      }
    }
  }

  late final double _imageHeight;

  void draw(Canvas canvas, double travel) {
    // Pergeseran dijaga dalam satu ulangan agar presisi GPU tidak menurun.
    final shift = (travel * _period) % _imageHeight;
    for (var i = 0; i <= _strips; i++) {
      final v = _baseV[i] - shift;
      for (var c = 0; c <= _columns; c++) {
        _texture[(i * (_columns + 1) + c) * 2 + 1] = v;
      }
    }
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      _positions,
      textureCoordinates: _texture,
      colors: _colors,
      indices: _indices,
    );
    canvas.drawVertices(vertices, BlendMode.modulate, _paint);
    vertices.dispose();
  }
}
