import 'dart:ui';

enum GateOperator { add, subtract, multiply, divide }

class FpsGameMath {
  static bool isHit({
    required Offset aim,
    required Offset target,
    double radius = 0.09,
  }) {
    final dx = aim.dx - target.dx;
    final dy = aim.dy - target.dy;
    return dx * dx + dy * dy <= radius * radius;
  }

  static Offset clampAim(Offset value) {
    return Offset(
      value.dx.clamp(0.0, 1.0).toDouble(),
      value.dy.clamp(0.0, 1.0).toDouble(),
    );
  }

  /// Menghitung setengah lebar jalan perspektif pada posisi vertikal [normalizedY].
  static double roadHalfWidthAt(
    double normalizedY, {
    double horizonY = 0.34,
    double topHalfWidth = 0.13,
    double bottomHalfWidth = 0.44,
  }) {
    final progress = ((normalizedY - horizonY) / (1.0 - horizonY)).clamp(
      0.0,
      1.0,
    );
    return topHalfWidth + (bottomHalfWidth - topHalfWidth) * progress;
  }

  /// Menjaga posisi horizontal [normalizedX] tetap berada di dalam jalur jembatan.
  static double clampToRoad(
    double normalizedX,
    double normalizedY, {
    double margin = 0.04,
  }) {
    final halfWidth = (roadHalfWidthAt(normalizedY) - margin).clamp(0.04, 0.45);
    return normalizedX.clamp(0.5 - halfWidth, 0.5 + halfWidth).toDouble();
  }

  /// Kalkulasi perubahan jumlah pasukan saat melewati gerbang matematika.
  static int calculateSquadCount({
    required int currentSquad,
    required GateOperator operator,
    required int value,
    int maxSquad = 150,
  }) {
    final int nextCount;
    switch (operator) {
      case GateOperator.add:
        nextCount = currentSquad + value;
        break;
      case GateOperator.subtract:
        nextCount = currentSquad - value;
        break;
      case GateOperator.multiply:
        nextCount = currentSquad * value;
        break;
      case GateOperator.divide:
        nextCount = value <= 0 ? currentSquad : (currentSquad / value).floor();
        break;
    }
    return nextCount.clamp(0, maxSquad);
  }

  /// Deteksi tabrakan horizontal antar dua entitas berbasis titik tengah & lebar.
  static bool isHorizontalOverlap({
    required double x1,
    required double halfWidth1,
    required double x2,
    required double halfWidth2,
  }) {
    return (x1 - x2).abs() <= (halfWidth1 + halfWidth2);
  }
}
