import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/game/domain/fps_game_math.dart';
import 'package:digistore/features/game/presentation/game_entities.dart';
import 'package:digistore/features/game/presentation/game_sprites.dart';
import 'package:digistore/features/game/presentation/survival_scene_painter.dart';
import 'package:digistore/features/rewards/data/points_repository.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';
import 'package:digistore/features/rewards/presentation/points_progress.dart';

class SurvivalGameScreen extends StatefulWidget {
  final bool isActive;

  /// Poin pemain; null jika belum masuk atau belum dimuat.
  final PointsWallet? wallet;

  /// Pencatat waktu main untuk hadiah poin.
  final PlayTimeRecorder? recorder;

  const SurvivalGameScreen({
    super.key,
    required this.isActive,
    this.wallet,
    this.recorder,
  });

  @override
  State<SurvivalGameScreen> createState() => _SurvivalGameScreenState();
}

class _SurvivalGameScreenState extends State<SurvivalGameScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin
    implements GameScene {
  static const double _horizonY = 0.34;
  static const double _playerLineY = 0.85;
  static const int _maxParticles = 90;

  /// Kecepatan pasukan meluncur ke jalur tujuan; makin besar makin sigap.
  static const double _laneGlide = 13;

  /// Kemiringan HP (radian) yang memindahkan pasukan ke jalur sebelah.
  static const double _tiltToSwitch = 0.16;

  final Random _random = Random();
  StreamSubscription<GyroscopeEvent>? _gyroSubscription;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  GameSprites? _sprites;
  SurvivalScenePainter? _painter;

  /// Memicu gambar ulang adegan saja, tanpa membangun ulang widget.
  final ValueNotifier<int> _frame = ValueNotifier(0);
  bool _loadingSprites = false;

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
  int _waveCounter = 0;

  int _secondsRemaining = 60;
  int _score = 0;
  int _squadCount = 3;
  int _peakSquad = 3;
  int _weaponLevel = 1;
  int _lane = -1;
  int _lastSpawnLane = 0;
  int _spawnStreak = 0;
  double _playerX = _laneX(-1);
  double _tilt = 0;
  DateTime? _lastGyro;
  String? _statusBanner;
  int? _bannerWeapon;

  final List<ZombieEnemy> _enemies = [];
  final List<GatePair> _gatePairs = [];
  final List<UpgradeBarrel> _barrels = [];
  final List<Bullet> _bullets = [];
  final List<Particle> _particles = [];
  final List<FloatingText> _floatingTexts = [];
  final List<Explosion> _explosions = [];
  final List<FallenZombie> _fallen = [];
  final List<RoadStain> _stains = [];

  @override
  double get playerX => _playerX;
  @override
  int get squadCount => _squadCount;
  @override
  int get weaponLevel => _weaponLevel;
  @override
  double get elapsedSeconds => _elapsedSeconds;
  @override
  bool get muzzleFlashActive => _muzzleFlashTimer > 0;
  @override
  List<ZombieEnemy> get enemies => _enemies;
  @override
  List<GatePair> get gatePairs => _gatePairs;
  @override
  List<UpgradeBarrel> get barrels => _barrels;
  @override
  List<Bullet> get bullets => _bullets;
  @override
  List<Particle> get particles => _particles;
  @override
  List<FloatingText> get floatingTexts => _floatingTexts;
  @override
  List<Explosion> get explosions => _explosions;
  @override
  List<FallenZombie> get fallen => _fallen;
  @override
  List<RoadStain> get stains => _stains;

  /// Getaran berupa ayunan yang mereda, bukan lompatan acak tiap frame.
  @override
  Offset get shakeOffset {
    if (_screenShakeTimer <= 0) return Offset.zero;
    final strength =
        _screenShakeIntensity * (_screenShakeTimer / 0.25).clamp(0.0, 1.0);
    return Offset(
      sin(_elapsedSeconds * 71) * strength * 0.8,
      sin(_elapsedSeconds * 57 + 1) * strength * 0.5,
    );
  }

  static double _laneX(int lane) =>
      FpsGameMath.roadX(lane * FpsGameMath.laneCenter, _playerLineY);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onFrame);
    if (widget.isActive) {
      _startGyro();
      _loadSprites();
    }
  }

  @override
  void didUpdateWidget(covariant SurvivalGameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.wallet;
    final after = widget.wallet;
    if (before != null && after != null && after.earned > before.earned) {
      _showBanner('+${after.earned - before.earned} POIN BELANJA!');
      HapticFeedback.heavyImpact();
    }
    if (oldWidget.isActive == widget.isActive) return;

    if (widget.isActive) {
      _startGyro();
      _loadSprites();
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
    _ticker.dispose();
    _frame.dispose();
    unawaited(widget.recorder?.flush());
    _stopGyro();
    _sprites?.dispose();
    super.dispose();
  }

  /// Gambar baru dimuat saat tab Game pertama kali dibuka.
  Future<void> _loadSprites() async {
    if (_sprites != null || _loadingSprites) return;
    _loadingSprites = true;
    try {
      final sprites = await GameSprites.load();
      if (!mounted) {
        sprites.dispose();
        return;
      }
      setState(() {
        _sprites = sprites;
        _painter = SurvivalScenePainter(
          sprites: sprites,
          scene: this,
          repaint: _frame,
        );
      });
    } finally {
      _loadingSprites = false;
    }
  }

  void _startGyro() {
    if (_gyroSubscription != null) return;

    try {
      _lastGyro = null;
      _gyroSubscription = gyroscopeEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(
        (event) {
          if (!mounted ||
              !widget.isActive ||
              !_started ||
              _gameOver ||
              !_appInForeground) {
            return;
          }

          final last = _lastGyro;
          _lastGyro = event.timestamp;
          if (last == null) return;
          final dt = event.timestamp.difference(last).inMicroseconds / 1e6;
          if (dt <= 0 || dt > 0.5) return;

          // Kecepatan putar dijumlahkan menjadi sudut miring. Sudutnya pelan-
          // pelan kembali ke nol supaya kesalahan sensor tidak menumpuk.
          final speed = event.y.abs() < 0.05 ? 0.0 : event.y;
          _tilt = ((_tilt + speed * dt) * (1 - dt * 0.12)).clamp(-0.5, 0.5);
          if (_tilt > _tiltToSwitch) _setLane(1);
          if (_tilt < -_tiltToSwitch) _setLane(-1);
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
    _ticker.stop();
    unawaited(widget.recorder?.flush());
  }

  void _resumeLoop() {
    if (!_started || _gameOver || !widget.isActive || !_appInForeground) {
      return;
    }

    if (_ticker.isActive) return;
    _lastTick = Duration.zero;
    unawaited(widget.recorder?.start());
    _ticker.start();
  }

  void _onFrame(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    // Dibatasi supaya jeda sesaat tidak membuat musuh melompat.
    if (dt > 0) _onTick(min(dt, 0.05));
  }

  double _squadRadius() {
    return (0.048 + sqrt(_squadCount) * 0.008).clamp(0.048, 0.13);
  }

  void _showBanner(String text, {int? weapon}) {
    _statusBanner = text;
    _bannerWeapon = weapon;
    _bannerTimer = weapon == null ? 1.25 : 2.0;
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
        Particle(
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

  /// Zombie tumbang, meninggalkan noda, dan meledak bila bos.
  void _defeatZombie(ZombieEnemy enemy) {
    _fallen.add(
      FallenZombie(
        lateral: enemy.lateral,
        y: enemy.y,
        isBoss: enemy.isBoss,
        isTank: enemy.isTank,
        phase: enemy.phase,
        direction: _random.nextBool() ? 1 : -1,
      ),
    );
    if (_stains.length >= 24) _stains.removeAt(0);
    _stains.add(
      RoadStain(
        lateral: enemy.lateral,
        y: enemy.y,
        size: enemy.isBoss ? 1.5 : (enemy.isTank ? 0.9 : 0.55),
        angle: _random.nextDouble() * 2 * pi,
        color: enemy.isBoss ? const Color(0xFF7A1F8F) : const Color(0xFF3F6B1E),
      ),
    );
    if (enemy.isBoss) {
      _explosions.add(Explosion(lateral: enemy.lateral, y: enemy.y, size: 2.6));
      HapticFeedback.heavyImpact();
    }
  }

  void _spawnFloatingText({
    required double x,
    required double y,
    required String text,
    required Color color,
  }) {
    _floatingTexts.add(
      FloatingText(x: x, y: y, text: text, color: color, life: 0.75),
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
      _waveCounter = 0;
      _secondsRemaining = 60;
      _score = 0;
      _squadCount = 3;
      _peakSquad = 3;
      _weaponLevel = 1;
      _lane = _random.nextBool() ? 1 : -1;
      _playerX = _laneX(_lane);
      _tilt = 0;
      _spawnStreak = 0;
      _statusBanner = null;

      _enemies.clear();
      _gatePairs.clear();
      _barrels.clear();
      _bullets.clear();
      _particles.clear();
      _floatingTexts.clear();
      _explosions.clear();
      _fallen.clear();
      _stains.clear();
      _bannerWeapon = null;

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

    widget.recorder?.add(dt);
    final before = _hudState;
    _advance(dt);
    _frame.value++;
    // Widget hanya dibangun ulang bila angka atau pesan di layar berubah.
    if (_hudState != before) setState(() {});

    if (_gameOver) {
      _pauseLoop();
    }
  }

  Object get _hudState => (
        _squadCount,
        _score,
        _weaponLevel,
        _secondsRemaining,
        _statusBanner,
        _bannerWeapon,
        _gameOver,
      );

  void _advance(double dt) {
    _elapsedSeconds += dt;
    _playerX += (_laneX(_lane) - _playerX) * (1 - exp(-_laneGlide * dt));

    final remaining = max(0, 60 - _elapsedSeconds.floor());
    _secondsRemaining = remaining;

    if (_bannerTimer > 0) {
      _bannerTimer -= dt;
      if (_bannerTimer <= 0) _statusBanner = null;
    }
    if (_muzzleFlashTimer > 0) {
      _muzzleFlashTimer = max(0, _muzzleFlashTimer - dt);
    }
    if (_screenShakeTimer > 0) {
      _screenShakeTimer = max(0, _screenShakeTimer - dt);
    }

    // 1. Tembakan otomatis dari pasukan
    _fireAccumulator += dt;
    final fireInterval = (0.30 - (_weaponLevel - 1) * 0.045).clamp(
      0.14,
      0.30,
    );
    // Tahan tembakan selagi menyeberang supaya peluru tidak lewat tengah.
    final inLane = (_playerX - _laneX(_lane)).abs() < 0.05;
    if (inLane && _fireAccumulator >= fireInterval) {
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

    for (final e in _explosions) {
      e.age += dt;
      e.y += FpsGameMath.groundSpeedAt(e.y) * dt;
    }
    _explosions.removeWhere((e) => e.age >= Explosion.duration);

    for (final f in _fallen) {
      f.age += dt;
      f.y += FpsGameMath.groundSpeedAt(f.y) * dt;
    }
    _fallen.removeWhere((f) => f.age >= FallenZombie.duration);

    for (final s in _stains) {
      s.life -= dt;
      s.y += FpsGameMath.groundSpeedAt(s.y) * dt;
    }
    _stains.removeWhere((s) => s.life <= 0 || s.y > 1.1);

    for (final pair in _gatePairs) {
      for (final gate in [pair.leftGate, pair.rightGate]) {
        if (gate.hitFlash > 0) gate.hitFlash = max(0, gate.hitFlash - dt);
      }
    }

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
      _bullets.add(
        Bullet(
          lateral: _lane * FpsGameMath.laneCenter + offset * 2.4,
          y: _playerLineY - 0.045,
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
      // Barel di jalur seberang zombie: pemain memilih mana yang didahulukan.
      _barrels.add(_createBarrel(y: _horizonY + 0.03, lane: -_lastSpawnLane));
    } else {
      _spawnZombieCluster(
        y: _horizonY,
        count: 5 + (_waveCounter ~/ 4),
        isBossWave: false,
      );
    }
  }

  GatePair _createGatePair({required double y}) {
    final leftPositive = _random.nextBool();
    MathGate buildPositiveGate() {
      if (_random.nextDouble() < 0.28 && _squadCount <= 35) {
        return MathGate(operator: GateOperator.multiply, value: 2);
      }
      return MathGate(
        operator: GateOperator.add,
        value: 2 + _random.nextInt(5),
      );
    }

    MathGate buildNegativeGate() {
      return MathGate(
        operator: GateOperator.subtract,
        value: 2 + _random.nextInt(5),
      );
    }

    return GatePair(
      y: y,
      leftGate: leftPositive ? buildPositiveGate() : buildNegativeGate(),
      rightGate: leftPositive ? buildNegativeGate() : buildPositiveGate(),
    );
  }

  UpgradeBarrel _createBarrel({required double y, required int lane}) {
    final hp = 4 + (_weaponLevel * 3);
    return UpgradeBarrel(
      lateral: lane * FpsGameMath.laneCenter,
      y: y,
      health: hp,
      maxHealth: hp,
    );
  }

  /// Jalur acak, tetapi tidak lebih dari dua kali berturut-turut sama.
  int _nextSpawnLane() {
    var lane = _random.nextBool() ? 1 : -1;
    if (lane == _lastSpawnLane && _spawnStreak >= 2) lane = -lane;
    _spawnStreak = lane == _lastSpawnLane ? _spawnStreak + 1 : 1;
    return _lastSpawnLane = lane;
  }

  void _spawnZombieCluster({
    required double y,
    required int count,
    required bool isBossWave,
  }) {
    final lane = _nextSpawnLane();
    if (isBossWave) {
      final bossHp = 22 + (_waveCounter * 2);
      _enemies.add(
        ZombieEnemy(
          lateral: lane * 0.54,
          y: y,
          health: bossHp,
          maxHealth: bossHp,
          speed: 0.68,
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
      // Tiga berjajar di dalam jalurnya, sedikit diacak.
      final column = (i % 3 - 1) * 0.17 + (_random.nextDouble() - 0.5) * 0.08;
      final isTank = _random.nextDouble() < 0.22;
      final hp = isTank ? 4 : 1 + (_waveCounter ~/ 12);
      _enemies.add(
        ZombieEnemy(
          lateral: lane * FpsGameMath.laneCenter + column,
          y: spawnY,
          health: hp,
          maxHealth: hp,
          speed: (isTank ? 0.90 : 1.10) + _random.nextDouble() * 0.14,
          power: isTank ? 3 : 1,
          isBoss: false,
          isTank: isTank,
          phase: _random.nextDouble() * 2 * pi,
        ),
      );
    }
  }

  void _updateBullets(double dt) {
    final bulletsToRemove = <Bullet>{};

    for (final bullet in _bullets) {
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
            _defeatZombie(enemy);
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
            _explosions.add(
                Explosion(lateral: barrel.lateral, y: barrel.y, size: 1.7));
            HapticFeedback.mediumImpact();
            _triggerShake(3.2, 0.18);
            if (_weaponLevel < 4) {
              _weaponLevel++;
              _showBanner(
                '${weaponName(_weaponLevel).toUpperCase()} • LV.$_weaponLevel',
                weapon: _weaponLevel,
              );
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
    final passedPairs = <GatePair>[];

    for (final pair in _gatePairs) {
      pair.y += FpsGameMath.groundSpeedAt(pair.y) * dt;
      if (pair.y >= _playerLineY) {
        final chosenGate = _lane < 0 ? pair.leftGate : pair.rightGate;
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
          HapticFeedback.mediumImpact();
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
      barrel.y += FpsGameMath.groundSpeedAt(barrel.y) * dt;
    }
    _barrels.removeWhere((b) => b.y >= _playerLineY + 0.04);
  }

  void _updateEnemies(double dt) {
    final reachedEnemies = <ZombieEnemy>[];
    final squadHalfW = _squadRadius();

    for (final enemy in _enemies) {
      enemy.y += FpsGameMath.groundSpeedAt(enemy.y) * enemy.speed * dt;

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
        if (directHit) HapticFeedback.lightImpact();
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
    final x = localPosition.dx / size.width;
    // Jari yang diam tepat di garis tengah tidak membuat pasukan bolak-balik.
    if (x < 0.48) _setLane(-1);
    if (x > 0.52) _setLane(1);
    _tilt = 0;
  }

  void _setLane(int lane) {
    if (_lane == lane) return;
    _lane = lane;
    HapticFeedback.selectionClick();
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
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanDown: (details) =>
                                _movePlayer(details.localPosition, gameSize),
                            onPanUpdate: (details) =>
                                _movePlayer(details.localPosition, gameSize),
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _painter,
                                willChange: _painter != null,
                                child: const SizedBox.expand(),
                              ),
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
                                        const Color(0xFF0F172A)
                                            .withValues(alpha: 0.92),
                                        const Color(0xFF1E293B)
                                            .withValues(alpha: 0.92),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: DigiTheme.accent,
                                      width: 1.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: DigiTheme.accent
                                            .withValues(alpha: 0.35),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_bannerWeapon != null) ...[
                                        const Text(
                                          'SENJATA BARU',
                                          style: TextStyle(
                                            color: Color(0xFFFFD24A),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 1.4,
                                          ),
                                        ),
                                        Image.asset(
                                          weaponAsset(_bannerWeapon!),
                                          width: 170,
                                          height: 85,
                                        ),
                                      ],
                                      Text(
                                        _statusBanner!,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.7,
                                        ),
                                      ),
                                    ],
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
                        ? 'Ketuk kiri/kanan atau miringkan HP • Tembak gerbang merah'
                        : 'Ketuk kiri/kanan • Tembak gerbang merah',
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
                  loading: _sprites == null,
                  wallet: widget.wallet,
                  onStart: _startGame,
                ),
              ),
          ],
        ),
      ),
    );
  }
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
              image: weaponAsset(weaponLevel),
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
  final IconData? icon;
  final String? image;
  final String label;
  final String value;
  final Color valueColor;

  const _HudItem({
    this.icon,
    this.image,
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
              if (icon != null) ...[
                Icon(icon, size: 11, color: valueColor.withValues(alpha: 0.9)),
                const SizedBox(width: 3),
              ],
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
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (image != null) ...[
                Flexible(child: Image.asset(image!, height: 18)),
                const SizedBox(width: 3),
              ],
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
  final bool loading;
  final PointsWallet? wallet;
  final VoidCallback onStart;

  const _GameOverlay({
    required this.gameOver,
    required this.victory,
    required this.score,
    required this.peakSquad,
    required this.loading,
    required this.wallet,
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
      child: SingleChildScrollView(
        child: Container(
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(20),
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
              SizedBox(
                height: 190,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 170,
                      height: 170,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            accentColor.withValues(alpha: 0.55),
                            accentColor.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                    Image.asset('assets/game/hero.webp', height: 190),
                    if (gameOver)
                      Positioned(
                        right: 34,
                        bottom: 6,
                        child: Icon(
                          victory
                              ? Icons.shield_rounded
                              : Icons.dangerous_rounded,
                          size: 44,
                          color: accentColor,
                        ),
                      ),
                  ],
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
              if (!gameOver) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (var level = 1; level <= 4; level++)
                      Expanded(
                        child: Column(
                          children: [
                            Image.asset(weaponAsset(level), height: 32),
                            Text(
                              weaponName(level),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              if (wallet != null) ...[
                const SizedBox(height: 16),
                PointsProgress(wallet: wallet!, onDark: true),
              ],
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: loading ? null : onStart,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(200, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  loading
                      ? 'Memuat...'
                      : (gameOver ? 'Main Lagi' : 'Mulai Bertahan'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
