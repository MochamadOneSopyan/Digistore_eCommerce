import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/features/auth/presentation/login_screen.dart';
import 'package:digistore/features/auth/presentation/register_screen.dart';

const _shots = String.fromEnvironment('SHOTS');

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File('$dir/$f');
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }

  await load('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

void main() {
  setUpAll(_loadFonts);

  Future<void> pump(
    WidgetTester tester,
    Widget screen,
    Size size, {
    double keyboard = 0,
  }) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    // Status bar 24dp, navigasi tiga tombol 48dp.
    tester.view.padding = FakeViewPadding(
      top: 48,
      bottom: keyboard > 0 ? 0 : 96,
    );
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: RepaintBoundary(
          key: const Key('shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            scrollBehavior: LenisScrollBehavior(),
            theme: DigiTheme.lightTheme,
            home: screen,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    if (_shots.isEmpty) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  double overflow(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .maxScrollExtent;

  const sizes = [Size(360, 640), Size(360, 800), Size(412, 915)];
  final screens = <String, Widget>{
    'login': const LoginScreen(),
    'daftar': const RegisterScreen(),
  };

  for (final entry in screens.entries) {
    for (final size in sizes) {
      final id = '${entry.key}_${size.width.toInt()}x${size.height.toInt()}';
      testWidgets('$id muat tanpa scroll', (tester) async {
        await pump(tester, entry.value, size);
        await shoot(tester, id);
        expect(overflow(tester), 0);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('${entry.key} 360x800 muat saat semua error tampil', (
      tester,
    ) async {
      await pump(tester, entry.value, const Size(360, 800));
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      await shoot(tester, '${entry.key}_error');
      expect(find.text('Kata sandi minimal 6 karakter'), findsOneWidget);
      expect(overflow(tester), 0);
    });

    testWidgets('${entry.key} bisa digulir saat keyboard terbuka', (
      tester,
    ) async {
      await pump(tester, entry.value, const Size(360, 640), keyboard: 280);
      expect(tester.takeException(), isNull);
      expect(overflow(tester), greaterThan(0));
      await tester.ensureVisible(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(ElevatedButton)).bottom,
        lessThanOrEqualTo(360),
      );
    });
  }

  testWidgets('tautan Daftar membuka halaman daftar', (tester) async {
    await pump(tester, const LoginScreen(), const Size(360, 640));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Buat akun'), findsOneWidget);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke Digistore'), findsOneWidget);
  });
}
