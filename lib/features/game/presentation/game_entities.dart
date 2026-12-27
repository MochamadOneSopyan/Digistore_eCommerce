import 'dart:math';
import 'dart:ui';

import 'package:digistore/features/game/domain/fps_game_math.dart';

/// Benda di atas jalan. Posisi samping disimpan relatif terhadap lebar jalan
/// supaya benda bergerak lurus mengikuti jalurnya menurut perspektif.
mixin OnRoad {
  double get lateral;
  double get y;
  double get x => FpsGameMath.roadX(lateral, y);
}

class MathGate {
  GateOperator operator;
  int value;
  double hitFlash = 0;

  MathGate({required this.operator, required this.value});

  bool get isPositive =>
      operator == GateOperator.add || operator == GateOperator.multiply;

  String get label {
    switch (operator) {
      case GateOperator.add:
        return '+$value';
      case GateOperator.subtract:
        return '-$value';
      case GateOperator.multiply:
        return '×$value';
      case GateOperator.divide:
        return '÷$value';
    }
  }

  /// Menembak gerbang merah menaikkan angkanya hingga berubah menjadi gerbang biru (+).
  void upgradeByShot() {
    hitFlash = 0.12;
    if (operator == GateOperator.subtract) {
      value--;
      if (value <= 0) {
        operator = GateOperator.add;
        value = 1;
      }
    } else if (operator == GateOperator.add) {
      value = min(50, value + 1);
    } else if (operator == GateOperator.divide) {
      operator = GateOperator.add;
      value = 2;
    } else if (operator == GateOperator.multiply) {
      value = min(5, value + 1);
    }
  }
}

class GatePair {
  double y;
  final MathGate leftGate;
  final MathGate rightGate;

  GatePair({
    required this.y,
    required this.leftGate,
    required this.rightGate,
  });
}

class UpgradeBarrel with OnRoad {
  @override
  final double lateral;
  @override
  double y;
  int health;
  final int maxHealth;
  double hitFlash = 0;

  UpgradeBarrel({
    required this.lateral,
    required this.y,
    required this.health,
    required this.maxHealth,
  });
}

class ZombieEnemy with OnRoad {
  @override
  final double lateral;
  @override
  double y;
  int health;
  final int maxHealth;

  /// Laju mendekat, relatif terhadap laju jalan.
  final double speed;
  final int power;
  final bool isBoss;
  final bool isTank;
  final double phase;
  double hitFlash = 0;

  ZombieEnemy({
    required this.lateral,
    required this.y,
    required this.health,
    required this.maxHealth,
    required this.speed,
    required this.power,
    required this.isBoss,
    required this.isTank,
    required this.phase,
  });
}

class Bullet with OnRoad {
  @override
  final double lateral;
  @override
  double y;
  final double vy;
  final int damage;
  final int level;

  Bullet({
    required this.lateral,
    required this.y,
    required this.vy,
    required this.damage,
    required this.level,
  });
}

class Particle {
  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double size;
  final Color color;

  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.maxLife,
    required this.size,
    required this.color,
  });
}

class FloatingText {
  double x;
  double y;
  final String text;
  final Color color;
  double life;

  FloatingText({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
    required this.life,
  });
}

/// Kobaran api sekali main di posisi ([lateral], [y]).
class Explosion with OnRoad {
  static const double duration = 0.62;

  @override
  final double lateral;
  @override
  double y;
  final double size;
  double age = 0;

  Explosion({required this.lateral, required this.y, required this.size});
}

/// Zombie yang baru dikalahkan dan sedang tumbang.
class FallenZombie with OnRoad {
  static const double duration = 0.75;

  @override
  final double lateral;
  @override
  double y;
  final bool isBoss;
  final bool isTank;
  final double phase;
  final double direction;
  double age = 0;

  FallenZombie({
    required this.lateral,
    required this.y,
    required this.isBoss,
    required this.isTank,
    required this.phase,
    required this.direction,
  });
}

/// Noda di aspal yang ikut bergulir bersama jalan.
class RoadStain with OnRoad {
  @override
  final double lateral;
  @override
  double y;
  final double size;
  final double angle;
  final Color color;
  double life = 3.5;

  RoadStain({
    required this.lateral,
    required this.y,
    required this.size,
    required this.angle,
    required this.color,
  });
}
