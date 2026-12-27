import 'package:digistore/features/rewards/data/points_repository.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';
import 'package:digistore/features/rewards/presentation/points_redeem_tile.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Dompet poin', () {
    test('60 menit main menghasilkan 10 poin', () {
      expect(const PointsWallet(playSeconds: 3599).balance, 0);
      expect(const PointsWallet(playSeconds: 3600).balance, 10);
      expect(const PointsWallet(playSeconds: 7300, pointsSpent: 10).balance, 10);
      expect(const PointsWallet(playSeconds: 5400).minutesTowardsNext, 30);
    });

    test('potongan tidak melebihi saldo dan menyisakan tagihan minimum', () {
      const wallet = PointsWallet(playSeconds: 36000);
      expect(wallet.redeemableFor(5000000), 100);
      expect(wallet.redeemableFor(10025), 25);
      expect(wallet.redeemableFor(10000), 0);
      expect(wallet.redeemableFor(2000), 0);
      expect(PointsWallet.toRupiah(10), 10);
    });
  });

  group('Pencatat waktu main', () {
    late Duration now;
    late List<int> saved;
    late bool offline;
    late PlayTimeRecorder recorder;

    setUp(() {
      now = Duration.zero;
      saved = [];
      offline = false;
      recorder = PlayTimeRecorder(
        prepare: () async {},
        save: (seconds) async {
          if (offline) throw 'offline';
          saved.add(seconds);
        },
        clock: () => now,
      );
    });

    Future<void> play(int seconds) async {
      for (var i = 0; i < seconds; i++) {
        now += const Duration(seconds: 1);
        recorder.add(1);
        await Future<void>.value();
      }
    }

    test('menyimpan tiap menit dan sisanya saat permainan berhenti', () async {
      await recorder.start();
      await play(150);
      expect(saved, [60, 60]);
      await recorder.flush();
      expect(saved, [60, 60, 30]);
    });

    test('tidak mengirim lebih lama dari waktu nyata', () async {
      await recorder.start();
      now = const Duration(seconds: 20);
      recorder.add(100);
      await pumpEventQueue();
      expect(saved, [20]);
      expect(recorder.pendingSeconds, 80);
    });

    test('waktu main tidak hilang saat jaringan putus', () async {
      await recorder.start();
      offline = true;
      await play(70);
      expect(saved, isEmpty);
      offline = false;
      await play(30);
      await recorder.flush();
      expect(saved.fold<int>(0, (a, b) => a + b), 100);
    });

    test('dompet dibuat sekali dan waktu main terkumpul', () async {
      final db = FakeFirebaseFirestore();
      final repository = PointsRepository(firestore: db);
      await repository.ensureWallet('u');
      await repository.addPlayTime('u', 3600);
      await repository.ensureWallet('u');
      expect((await repository.watch('u').first).balance, 10);
    });
  });

  testWidgets('sakelar poin mati jika belum punya poin', (tester) async {
    bool? changed;
    Future<void> pump(int balance, int redeemable) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PointsRedeemTile(
                balance: balance,
                redeemable: redeemable,
                value: false,
                onChanged: (v) => changed = v,
              ),
            ),
          ),
        );
    await pump(0, 0);
    await tester.tap(find.byType(Switch));
    expect(changed, isNull);
    await pump(20, 20);
    expect(find.textContaining('hemat Rp'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    expect(changed, isTrue);
  });
}
