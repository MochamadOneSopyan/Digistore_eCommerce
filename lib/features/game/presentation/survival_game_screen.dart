import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/game/domain/fps_game_math.dart';

class SurvivalGameScreen extends StatefulWidget {
  final bool isActive;

  const SurvivalGameScreen({super.key, required this.isActive});

  @override
  State<SurvivalGameScreen> createState() => _SurvivalGameScreenState();
}

class _SurvivalGameScreenState extends State<SurvivalGameScreen>
    with WidgetsBindingObserver {
  static const double _horizonY = 0.34;
  static const double _playerLineY = 0.85;
  static const Duration _frameInterval = Duration(milliseconds: 24);
  static const int _maxParticles = 90;

  final Random _random = Random();
  StreamSubscription<GyroscopeEvent>? _gyroSubscription;
  Timer? _loopTimer;

  bool _started = false;
  bool _gameOver = false;
  bool _victory = false;
  bool _appInForeground = true;
  bool _gyroAvailable = true;

  double _elapsedSeconds = 0;
  double _spawnAccumulator = 0;
  double _fireAccumulator = 0;
  double _bannerTimer = 0;
  double _muzzleFlashTimer = 0;
  double _screenShakeTimer = 0;
  double _screenShakeIntensity = 0;
  double _roadScroll = 0;
  int _waveCounter = 0;

  int _secondsRemaining = 60;
  int _score = 0;
  int _squadCount = 3;
  int _peakSquad = 3;
  int _weaponLevel = 1;
  double _playerX = 0.5;
  String? _statusBanner;

  final List<_ZombieEnemy> _enemies = [];
  final List<_GatePair> _gatePairs = [];
  final List<_UpgradeBarrel> _barrels = [];
  final List<_Bullet> _bullets = [];
  final List<_Particle> _particles = [];
  final List<_FloatingText> _floatingTexts = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.isActive) _startGyro();
  }

  @override
  void didUpdateWidget(covariant SurvivalGameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive == widget.isActive) return;

    if (widget.isActive) {
      _startGyro();
      _resumeLoop();
    } else {
      _stopGyro();
      _pauseLoop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInForeground = state == AppLifecycleState.resumed;
    if (_appInForeground && widget.isActive) {
      _resumeLoop();
    } else {
      _pauseLoop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pauseLoop();
    _stopGyro();
    super.dispose();
  }

  void _startGyro() {
    if (_gyroSubscription != null) return;

    try {
      _gyroSubscription = gyroscopeEventStream().listen(
        (event) {
          if (!mounted ||
              !widget.isActive ||
              !_started ||
              _gameOver ||
              !_appInForeground) {
            return;
          }

          // Deadzone untuk mencegah kursor bergetar saat perangkat diam
          if (event.y.abs() < 0.05) return;

          _playerX = FpsGameMath.clampToRoad(
            _playerX + event.y * 0.015,
            _playerLineY,
            margin: _squadRadius(),
          );
        },
        onError: (_) {
          if (!mounted) return;
          setState(() => _gyroAvailable = false);
        },
      );
    } catch (_) {
      if (mounted) setState(() => _gyroAvailable = false);
    }
  }

  void _stopGyro() {
    _gyroSubscription?.cancel();
    _gyroSubscription = null;
  }

  void _pauseLoop() {
    _loopTimer?.cancel();
    _loopTimer = null;
  }

  void _resumeLoop() {
    if (!_started || _gameOver || !widget.isActive || !_appInForeground) {
      return;
    }

    _pauseLoop();
    _loopTimer = Timer.periodic(_frameInterval, (_) => _onTick(0.024));
  }

  double _squadRadius() {
    return (0.048 + sqrt(_squadCount) * 0.008).clamp(0.048, 0.13);
  }

  void _showBanner(String text) {
    _statusBanner = text;
    _bannerTimer = 1.25;
  }

  void _triggerShake(double intensity, double duration) {
    if (intensity >= _screenShakeIntensity || _screenShakeTimer <= 0) {
      _screenShakeIntensity = intensity;
      _screenShakeTimer = duration;
    }
  }

  void _spawnParticles({
    required double x,
    required double y,
    required Color color,
    required int count,
    double speed = 0.28,
    double size = 3.2,
  }) {
    for (var i = 0; i < count; i++) {
      if (_particles.length >= _maxParticles) break;
      final angle = _random.nextDouble() * 2 * pi;
      final mag = (0.35 + _random.nextDouble() * 0.85) * speed;
      final life = 0.25 + _random.nextDouble() * 0.30;
      _particles.add(
        _Particle(
          x: x,
          y: y,
          vx: cos(angle) * mag,
          vy: sin(angle) * mag - 0.08,
          life: life,
          maxLife: life,
          size: size * (0.6 + _random.nextDouble() * 0.7),
          color: color,
        ),
      );
    }
  }

  void _spawnFloatingText({
    required double x,
    required double y,
    required String text,
    required Color color,
  }) {
    _floatingTexts.add(
      _FloatingText(x: x, y: y, text: text, color: color, life: 0.75),
    );
  }

  void _startGame() {
    setState(() {
      _started = true;
      _gameOver = false;
      _victory = false;
      _elapsedSeconds = 0;
      _spawnAccumulator = 0;
      _fireAccumulator = 0;
      _bannerTimer = 0;
      _muzzleFlashTimer = 0;
      _screenShakeTimer = 0;
      _screenShakeIntensity = 0;
      _roadScroll = 0;
      _waveCounter = 0;
      _secondsRemaining = 60;
      _score = 0;
      _squadCount = 3;
      _peakSquad = 3;
      _weaponLevel = 1;
      _playerX = 0.5;
      _statusBanner = null;

      _enemies.clear();
      _gatePairs.clear();
      _barrels.clear();
      _bullets.clear();
      _particles.clear();
      _floatingTexts.clear();

      // Gelombang pembuka: gerbang matematika + barisan zombie awal
      _gatePairs.add(_createGatePair(y: 0.44));
      _spawnZombieCluster(y: 0.36, count: 4, isBossWave: false);
    });
    _resumeLoop();
  }

  void _onTick(double dt) {
    if (!mounted ||
        !_started ||
        _gameOver ||
        !widget.isActive ||
        !_appInForeground) {
      return;
    }

    setState(() {
      _elapsedSeconds += dt;
      _roadScroll = (_roadScroll + dt * 0.78) % 1.0;
      final remaining = max(0, 60 - _elapsedSeconds.floor());
      _secondsRemaining = remaining;

      if (_bannerTimer > 0) {
        _bannerTimer -= dt;
        if (_bannerTimer <= 0) _statusBanner = null;
      }
      if (_muzzleFlashTimer > 0) _muzzleFlashTimer = max(0, _muzzleFlashTimer - dt);
      if (_screenShakeTimer > 0) _screenShakeTimer = max(0, _screenShakeTimer - dt);

      // 1. Tembakan otomatis dari pasukan
      _fireAccumulator += dt;
      final fireInterval = (0.30 - (_weaponLevel - 1) * 0.045).clamp(
        0.14,
        0.30,
      );
      if (_fireAccumulator >= fireInterval) {
        _fireAccumulator = 0;
        _fireVolley();
      }

      // 2. Spawn gelombang musuh, gerbang matematika, atau barel suplai
      _spawnAccumulator += dt;
      if (_spawnAccumulator >= 1.45) {
        _spawnAccumulator = 0;
        _spawnNextWave();
      }

      // 3. Gerakkan peluru & cek tumbukan
      _updateBullets(dt);

      // 4. Gerakkan gerbang matematika & cek saat pasukan melewatinya
      _updateGates(dt);

      // 5. Gerakkan barel suplai
      _updateBarrels(dt);

      // 6. Gerakkan gerombolan zombie & cek tabrakan dengan pasukan
      _updateEnemies(dt);

      // 7. Update efek partikel & teks melayang
      _updateEffects(dt);

      // 8. Cek kondisi selesai
      if (_squadCount <= 0) {
        _squadCount = 0;
        _victory = false;
        _gameOver = true;
      } else if (_secondsRemaining <= 0) {
        _victory = true;
        _gameOver = true;
      }
    });

    if (_gameOver) {
      _pauseLoop();
    }
  }

  void _updateEffects(double dt) {
    for (final p in _particles) {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 0.45 * dt; // gravitasi halus
      p.life -= dt;
    }
    _particles.removeWhere((p) => p.life <= 0);

    for (final t in _floatingTexts) {
      t.y -= 0.14 * dt;
      t.life -= dt;
    }
    _floatingTexts.removeWhere((t) => t.life <= 0);

    for (final e in _enemies) {
      if (e.hitFlash > 0) e.hitFlash = max(0, e.hitFlash - dt);
    }
    for (final b in _barrels) {
      if (b.hitFlash > 0) b.hitFlash = max(0, b.hitFlash - dt);
    }
  }

  void _fireVolley() {
    if (_squadCount <= 0) return;

    final volleyCount = min(5, 1 + (_squadCount ~/ 6) + (_weaponLevel - 1));
    final spread = min(0.11, 0.018 * (volleyCount - 1));
    final damage = 1 + (_weaponLevel >= 4 ? 1 : 0);
    _muzzleFlashTimer = 0.075;

    for (var i = 0; i < volleyCount; i++) {
      final offset = volleyCount == 1
          ? 0.0
          : -spread / 2 + (spread * i / (volleyCount - 1));
      final bulletX = FpsGameMath.clampToRoad(
        _playerX + offset,
        _playerLineY - 0.04,
        margin: 0.02,
      );
      _bullets.add(
        _Bullet(
          x: bulletX,
          y: _playerLineY - 0.045,
          vx: offset * 0.25,
          vy: -0.98,
          damage: damage,
          level: _weaponLevel,
        ),
      );
    }
  }

  void _spawnNextWave() {
    _waveCounter++;

    // Setiap kelipatan 10 gelombang (~15 detik), munculkan Boss Zombie
    if (_waveCounter % 10 == 0) {
      _spawnZombieCluster(y: _horizonY, count: 1, isBossWave: true);
      _showBanner('PERINGATAN: BOSS ZOMBIE!');
      _triggerShake(3.0, 0.25);
      return;
    }

    if (_waveCounter % 3 == 1) {
      _gatePairs.add(_createGatePair(y: _horizonY));
    } else if (_waveCounter % 4 == 0) {
      _spawnZombieCluster(
        y: _horizonY,
        count: 4 + (_waveCounter ~/ 5),
        isBossWave: false,
      );
      _barrels.add(_createBarrel(y: _horizonY + 0.03));
    } else {
      _spawnZombieCluster(
        y: _horizonY,
        count: 5 + (_waveCounter ~/ 4),
        isBossWave: false,
      );
    }
  }

  _GatePair _createGatePair({required double y}) {
    final leftPositive = _random.nextBool();
    _MathGate buildPositiveGate() {
      if (_random.nextDouble() < 0.28 && _squadCount <= 35) {
        return _MathGate(operator: GateOperator.multiply, value: 2);
      }
      return _MathGate(
        operator: GateOperator.add,
        value: 2 + _random.nextInt(5),
      );
    }

    _MathGate buildNegativeGate() {
      return _MathGate(
        operator: GateOperator.subtract,
        value: 2 + _random.nextInt(5),
      );
    }

    return _GatePair(
      y: y,
      speed: 0.145,
      leftGate: leftPositive ? buildPositiveGate() : buildNegativeGate(),
      rightGate: leftPositive ? buildNegativeGate() : buildPositiveGate(),
    );
  }

  _UpgradeBarrel _createBarrel({required double y}) {
    final x = FpsGameMath.clampToRoad(
      0.38 + _random.nextDouble() * 0.24,
      y,
      margin: 0.04,
    );
    final hp = 4 + (_weaponLevel * 3);
    return _UpgradeBarrel(x: x, y: y, health: hp, maxHealth: hp, speed: 0.145);
  }

  void _spawnZombieCluster({
    required double y,
    required int count,
    required bool isBossWave,
  }) {
    if (isBossWave) {
      final bossHp = 22 + (_waveCounter * 2);
      _enemies.add(
        _ZombieEnemy(
          x: 0.5,
          y: y,
          health: bossHp,
          maxHealth: bossHp,
          speed: 0.095,
          power: 8,
          isBoss: true,
          isTank: false,
          phase: _random.nextDouble() * 2 * pi,
        ),
      );
      return;
    }

    final cappedCount = min(count, 9);
    for (var i = 0; i < cappedCount; i++) {
      final spawnY = y - (i ~/ 3) * 0.025;
      final rawX = 0.40 + _random.nextDouble() * 0.20;
      final isTank = _random.nextDouble() < 0.22;
      final hp = isTank ? 4 : 1 + (_waveCounter ~/ 12);
      _enemies.add(
        _ZombieEnemy(
          x: FpsGameMath.clampToRoad(rawX, spawnY, margin: 0.03),
          y: spawnY,
          health: hp,
          maxHealth: hp,
          speed: (isTank ? 0.125 : 0.155) + _random.nextDouble() * 0.02,
          power: isTank ? 3 : 1,
          isBoss: false,
          isTank: isTank,
          phase: _random.nextDouble() * 2 * pi,
        ),
      );
    }
  }

  void _updateBullets(double dt) {
    final bulletsToRemove = <_Bullet>{};

    for (final bullet in _bullets) {
      bullet.x += bullet.vx * dt;
      bullet.y += bullet.vy * dt;

      if (bullet.y < _horizonY - 0.02) {
        bulletsToRemove.add(bullet);
        continue;
      }

      // Cek tabrakan peluru dengan Zombie
      bool hitSomething = false;
      for (final enemy in _enemies) {
        final hitRadius = enemy.isBoss ? 0.075 : (enemy.isTank ? 0.048 : 0.038);
        if (FpsGameMath.isHit(
          aim: Offset(bullet.x, bullet.y),
          target: Offset(enemy.x, enemy.y),
          radius: hitRadius,
        )) {
          enemy.health -= bullet.damage;
          enemy.hitFlash = 0.09;
          hitSomething = true;
          _spawnParticles(
            x: bullet.x,
            y: bullet.y,
            color: enemy.isBoss
                ? const Color(0xFFD8B4FE)
                : const Color(0xFF86EFAC),
            count: enemy.health <= 0 ? (enemy.isBoss ? 18 : 8) : 4,
            speed: enemy.health <= 0 ? 0.36 : 0.18,
            size: enemy.isBoss && enemy.health <= 0 ? 4.8 : 3.0,
          );
          if (enemy.health <= 0) {
            final gain = enemy.isBoss ? 500 : (enemy.isTank ? 150 : 50);
            _score += gain;
            if (enemy.isBoss) {
              _showBanner('BOSS KALAH! +500 SKOR');
              _triggerShake(5.5, 0.3);
              _spawnFloatingText(
                x: enemy.x,
                y: enemy.y - 0.03,
                text: '+500',
                color: const Color(0xFFFDE047),
              );
            } else if (enemy.isTank) {
              _spawnFloatingText(
                x: enemy.x,
                y: enemy.y - 0.02,
                text: '+150',
                color: const Color(0xFF86EFAC),
              );
            }
          }
          break;
        }
      }
      _enemies.removeWhere((e) => e.health <= 0);
      if (hitSomething) {
        bulletsToRemove.add(bullet);
        continue;
      }

      // Cek tabrakan peluru dengan Barel Suplai
      for (final barrel in _barrels) {
        if (FpsGameMath.isHit(
          aim: Offset(bullet.x, bullet.y),
          target: Offset(barrel.x, barrel.y),
          radius: 0.045,
        )) {
          barrel.health -= bullet.damage;
          barrel.hitFlash = 0.09;
          hitSomething = true;
          _spawnParticles(
            x: bullet.x,
            y: bullet.y,
            color: const Color(0xFFFBBF24),
            count: barrel.health <= 0 ? 14 : 4,
            speed: barrel.health <= 0 ? 0.34 : 0.18,
          );
          if (barrel.health <= 0) {
            _score += 200;
            _triggerShake(3.2, 0.18);
            if (_weaponLevel < 4) {
              _weaponLevel++;
              _showBanner('UPGRADE SENJATA LV.$_weaponLevel!');
              _spawnFloatingText(
                x: barrel.x,
                y: barrel.y - 0.03,
                text: 'LV.$_weaponLevel!',
                color: const Color(0xFFFACC15),
              );
            } else {
              _squadCount = min(150, _squadCount + 5);
              _peakSquad = max(_peakSquad, _squadCount);
              _showBanner('BANTUAN PASUKAN +5!');
              _spawnFloatingText(
                x: barrel.x,
                y: barrel.y - 0.03,
                text: '+5 PASUKAN',
                color: const Color(0xFF38BDF8),
              );
            }
          }
          break;
        }
      }
      _barrels.removeWhere((b) => b.health <= 0);
      if (hitSomething) {
        bulletsToRemove.add(bullet);
        continue;
      }

      // Cek tembakan pada Gerbang Matematika (menembak gerbang menaikkan nilainya)
      for (final pair in _gatePairs) {
        if ((bullet.y - pair.y).abs() <= 0.025) {
          final targetGate = bullet.x < 0.5 ? pair.leftGate : pair.rightGate;
          targetGate.upgradeByShot();
          _spawnParticles(
            x: bullet.x,
            y: bullet.y,
            color: targetGate.isPositive
                ? const Color(0xFF60A5FA)
                : const Color(0xFFF87171),
            count: 3,
            speed: 0.14,
            size: 2.5,
          );
          bulletsToRemove.add(bullet);
          break;
        }
      }
    }

    _bullets.removeWhere(bulletsToRemove.contains);
  }

  void _updateGates(double dt) {
    final passedPairs = <_GatePair>[];

    for (final pair in _gatePairs) {
      pair.y += pair.speed * dt;
      if (pair.y >= _playerLineY) {
        final chosenGate = _playerX < 0.5 ? pair.leftGate : pair.rightGate;
        final before = _squadCount;
        _squadCount = FpsGameMath.calculateSquadCount(
          currentSquad: _squadCount,
          operator: chosenGate.operator,
          value: chosenGate.value,
        );
        _peakSquad = max(_peakSquad, _squadCount);

        final diff = _squadCount - before;
        if (diff > 0) {
          _score += diff * 25;
          _showBanner('PASUKAN +$diff!');
          _spawnParticles(
            x: _playerX,
            y: _playerLineY - 0.02,
            color: const Color(0xFF38BDF8),
            count: 10,
            speed: 0.28,
          );
          _spawnFloatingText(
            x: _playerX,
            y: _playerLineY - 0.09,
            text: '+$diff',
            color: const Color(0xFF60A5FA),
          );
        } else if (diff < 0) {
          _showBanner('PASUKAN $diff!');
          _triggerShake(3.8, 0.2);
          _spawnParticles(
            x: _playerX,
            y: _playerLineY - 0.02,
            color: const Color(0xFFF87171),
            count: 10,
            speed: 0.28,
          );
          _spawnFloatingText(
            x: _playerX,
            y: _playerLineY - 0.09,
            text: '$diff',
            color: const Color(0xFFF87171),
          );
        }
        passedPairs.add(pair);
      }
    }

    _gatePairs.removeWhere(passedPairs.contains);
  }

  void _updateBarrels(double dt) {
    for (final barrel in _barrels) {
      barrel.y += barrel.speed * dt;
      barrel.x = FpsGameMath.clampToRoad(barrel.x, barrel.y, margin: 0.05);
    }
    _barrels.removeWhere((b) => b.y >= _playerLineY + 0.04);
  }

  void _updateEnemies(double dt) {
    final reachedEnemies = <_ZombieEnemy>[];
    final squadHalfW = _squadRadius();

    for (final enemy in _enemies) {
      enemy.y += enemy.speed * dt;
      enemy.x = FpsGameMath.clampToRoad(enemy.x, enemy.y, margin: 0.03);

      if (enemy.y >= _playerLineY - 0.02) {
        final directHit = FpsGameMath.isHorizontalOverlap(
          x1: _playerX,
          halfWidth1: squadHalfW,
          x2: enemy.x,
          halfWidth2: enemy.isBoss ? 0.07 : 0.035,
        );

        final casualty = directHit ? enemy.power : 1;
        _squadCount = max(0, _squadCount - casualty);
        _triggerShake(directHit ? 4.2 : 2.0, 0.16);
        _spawnParticles(
          x: enemy.x,
          y: _playerLineY - 0.01,
          color: const Color(0xFFEF4444),
          count: 8,
          speed: 0.24,
        );
        reachedEnemies.add(enemy);
      }
    }

    _enemies.removeWhere(reachedEnemies.contains);
  }

  void _movePlayer(Offset localPosition, Size size) {
    if (!_started || _gameOver || !widget.isActive) return;
    setState(() {
      _playerX = FpsGameMath.clampToRoad(
        localPosition.dx / size.width,
        _playerLineY,
        margin: _squadRadius(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070A12),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                _GameHud(
                  squadCount: _squadCount,
                  score: _score,
                  weaponLevel: _weaponLevel,
                  secondsRemaining: _secondsRemaining,
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final gameSize = constraints.biggest;
                      final shakeMag = _screenShakeTimer > 0
                          ? _screenShakeIntensity * (_screenShakeTimer / 0.25).clamp(0.0, 1.0)
                          : 0.0;
                      final shakeOffset = shakeMag > 0
                          ? Offset(
                              (_random.nextDouble() * 2 - 1) * shakeMag,
                              (_random.nextDouble() * 2 - 1) * shakeMag * 0.6,
                            )
                          : Offset.zero;

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanDown: (details) =>
                                _movePlayer(details.localPosition, gameSize),
                            onPanUpdate: (details) =>
                                _movePlayer(details.localPosition, gameSize),
                            child: CustomPaint(
                              painter: _LastWarScenePainter(
                                playerX: _playerX,
                                squadCount: _squadCount,
                                weaponLevel: _weaponLevel,
                                elapsedSeconds: _elapsedSeconds,
                                roadScroll: _roadScroll,
                                muzzleFlashActive: _muzzleFlashTimer > 0,
                                shakeOffset: shakeOffset,
                                enemies: _enemies,
                                gatePairs: _gatePairs,
                                barrels: _barrels,
                                bullets: _bullets,
                                particles: _particles,
                                floatingTexts: _floatingTexts,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                          if (_statusBanner != null && _started && !_gameOver)
                            Positioned(
                              top: 14,
                              left: 24,
                              right: 24,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        const Color(0xFF0F172A).withValues(alpha: 0.92),
                                        const Color(0xFF1E293B).withValues(alpha: 0.92),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: DigiTheme.accent,
                                      width: 1.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: DigiTheme.accent.withValues(alpha: 0.35),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    _statusBanner!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  color: const Color(0xFF0B1120),
                  child: Text(
                    _gyroAvailable
                        ? 'Geser kiri-kanan • Tembak gerbang merah jadi biru • Gyro aktif'
                        : 'Geser kiri-kanan • Tembak gerbang merah jadi biru',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            if (!_started || _gameOver)
              Positioned.fill(
                child: _GameOverlay(
                  gameOver: _gameOver,
                  victory: _victory,
                  score: _score,
                  peakSquad: _peakSquad,
                  onStart: _startGame,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MathGate {
  GateOperator operator;
  int value;

  _MathGate({required this.operator, required this.value});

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

class _GatePair {
  double y;
  final double speed;
  final _MathGate leftGate;
  final _MathGate rightGate;

  _GatePair({
    required this.y,
    required this.speed,
    required this.leftGate,
    required this.rightGate,
  });
}

class _UpgradeBarrel {
  double x;
  double y;
  int health;
  final int maxHealth;
  final double speed;
  double hitFlash = 0;

  _UpgradeBarrel({
    required this.x,
    required this.y,
    required this.health,
    required this.maxHealth,
    required this.speed,
  });
}

class _ZombieEnemy {
  double x;
  double y;
  int health;
  final int maxHealth;
  final double speed;
  final int power;
  final bool isBoss;
  final bool isTank;
  final double phase;
  double hitFlash = 0;

  _ZombieEnemy({
    required this.x,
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

class _Bullet {
  double x;
  double y;
  final double vx;
  final double vy;
  final int damage;
  final int level;

  _Bullet({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.damage,
    required this.level,
  });
}

class _Particle {
  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double size;
  final Color color;

  _Particle({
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

class _FloatingText {
  double x;
  double y;
  final String text;
  final Color color;
  double life;

  _FloatingText({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
    required this.life,
  });
}

class _GameHud extends StatelessWidget {
  final int squadCount;
  final int score;
  final int weaponLevel;
  final int secondsRemaining;

  const _GameHud({
    required this.squadCount,
    required this.score,
    required this.weaponLevel,
    required this.secondsRemaining,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF0B1120),
        border: Border(
          bottom: BorderSide(color: Color(0xFF1E293B), width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _HudItem(
              icon: Icons.groups_rounded,
              label: 'PASUKAN',
              value: '$squadCount',
              valueColor: const Color(0xFF38BDF8),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _HudItem(
              icon: Icons.stars_rounded,
              label: 'SKOR',
              value: '$score',
              valueColor: Colors.white,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _HudItem(
              icon: Icons.bolt_rounded,
              label: 'SENJATA',
              value: 'Lv.$weaponLevel',
              valueColor: const Color(0xFFFACC15),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _HudItem(
              icon: Icons.timer_rounded,
              label: 'WAKTU',
              value: '${secondsRemaining}s',
              valueColor: secondsRemaining <= 10
                  ? const Color(0xFFF87171)
                  : const Color(0xFF4ADE80),
            ),
          ),
        ],
      ),
    );
  }
}

class _HudItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  const _HudItem({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF131C31),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 11, color: valueColor.withValues(alpha: 0.9)),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _GameOverlay extends StatelessWidget {
  final bool gameOver;
  final bool victory;
  final int score;
  final int peakSquad;
  final VoidCallback onStart;

  const _GameOverlay({
    required this.gameOver,
    required this.victory,
    required this.score,
    required this.peakSquad,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final String title;
    final Color accentColor;
    if (!gameOver) {
      title = 'Last War: Survival Squad';
      accentColor = DigiTheme.accent;
    } else if (victory) {
      title = 'Zona Aman Tercapai!';
      accentColor = const Color(0xFF22C55E);
    } else {
      title = 'Pasukan Gugur';
      accentColor = const Color(0xFFEF4444);
    }

    return Container(
      color: const Color(0xFF050811).withValues(alpha: 0.78),
      alignment: Alignment.center,
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF131D33), Color(0xFF0B1120)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accentColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.28),
              blurRadius: 24,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                gameOver
                    ? (victory ? Icons.shield_rounded : Icons.dangerous_rounded)
                    : Icons.military_tech_rounded,
                size: 42,
                color: accentColor,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              gameOver
                  ? 'Skor Akhir: $score • Puncak Pasukan: $peakSquad'
                  : 'Pimpin pasukan prajuritmu melewati gerbang biru (+ / ×), tembak gerbang merah, dan kalahkan gerombolan zombie!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: onStart,
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(200, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                gameOver ? 'Main Lagi' : 'Mulai Bertahan',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LastWarScenePainter extends CustomPainter {
  final double playerX;
  final int squadCount;
  final int weaponLevel;
  final double elapsedSeconds;
  final double roadScroll;
  final bool muzzleFlashActive;
  final Offset shakeOffset;
  final List<_ZombieEnemy> enemies;
  final List<_GatePair> gatePairs;
  final List<_UpgradeBarrel> barrels;
  final List<_Bullet> bullets;
  final List<_Particle> particles;
  final List<_FloatingText> floatingTexts;

  const _LastWarScenePainter({
    required this.playerX,
    required this.squadCount,
    required this.weaponLevel,
    required this.elapsedSeconds,
    required this.roadScroll,
    required this.muzzleFlashActive,
    required this.shakeOffset,
    required this.enemies,
    required this.gatePairs,
    required this.barrels,
    required this.bullets,
    required this.particles,
    required this.floatingTexts,
  });

  // Reusable paints untuk performa halus
  static final Paint _shadowPaint = Paint()
    ..color = Colors.black.withValues(alpha: 0.42);
  static final Paint _skinPaint = Paint()..color = const Color(0xFFF3C6A5);
  static final Paint _bootPaint = Paint()..color = const Color(0xFF1E293B);
  static final Paint _pantsPaint = Paint()..color = const Color(0xFF1D4ED8);
  static final Paint _soldierVestPaint = Paint()..color = DigiTheme.accent;
  static final Paint _soldierShoulderPaint = Paint()
    ..color = const Color(0xFF1E40AF);
  static final Paint _soldierHelmetPaint = Paint()
    ..color = const Color(0xFF2563EB);
  static final Paint _soldierHelmetHighlight = Paint()
    ..color = const Color(0xFF93C5FD);
  static final Paint _leaderHelmetPaint = Paint()
    ..color = const Color(0xFFF59E0B);
  static final Paint _leaderVestPaint = Paint()
    ..color = const Color(0xFFD97706);
  static final Paint _gunPaint = Paint()..color = const Color(0xFF0F172A);
  static final Paint _gunMetalPaint = Paint()..color = const Color(0xFF64748B);
  static final Paint _muzzleOuterPaint = Paint()
    ..color = const Color(0xFFFACC15).withValues(alpha: 0.85);
  static final Paint _muzzleInnerPaint = Paint()..color = Colors.white;

  static final Paint _zombieSkinPaint = Paint()
    ..color = const Color(0xFF65A30D);
  static final Paint _zombieSkinDarkPaint = Paint()
    ..color = const Color(0xFF3F6212);
  static final Paint _zombieShirtPaint = Paint()
    ..color = const Color(0xFF475569);
  static final Paint _tankSkinPaint = Paint()..color = const Color(0xFF16A34A);
  static final Paint _tankArmorPaint = Paint()..color = const Color(0xFF27272A);
  static final Paint _bossSkinPaint = Paint()..color = const Color(0xFF7E22CE);
  static final Paint _bossMusclePaint = Paint()
    ..color = const Color(0xFF581C87);
  static final Paint _bossVeinPaint = Paint()
    ..color = const Color(0xFFF43F5E)
    ..strokeWidth = 1.6;
  static final Paint _zombiePantsPaint = Paint()
    ..color = const Color(0xFF334155);
  static final Paint _zombieEyePaint = Paint()..color = const Color(0xFFEF4444);
  static final Paint _bossEyePaint = Paint()..color = const Color(0xFFFDE047);
  static final Paint _flashPaint = Paint()..color = Colors.white;

  static final Paint _hpBgPaint = Paint()..color = const Color(0xCC0F172A);
  static final Paint _hpBorderPaint = Paint()
    ..color = Colors.white24
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(shakeOffset.dx, shakeOffset.dy);

    final horizon = size.height * 0.34;

    // 1. Langit senja atmosferik + bintang + bulan + kabut cakrawala
    _drawSkyAndCity(canvas, size, horizon);

    // 2. Daratan samping & jembatan aspal perspektif bergerak
    _drawTerrainAndRoad(canvas, size, horizon);

    // 3. Urutkan gerbang dari belakang ke depan
    final sortedGates = [...gatePairs]..sort((a, b) => a.y.compareTo(b.y));
    for (final pair in sortedGates) {
      _drawGatePair(canvas, size, pair);
    }

    // 4. Urutkan barel & zombie bersama-sama berdasarkan kedalaman Y
    final depthItems = <({double y, bool isBarrel, Object data})>[
      for (final b in barrels) (y: b.y, isBarrel: true, data: b),
      for (final e in enemies) (y: e.y, isBarrel: false, data: e),
    ]..sort((a, b) => a.y.compareTo(b.y));

    for (final item in depthItems) {
      if (item.isBarrel) {
        _drawBarrel(canvas, size, item.data as _UpgradeBarrel);
      } else {
        _drawZombie(canvas, size, item.data as _ZombieEnemy);
      }
    }

    // 5. Peluru tracer bercahaya
    _drawBullets(canvas, size);

    // 6. Formasi pasukan prajurit manusia kecil
    _drawSoldierSquad(canvas, size);

    // 7. Partikel ledakan / percikan
    for (final p in particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        p.size * (0.5 + 0.5 * alpha),
        paint,
      );
    }

    // 8. Teks melayang (+500, LV UP, dll)
    for (final t in floatingTexts) {
      final alpha = (t.life / 0.75).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: t.text,
          style: TextStyle(
            color: t.color.withValues(alpha: alpha),
            fontSize: 13,
            fontWeight: FontWeight.w900,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: alpha * 0.9),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(t.x * size.width - tp.width / 2, t.y * size.height - tp.height / 2),
      );
    }

    canvas.restore();
  }

  void _drawSkyAndCity(Canvas canvas, Size size, double horizon) {
    final skyRect = Rect.fromLTWH(0, 0, size.width, horizon);
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF070B18),
          Color(0xFF141E38),
          Color(0xFF282B4C),
          Color(0xFF7C3F38),
        ],
        stops: [0.0, 0.42, 0.76, 1.0],
      ).createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    // Bintang kecil di langit atas
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    const starSeeds = [
      (0.08, 0.14), (0.19, 0.28), (0.27, 0.11), (0.39, 0.22),
      (0.51, 0.09), (0.64, 0.25), (0.76, 0.13), (0.87, 0.29),
      (0.93, 0.17), (0.45, 0.32), (0.70, 0.35), (0.13, 0.38),
    ];
    for (var i = 0; i < starSeeds.length; i++) {
      final (sx, sy) = starSeeds[i];
      final twinkle = 0.4 + 0.6 * (0.5 + 0.5 * sin(elapsedSeconds * 2.2 + i * 1.7));
      starPaint.color = Colors.white.withValues(alpha: twinkle * 0.65);
      canvas.drawCircle(
        Offset(size.width * sx, horizon * sy),
        i.isEven ? 1.3 : 0.9,
        starPaint,
      );
    }

    // Cahaya matahari/bulan rendah di belakang kota
    final glowCenter = Offset(size.width * 0.5, horizon * 0.88);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFDA4AF).withValues(alpha: 0.38),
          const Color(0xFFFB923C).withValues(alpha: 0.18),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: glowCenter, radius: size.width * 0.42));
    canvas.drawCircle(glowCenter, size.width * 0.42, glowPaint);

    // Lapisan kota jauh (berkabut)
    final farCityPaint = Paint()..color = const Color(0xFF1F2640);
    const farHeights = [0.42, 0.68, 0.36, 0.80, 0.55, 0.72, 0.46, 0.84, 0.52, 0.66, 0.40];
    final farW = size.width / farHeights.length;
    for (var i = 0; i < farHeights.length; i++) {
      final bh = horizon * 0.54 * farHeights[i];
      canvas.drawRect(
        Rect.fromLTWH(i * farW, horizon - bh, farW + 1, bh),
        farCityPaint,
      );
    }

    // Lapisan kota depan (lebih gelap + jendela menyala)
    final nearCityPaint = Paint()..color = const Color(0xFF0E1525);
    final warmWindowPaint = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.55);
    final coolWindowPaint = Paint()..color = const Color(0xFF7DD3FC).withValues(alpha: 0.42);
    const nearHeights = [0.50, 0.74, 0.30, 0.62, 0.42, 0.28, 0.58, 0.76, 0.48];
    final nearW = size.width / nearHeights.length;
    for (var i = 0; i < nearHeights.length; i++) {
      final bx = i * nearW + 1;
      final bw = nearW - 3;
      final bh = horizon * 0.46 * nearHeights[i];
      final by = horizon - bh;
      canvas.drawRect(Rect.fromLTWH(bx, by, bw, bh), nearCityPaint);

      // Antena di beberapa gedung
      if (i == 1 || i == 3 || i == 7) {
        canvas.drawLine(
          Offset(bx + bw * 0.5, by),
          Offset(bx + bw * 0.5, by - 9),
          nearCityPaint..strokeWidth = 1.5,
        );
      }

      // Jendela kecil
      final cols = max(2, (bw / 9).floor());
      final rows = max(2, (bh / 10).floor());
      for (var r = 0; r < rows - 1; r++) {
        for (var c = 0; c < cols; c++) {
          if ((i + r * 3 + c * 5) % 4 == 0) {
            final wx = bx + 4 + c * ((bw - 8) / cols);
            final wy = by + 5 + r * ((bh - 8) / rows);
            canvas.drawRect(
              Rect.fromLTWH(wx, wy, 2.5, 3.2),
              (r + c).isEven ? warmWindowPaint : coolWindowPaint,
            );
          }
        }
      }
    }

    // Kabut tipis di garis cakrawala
    final mistRect = Rect.fromLTWH(0, horizon - 18, size.width, 28);
    final mistPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          const Color(0xFF94A3B8).withValues(alpha: 0.22),
          Colors.transparent,
        ],
      ).createShader(mistRect);
    canvas.drawRect(mistRect, mistPaint);
  }

  void _drawTerrainAndRoad(Canvas canvas, Size size, double horizon) {
    final groundRect = Rect.fromLTWH(0, horizon, size.width, size.height - horizon);
    final groundPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF1A2524),
          Color(0xFF142420),
          Color(0xFF0E1B18),
        ],
      ).createShader(groundRect);
    canvas.drawRect(groundRect, groundPaint);

    final topHalf = FpsGameMath.roadHalfWidthAt(0.34);
    final bottomHalf = FpsGameMath.roadHalfWidthAt(1.0);

    final topLeft = Offset(size.width * (0.5 - topHalf), horizon);
    final topRight = Offset(size.width * (0.5 + topHalf), horizon);
    final bottomRight = Offset(size.width * (0.5 + bottomHalf), size.height);
    final bottomLeft = Offset(size.width * (0.5 - bottomHalf), size.height);

    // Bahu jalan / trotoar luar
    final curbOffsetTop = size.width * 0.018;
    final curbOffsetBot = size.width * 0.042;
    final curbPath = Path()
      ..moveTo(topLeft.dx - curbOffsetTop, topLeft.dy)
      ..lineTo(topRight.dx + curbOffsetTop, topRight.dy)
      ..lineTo(bottomRight.dx + curbOffsetBot, bottomRight.dy)
      ..lineTo(bottomLeft.dx - curbOffsetBot, bottomLeft.dy)
      ..close();
    canvas.drawPath(curbPath, Paint()..color = const Color(0xFF334155));

    // Aspal jalan utama dengan gradasi perspektif
    final roadPath = Path()
      ..moveTo(topLeft.dx, topLeft.dy)
      ..lineTo(topRight.dx, topRight.dy)
      ..lineTo(bottomRight.dx, bottomRight.dy)
      ..lineTo(bottomLeft.dx, bottomLeft.dy)
      ..close();
    final roadPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF283244),
          Color(0xFF334155),
          Color(0xFF1E293B),
        ],
      ).createShader(Rect.fromLTWH(0, horizon, size.width, size.height - horizon));
    canvas.drawPath(roadPath, roadPaint);

    // Garis tengah putus-putus bergerak (efek berlari maju)
    const dashCount = 9;
    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < dashCount; i++) {
      final t1 = ((i + roadScroll) / dashCount).clamp(0.0, 1.0);
      final t2 = ((i + roadScroll + 0.46) / dashCount).clamp(0.0, 1.0);
      if (t2 <= t1) continue;
      // Kurva perspektif (garis makin cepat & panjang saat mendekat)
      final p1 = t1 * t1;
      final p2 = t2 * t2;
      final y1 = horizon + (size.height - horizon) * p1;
      final y2 = horizon + (size.height - horizon) * p2;
      dashPaint.strokeWidth = 1.4 + p2 * 3.0;
      canvas.drawLine(
        Offset(size.width * 0.5, y1),
        Offset(size.width * 0.5, y2),
        dashPaint,
      );
    }

    // Garis pembatas melintang samar yang bergerak
    final slabPaint = Paint()..color = Colors.white.withValues(alpha: 0.06);
    for (var i = 0; i < 6; i++) {
      final t = ((i + roadScroll) / 6).clamp(0.0, 1.0);
      final p = t * t;
      final yNorm = 0.34 + 0.66 * p;
      final hw = FpsGameMath.roadHalfWidthAt(yNorm);
      final yPx = size.height * yNorm;
      slabPaint.strokeWidth = 1.0 + p * 1.2;
      canvas.drawLine(
        Offset(size.width * (0.5 - hw), yPx),
        Offset(size.width * (0.5 + hw), yPx),
        slabPaint,
      );
    }

    // Tiang pagar pembatas jembatan di kiri & kanan (ikut bergerak)
    final railLinePaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 3.0;
    canvas.drawLine(topLeft, bottomLeft, railLinePaint);
    canvas.drawLine(topRight, bottomRight, railLinePaint);

    final postPaint = Paint()..color = const Color(0xFF94A3B8);
    final postCapPaint = Paint()..color = const Color(0xFFFDE047);
    for (var i = 0; i < 7; i++) {
      final t = ((i + roadScroll) / 7).clamp(0.0, 1.0);
      final p = t * t;
      final yNorm = 0.34 + 0.66 * p;
      final hw = FpsGameMath.roadHalfWidthAt(yNorm);
      final yPx = size.height * yNorm;
      final postH = 4.0 + p * 12.0;
      final postW = 2.0 + p * 3.5;

      for (final side in [-1.0, 1.0]) {
        final px = size.width * (0.5 + side * (hw + 0.008));
        canvas.drawRect(
          Rect.fromLTWH(px - postW / 2, yPx - postH, postW, postH),
          postPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(px - postW / 2, yPx - postH, postW, max(1.5, postH * 0.28)),
          postCapPaint,
        );
      }
    }
  }

  void _drawGatePair(Canvas canvas, Size size, _GatePair pair) {
    final halfW = FpsGameMath.roadHalfWidthAt(pair.y);
    final centerX = size.width * 0.5;
    final gateWidth = size.width * halfW;
    final gateHeight = 26.0 + (pair.y - 0.34) * 32.0;
    final topY = pair.y * size.height - gateHeight / 2;

    final leftRect = Rect.fromLTWH(
      centerX - gateWidth + 1,
      topY,
      gateWidth - 2,
      gateHeight,
    );
    final rightRect = Rect.fromLTWH(
      centerX + 1,
      topY,
      gateWidth - 2,
      gateHeight,
    );

    _drawSingleGate(canvas, leftRect, pair.leftGate);
    _drawSingleGate(canvas, rightRect, pair.rightGate);
  }

  void _drawSingleGate(Canvas canvas, Rect rect, _MathGate gate) {
    final isPos = gate.isPositive;
    final primary = isPos ? const Color(0xFF3B82F6) : const Color(0xFFEF4444);
    final light = isPos ? const Color(0xFF93C5FD) : const Color(0xFFFCA5A5);

    // Bayangan di bawah gerbang
    canvas.drawRect(
      Rect.fromLTWH(rect.left + 2, rect.bottom - 2, rect.width - 4, 5),
      _shadowPaint,
    );

    // Isi kaca bercahaya
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primary.withValues(alpha: 0.72),
          primary.withValues(alpha: 0.36),
        ],
      ).createShader(rect);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4));
    canvas.drawRRect(rrect, fillPaint);

    // Kilau diagonal halus
    final shinePath = Path()
      ..moveTo(rect.left + rect.width * 0.12, rect.top)
      ..lineTo(rect.left + rect.width * 0.34, rect.top)
      ..lineTo(rect.left + rect.width * 0.18, rect.bottom)
      ..lineTo(rect.left + rect.width * 0.02, rect.bottom)
      ..close();
    canvas.drawPath(
      shinePath,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );

    // Bingkai portal neon
    final borderPaint = Paint()
      ..color = light
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRRect(rrect, borderPaint);

    // Tiang kiri-kanan & balok atas
    final pillarPaint = Paint()..color = primary;
    final pw = max(3.5, rect.width * 0.055);
    canvas.drawRect(
      Rect.fromLTWH(rect.left - 1, rect.top - 2, pw, rect.height + 4),
      pillarPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.right - pw + 1, rect.top - 2, pw, rect.height + 4),
      pillarPaint,
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: gate.label,
        style: TextStyle(
          color: Colors.white,
          fontSize: (rect.height * 0.56).clamp(12.0, 22.0),
          fontWeight: FontWeight.w900,
          shadows: [
            Shadow(color: primary.withValues(alpha: 0.9), blurRadius: 8),
            const Shadow(color: Colors.black87, offset: Offset(0, 1.5), blurRadius: 2),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width);

    textPainter.paint(
      canvas,
      Offset(
        rect.center.dx - textPainter.width / 2,
        rect.center.dy - textPainter.height / 2,
      ),
    );
  }

  void _drawBarrel(Canvas canvas, Size size, _UpgradeBarrel barrel) {
    final center = Offset(barrel.x * size.width, barrel.y * size.height);
    final scale = (0.58 + (barrel.y - 0.34) * 1.05).clamp(0.58, 1.3);
    final w = 24 * scale;
    final h = 28 * scale;
    final rect = Rect.fromCenter(center: center, width: w, height: h);

    // Bayangan dasar
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + h * 0.48),
        width: w * 1.15,
        height: h * 0.30,
      ),
      _shadowPaint,
    );

    // Badan silinder 3D
    final bodyPaint = barrel.hitFlash > 0
        ? _flashPaint
        : (Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0xFF92400E),
              Color(0xFFF59E0B),
              Color(0xFFD97706),
              Color(0xFF78350F),
            ],
          ).createShader(rect));
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(5 * scale)),
      bodyPaint,
    );

    // Tutup atas silinder
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, rect.top + 3 * scale),
        width: w,
        height: 6.5 * scale,
      ),
      Paint()..color = const Color(0xFFFDE68A),
    );

    // Sabuk bahaya atas & bawah
    final bandPaint = Paint()..color = const Color(0xFF1E293B);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(center.dx, center.dy - h * 0.16), width: w, height: 3 * scale),
      bandPaint,
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(center.dx, center.dy + h * 0.18), width: w, height: 3 * scale),
      bandPaint,
    );

    // Ikon petir / upgrade kecil di tengah
    final boltPath = Path()
      ..moveTo(center.dx + 2 * scale, center.dy - 6 * scale)
      ..lineTo(center.dx - 3.5 * scale, center.dy + 0.5 * scale)
      ..lineTo(center.dx + 0.5 * scale, center.dy + 0.5 * scale)
      ..lineTo(center.dx - 2 * scale, center.dy + 6 * scale)
      ..lineTo(center.dx + 3.5 * scale, center.dy - 0.5 * scale)
      ..lineTo(center.dx - 0.5 * scale, center.dy - 0.5 * scale)
      ..close();
    canvas.drawPath(boltPath, Paint()..color = const Color(0xFFFEF08A));

    _drawHealthBar(
      canvas,
      center,
      w * 1.25,
      h / 2 + 8,
      barrel.health,
      barrel.maxHealth,
    );
  }

  /// Menggambar zombie humanoid lengkap (bayangan, kaki berjalan, tubuh, tangan terentang, kepala).
  void _drawZombie(Canvas canvas, Size size, _ZombieEnemy enemy) {
    final footCenter = Offset(enemy.x * size.width, enemy.y * size.height);
    final depthScale = (0.55 + (enemy.y - 0.34) * 1.25).clamp(0.55, 1.45);
    final typeScale = enemy.isBoss ? 2.05 : (enemy.isTank ? 1.28 : 1.0);
    final s = depthScale * typeScale;

    final walk = sin(elapsedSeconds * (enemy.isBoss ? 6.5 : 10.5) + enemy.phase);
    final sway = sin(elapsedSeconds * 5.0 + enemy.phase) * 1.4 * s;
    final flash = enemy.hitFlash > 0;

    // Aura bahaya untuk Boss Zombie
    if (enemy.isBoss) {
      final pulse = 0.25 + 0.15 * sin(elapsedSeconds * 6);
      canvas.drawOval(
        Rect.fromCenter(
          center: footCenter,
          width: 34 * s,
          height: 11 * s,
        ),
        Paint()..color = const Color(0xFF9333EA).withValues(alpha: pulse),
      );
    }

    // 1. Bayangan di tanah
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(footCenter.dx, footCenter.dy + 1 * s),
        width: 14 * s,
        height: 5.5 * s,
      ),
      _shadowPaint,
    );

    // 2. Kaki berjalan (shamble)
    final legSpread = 3.0 * s;
    final leftLegSwing = walk * 3.0 * s;
    final rightLegSwing = -walk * 3.0 * s;
    final hipY = footCenter.dy - 7.5 * s;

    final legPaint = flash ? _flashPaint : _zombiePantsPaint;
    final leftFoot = Offset(footCenter.dx - legSpread, footCenter.dy + leftLegSwing * 0.45);
    final rightFoot = Offset(footCenter.dx + legSpread, footCenter.dy + rightLegSwing * 0.45);

    canvas.drawLine(
      Offset(footCenter.dx - legSpread * 0.7, hipY),
      leftFoot,
      legPaint..strokeWidth = 3.4 * s..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(footCenter.dx + legSpread * 0.7, hipY),
      rightFoot,
      legPaint..strokeWidth = 3.4 * s..strokeCap = StrokeCap.round,
    );

    // 3. Badan / Torso
    final torsoCenter = Offset(footCenter.dx + sway * 0.5, footCenter.dy - 13.5 * s);
    final torsoW = (enemy.isTank || enemy.isBoss ? 13.5 : 10.5) * s;
    final torsoH = 11.5 * s;
    final torsoPaint = flash
        ? _flashPaint
        : (enemy.isBoss
            ? _bossMusclePaint
            : (enemy.isTank ? _tankArmorPaint : _zombieShirtPaint));

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: torsoCenter, width: torsoW, height: torsoH),
        Radius.circular(3.5 * s),
      ),
      torsoPaint,
    );

    // Detail dada / urat bercahaya boss
    if (enemy.isBoss && !flash) {
      canvas.drawLine(
        Offset(torsoCenter.dx, torsoCenter.dy - 4 * s),
        Offset(torsoCenter.dx - 3 * s, torsoCenter.dy + 2 * s),
        _bossVeinPaint,
      );
      canvas.drawLine(
        Offset(torsoCenter.dx, torsoCenter.dy - 4 * s),
        Offset(torsoCenter.dx + 3 * s, torsoCenter.dy + 2 * s),
        _bossVeinPaint,
      );
    }

    // 4. Lengan zombie terentang ke depan (arah pemain)
    final skinPaint = flash
        ? _flashPaint
        : (enemy.isBoss
            ? _bossSkinPaint
            : (enemy.isTank ? _tankSkinPaint : _zombieSkinPaint));
    final armY = torsoCenter.dy - 2.0 * s;
    final reachL = (6.5 + sin(elapsedSeconds * 8 + enemy.phase) * 1.6) * s;
    final reachR = (6.5 - sin(elapsedSeconds * 8 + enemy.phase) * 1.6) * s;

    canvas.drawLine(
      Offset(torsoCenter.dx - torsoW * 0.48, armY),
      Offset(torsoCenter.dx - torsoW * 0.56, armY + reachL),
      skinPaint..strokeWidth = (enemy.isTank || enemy.isBoss ? 3.8 : 2.8) * s..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(torsoCenter.dx + torsoW * 0.48, armY),
      Offset(torsoCenter.dx + torsoW * 0.56, armY + reachR),
      skinPaint..strokeWidth = (enemy.isTank || enemy.isBoss ? 3.8 : 2.8) * s..strokeCap = StrokeCap.round,
    );

    // 5. Kepala zombie
    final headCenter = Offset(torsoCenter.dx + sway * 0.3, torsoCenter.dy - 8.2 * s);
    final headR = (enemy.isBoss ? 5.6 : 4.8) * s;
    canvas.drawCircle(headCenter, headR, skinPaint);

    // Rambut / tengkorak gelap di bagian atas kepala
    if (!flash) {
      final capPaint = enemy.isBoss ? _bossMusclePaint : _zombieSkinDarkPaint;
      canvas.drawArc(
        Rect.fromCircle(center: headCenter, radius: headR),
        pi,
        pi,
        true,
        capPaint,
      );

      // Mata menyala menghadap pemain
      final eyePaint = enemy.isBoss ? _bossEyePaint : _zombieEyePaint;
      final eyeOffsetX = headR * 0.38;
      final eyeOffsetY = headR * 0.12;
      final eyeR = max(1.1, headR * 0.22);
      canvas.drawCircle(
        Offset(headCenter.dx - eyeOffsetX, headCenter.dy + eyeOffsetY),
        eyeR,
        eyePaint,
      );
      canvas.drawCircle(
        Offset(headCenter.dx + eyeOffsetX, headCenter.dy + eyeOffsetY),
        eyeR,
        eyePaint,
      );

      // Mulut zombie kecil
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(headCenter.dx, headCenter.dy + headR * 0.56),
          width: headR * 0.65,
          height: max(1.0, headR * 0.22),
        ),
        Paint()..color = const Color(0xFF1F2937),
      );
    }

    // 6. Bar HP
    if (enemy.maxHealth > 1) {
      _drawHealthBar(
        canvas,
        Offset(headCenter.dx, headCenter.dy - headR),
        (enemy.isBoss ? 24 : 18) * s,
        7,
        enemy.health,
        enemy.maxHealth,
      );
    }
  }

  void _drawHealthBar(
    Canvas canvas,
    Offset anchor,
    double width,
    double offsetY,
    int health,
    int maxHealth,
  ) {
    final ratio = (health / maxHealth).clamp(0.0, 1.0);
    final bgRect = Rect.fromLTWH(anchor.dx - width / 2, anchor.dy - offsetY, width, 4.5);
    final fillColor = ratio > 0.55
        ? const Color(0xFF22C55E)
        : (ratio > 0.28 ? const Color(0xFFFACC15) : const Color(0xFFEF4444));
    canvas.drawRRect(
      RRect.fromRectAndRadius(bgRect, const Radius.circular(2.5)),
      _hpBgPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(bgRect.left, bgRect.top, bgRect.width * ratio, bgRect.height),
        const Radius.circular(2.5),
      ),
      Paint()..color = fillColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bgRect, const Radius.circular(2.5)),
      _hpBorderPaint,
    );
  }

  void _drawBullets(Canvas canvas, Size size) {
    for (final bullet in bullets) {
      final head = Offset(bullet.x * size.width, bullet.y * size.height);
      final tail = Offset(
        bullet.x * size.width - bullet.vx * 18,
        bullet.y * size.height + 14,
      );

      final glowColor = bullet.level >= 4
          ? const Color(0xFFF97316)
          : (bullet.level >= 3 ? const Color(0xFFFACC15) : const Color(0xFF38BDF8));

      canvas.drawLine(
        head,
        tail,
        Paint()
          ..color = glowColor.withValues(alpha: 0.72)
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        head,
        Offset(head.dx, head.dy + 7),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawSoldierSquad(Canvas canvas, Size size) {
    if (squadCount <= 0) return;

    final center = Offset(playerX * size.width, size.height * 0.855);
    final visibleSoldiers = min(40, squadCount);

    // Kumpulkan posisi seluruh prajurit dalam formasi cincin
    final soldiers = <({Offset pos, bool isLeader, double phase})>[
      (pos: center, isLeader: true, phase: 0.0),
    ];

    var ring = 1;
    while (soldiers.length < visibleSoldiers) {
      final capacity = ring * 6;
      final ringRadius = ring * 15.5;
      for (var i = 0; i < capacity && soldiers.length < visibleSoldiers; i++) {
        final angle = (2 * pi * i) / capacity;
        final pos = Offset(
          center.dx + cos(angle) * ringRadius,
          center.dy + sin(angle) * (ringRadius * 0.56),
        );
        soldiers.add((
          pos: pos,
          isLeader: false,
          phase: soldiers.length * 0.85,
        ));
      }
      ring++;
    }

    // Urutkan dari belakang (y kecil) ke depan (y besar) agar tumpang-tindih natural
    soldiers.sort((a, b) => a.pos.dy.compareTo(b.pos.dy));

    for (var i = 0; i < soldiers.length; i++) {
      final soldier = soldiers[i];
      // Tampilkan kilatan tembakan pada pemimpin & beberapa prajurit baris depan
      final showFlash = muzzleFlashActive && (soldier.isLeader || i < 4);
      _drawSingleSoldier(
        canvas,
        soldier.pos,
        isLeader: soldier.isLeader,
        phase: soldier.phase,
        showMuzzleFlash: showFlash,
      );
    }

    // Lencana jumlah pasukan di atas formasi
    final badgeTop = center.dy - (ring * 9.0) - 28;
    final badgeText = '×$squadCount';
    final badgePainter = TextPainter(
      text: TextSpan(
        text: badgeText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final pillRect = Rect.fromCenter(
      center: Offset(center.dx, badgeTop),
      width: badgePainter.width + 18,
      height: 20,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(10)),
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.86),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(10)),
      Paint()
        ..color = const Color(0xFF38BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    badgePainter.paint(
      canvas,
      Offset(
        pillRect.center.dx - badgePainter.width / 2,
        pillRect.center.dy - badgePainter.height / 2,
      ),
    );
  }

  /// Menggambar prajurit manusia kecil lengkap (bayangan, kaki berlari, ransel, rompi, senapan, helm).
  void _drawSingleSoldier(
    Canvas canvas,
    Offset footPos, {
    required bool isLeader,
    required double phase,
    required bool showMuzzleFlash,
  }) {
    final s = isLeader ? 1.18 : 1.0;
    final run = sin(elapsedSeconds * 15.0 + phase);
    final bob = run.abs() * 1.4 * s;

    // 1. Lingkaran penanda halus untuk pemimpin
    if (isLeader) {
      canvas.drawOval(
        Rect.fromCenter(
          center: footPos,
          width: 22 * s,
          height: 8.5 * s,
        ),
        Paint()
          ..color = const Color(0xFFFACC15).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // 2. Bayangan kontak di aspal
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(footPos.dx, footPos.dy + 1 * s),
        width: 13 * s,
        height: 5.0 * s,
      ),
      _shadowPaint,
    );

    // 3. Kaki berlari (2 kaki + sepatu bot gelap)
    final hipY = footPos.dy - 7.0 * s - bob * 0.4;
    final leftFoot = Offset(footPos.dx - 2.8 * s, footPos.dy + run * 3.0 * s);
    final rightFoot = Offset(footPos.dx + 2.8 * s, footPos.dy - run * 3.0 * s);

    canvas.drawLine(
      Offset(footPos.dx - 2.3 * s, hipY),
      leftFoot,
      _pantsPaint..strokeWidth = 3.2 * s..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(footPos.dx + 2.3 * s, hipY),
      rightFoot,
      _pantsPaint..strokeWidth = 3.2 * s..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(leftFoot, 1.9 * s, _bootPaint);
    canvas.drawCircle(rightFoot, 1.9 * s, _bootPaint);

    // 4. Senapan diarahkan ke depan (ke atas menuju zombie)
    final gunBase = Offset(footPos.dx + 5.2 * s, footPos.dy - 11.5 * s - bob);
    final gunTip = Offset(gunBase.dx, gunBase.dy - 13.5 * s);
    canvas.drawLine(
      gunBase,
      gunTip,
      _gunPaint..strokeWidth = 2.8 * s..strokeCap = StrokeCap.square,
    );
    canvas.drawLine(
      Offset(gunBase.dx, gunBase.dy - 6.0 * s),
      gunTip,
      _gunMetalPaint..strokeWidth = 1.6 * s,
    );

    // Kilatan tembakan (muzzle flash)
    if (showMuzzleFlash) {
      canvas.drawCircle(Offset(gunTip.dx, gunTip.dy - 2.0 * s), 4.6 * s, _muzzleOuterPaint);
      canvas.drawCircle(Offset(gunTip.dx, gunTip.dy - 2.0 * s), 2.3 * s, _muzzleInnerPaint);
    }

    // 5. Badan / Rompi taktis
    final torsoCenter = Offset(footPos.dx, footPos.dy - 12.8 * s - bob);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: torsoCenter, width: 10.6 * s, height: 10.2 * s),
        Radius.circular(3.2 * s),
      ),
      isLeader ? _leaderVestPaint : _soldierVestPaint,
    );

    // Bahu & lengan memegang senapan
    canvas.drawCircle(
      Offset(torsoCenter.dx - 5.2 * s, torsoCenter.dy - 2.0 * s),
      2.6 * s,
      isLeader ? _leaderVestPaint : _soldierShoulderPaint,
    );
    canvas.drawCircle(
      Offset(torsoCenter.dx + 5.2 * s, torsoCenter.dy - 2.0 * s),
      2.6 * s,
      isLeader ? _leaderVestPaint : _soldierShoulderPaint,
    );

    // Ransel taktis kecil di punggung (karena terlihat dari belakang)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(torsoCenter.dx, torsoCenter.dy + 0.4 * s),
          width: 6.4 * s,
          height: 6.2 * s,
        ),
        Radius.circular(1.6 * s),
      ),
      _bootPaint,
    );

    // 6. Kepala (sedikit kulit leher/telinga terlihat) + Helm taktis
    final headCenter = Offset(torsoCenter.dx, torsoCenter.dy - 7.8 * s);
    canvas.drawCircle(headCenter, 4.4 * s, _skinPaint);
    canvas.drawArc(
      Rect.fromCircle(center: headCenter, radius: 4.8 * s),
      pi - 0.18,
      pi + 0.36,
      true,
      isLeader ? _leaderHelmetPaint : _soldierHelmetPaint,
    );
    // Kilau helm
    canvas.drawArc(
      Rect.fromCircle(center: Offset(headCenter.dx - 0.8 * s, headCenter.dy - 1.0 * s), radius: 2.8 * s),
      pi + 0.35,
      1.2,
      false,
      _soldierHelmetHighlight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * s
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _LastWarScenePainter oldDelegate) {
    return true;
  }
}
