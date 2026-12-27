import 'dart:io';
import 'dart:ui' as ui;

import 'package:digistore/features/game/domain/fps_game_math.dart';
import 'package:digistore/features/game/presentation/survival_game_screen.dart';
import 'package:digistore/features/game/presentation/survival_scene_painter.dart';
import 'package:digistore/features/rewards/data/points_repository.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Isi dengan --dart-define=SHOTS=folder untuk menyimpan gambar layar.
const _shots = String.fromEnvironment('SHOTS');

Future<void> _loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File('$root/bin/cache/artifacts/material_fonts/$f');
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }

  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

SurvivalScenePainter _scene(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<SurvivalScenePainter>()
    .first;

/// Pemain otomatis: masuk gerbang positif, selebihnya membidik yang terdekat.
double _aim(SurvivalScenePainter scene) {
  for (final pair in scene.gatePairs) {
    if (pair.y > 0.66) {
      if (pair.leftGate.isPositive != pair.rightGate.isPositive) {
        return pair.leftGate.isPositive ? 0.36 : 0.64;
      }
      return scene.playerX < 0.5 ? 0.36 : 0.64;
    }
  }
  final targets = [
    for (final e in scene.enemies) (x: e.x, y: e.y),
    for (final b in scene.barrels) (x: b.x, y: b.y + 0.12),
  ]..sort((a, b) => b.y.compareTo(a.y));
  return targets.isEmpty ? 0.5 : targets.first.x;
}

void main() {
  setUpAll(_loadRoboto);

  setUp(() {
    // Test berjalan tanpa sensor; game harus tetap bisa dimainkan dengan jari.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in ['gyroscope', 'method']) {
      messenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/sensors/$name'),
        (_) async => null,
      );
    }
  });

  Future<void> pumpGame(
    WidgetTester tester, {
    Size size = const Size(390, 760),
    bool isActive = true,
    PlayTimeRecorder? recorder,
    PointsWallet? wallet,
  }) async {
    tester.view.devicePixelRatio = 2.5;
    tester.view.physicalSize = size * 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: RepaintBoundary(
          key: const ValueKey('shot'),
          child: SurvivalGameScreen(
            isActive: isActive,
            recorder: recorder,
            wallet: wallet,
          ),
        ),
      ),
    );
    if (!isActive) return;
    // Gambar dibaca dan didekode di luar jam tiruan milik test.
    for (var i = 0; i < 100 && find.text('Mulai Bertahan').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (_shots.isEmpty) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  String hud(WidgetTester tester, String label) {
    final column = find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first;
    return tester
        .widgetList<Text>(
          find.descendant(of: column, matching: find.byType(Text)),
        )
        .last
        .data!;
  }

  testWidgets('game bisa dimulai dan dimainkan sampai selesai', (tester) async {
    var saved = 0;
    var now = Duration.zero;
    final recorder = PlayTimeRecorder(
      prepare: () async {},
      save: (seconds) async => saved += seconds,
      clock: () => now,
    );
    await pumpGame(
      tester,
      recorder: recorder,
      wallet: const PointsWallet(playSeconds: 5700),
    );
    expect(find.text('10 poin'), findsOneWidget);
    await shot(tester, 'g0_awal');
    await tester.tap(find.text('Mulai Bertahan'));
    await tester.pump();
    expect(hud(tester, 'WAKTU'), '60s');

    var frames = 0;
    var maxWeapon = 1;
    final gesture = await tester.startGesture(const Offset(195, 600));
    while (frames < 2200 && find.text('Main Lagi').evaluate().isEmpty) {
      now += const Duration(milliseconds: 33);
      await tester.pump(const Duration(milliseconds: 33));
      frames++;
      final scene = _scene(tester);
      // Tidak ada musuh, barel, atau peluru di garis tengah jalan.
      for (final thing in [
        ...scene.enemies,
        ...scene.barrels,
        ...scene.bullets,
      ]) {
        expect(thing.lateral.abs(), inInclusiveRange(0.25, 0.75));
      }
      if (scene.weaponLevel > maxWeapon) {
        maxWeapon = scene.weaponLevel;
        await shot(tester, 'senjata_$maxWeapon');
      }
      await gesture.moveTo(Offset(_aim(scene) * 390, 600));
      if (frames % 100 == 50) {
        await shot(tester, 'g${(frames ~/ 100).toString().padLeft(2, '0')}');
      }
      expect(tester.takeException(), isNull);
    }
    // ignore: avoid_print
    print('selesai: $frames frame, senjata Lv.$maxWeapon, '
        'skor ${hud(tester, 'SKOR')}');
    await gesture.up();
    expect(find.text('Main Lagi'), findsOneWidget);
    expect(saved, closeTo(frames * 0.033, 1.5));
    await shot(tester, 'g99_akhir');
  });

  testWidgets('game berhenti saat tab lain dibuka', (tester) async {
    await pumpGame(tester);
    await tester.tap(find.text('Mulai Bertahan'));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final before = hud(tester, 'WAKTU');
    expect(before, isNot('60s'));
    await pumpGame(tester, isActive: false);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(hud(tester, 'WAKTU'), before);
  });

  testWidgets('layar awal muat di HP kecil', (tester) async {
    await pumpGame(tester, size: const Size(320, 520));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Mulai Bertahan'));
    await tester.tap(find.text('Mulai Bertahan'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mulai Bertahan'), findsNothing);
  });

  testWidgets('ketukan memindahkan pasukan dengan mulus ke jalur lain', (
    tester,
  ) async {
    await pumpGame(tester);
    await tester.tap(find.text('Mulai Bertahan'));
    await tester.pump();
    Future<void> tapAt(double x) async {
      await tester.tapAt(Offset(x, 600));
      await tester.pump();
    }

    await tapAt(60);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final scene = _scene(tester);
    final left = scene.playerX;
    expect(left, closeTo(0.315, 0.01));

    await tapAt(330);
    var before = scene.playerX;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(scene.playerX, greaterThanOrEqualTo(before));
      expect(scene.playerX - before, lessThan(0.09));
      before = scene.playerX;
    }
    expect(scene.playerX, closeTo(1 - left, 0.01));
  });

  test('laju jalan bertambah saat mendekati pemain', () {
    expect(
      FpsGameMath.groundSpeedAt(0.85),
      greaterThan(FpsGameMath.groundSpeedAt(0.4)),
    );
    // Titik hilang adalah tempat lebar jalan menjadi nol.
    expect(FpsGameMath.groundSpeedAt(FpsGameMath.vanishingY), 0);
  });
}
