import 'package:flutter_test/flutter_test.dart';
import 'package:digistore/features/game/domain/fps_game_math.dart';

void main() {
  test('FpsGameMath detects targets inside the hit radius', () {
    expect(
      FpsGameMath.isHit(
        aim: const Offset(0.50, 0.50),
        target: const Offset(0.55, 0.55),
      ),
      isTrue,
    );
  });

  test('FpsGameMath rejects targets outside the hit radius', () {
    expect(
      FpsGameMath.isHit(
        aim: const Offset(0.10, 0.10),
        target: const Offset(0.90, 0.90),
      ),
      isFalse,
    );
  });

  test('FpsGameMath clamps aim coordinates to the game area', () {
    final clamped = FpsGameMath.clampAim(const Offset(-0.5, 1.5));
    expect(clamped.dx, 0);
    expect(clamped.dy, 1);
  });
}
