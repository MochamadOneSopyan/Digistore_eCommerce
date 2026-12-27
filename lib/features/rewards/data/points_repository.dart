import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';

final pointsRepositoryProvider = Provider<PointsRepository>((ref) {
  return PointsRepository(firestore: FirebaseFirestore.instance);
});

final pointsWalletProvider = StreamProvider.autoDispose<PointsWallet>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const PointsWallet());
  return ref.watch(pointsRepositoryProvider).watch(uid);
});

final playTimeRecorderProvider = Provider<PlayTimeRecorder?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return null;
  final repository = ref.watch(pointsRepositoryProvider);
  final recorder = PlayTimeRecorder(
    prepare: () => repository.ensureWallet(uid),
    save: (seconds) => repository.addPlayTime(uid, seconds),
  );
  ref.onDispose(recorder.flush);
  return recorder;
});

class PointsRepository {
  final FirebaseFirestore firestore;

  const PointsRepository({required this.firestore});

  DocumentReference<Map<String, dynamic>> walletRef(String uid) =>
      firestore.collection('wallets').doc(uid);

  Stream<PointsWallet> watch(String uid) =>
      walletRef(uid).snapshots().map((doc) => PointsWallet.fromMap(doc.data()));

  Future<void> ensureWallet(String uid) async {
    final ref = walletRef(uid);
    if ((await ref.get()).exists) return;
    await ref.set({
      'playSeconds': 0,
      'pointsSpent': 0,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addPlayTime(String uid, int seconds) => walletRef(uid).update({
        'playSeconds': FieldValue.increment(seconds),
        'updatedAt': FieldValue.serverTimestamp(),
      });
}

/// Mengumpulkan waktu main dan menyimpannya berkala.
///
/// Server menolak waktu main yang lebih panjang dari waktu nyata sejak
/// simpanan terakhir, jadi setiap kiriman dibatasi oleh [clock].
class PlayTimeRecorder {
  static const int saveEverySeconds = 60;

  /// Sama dengan batas sekali simpan di firestore.rules.
  static const int maxSecondsPerSave = 900;

  final Future<void> Function() prepare;
  final Future<void> Function(int seconds) save;
  final Duration Function() clock;

  double _pending = 0;
  Duration? _lastSaved;
  Duration _retryAt = Duration.zero;
  bool _busy = false;

  PlayTimeRecorder({
    required this.prepare,
    required this.save,
    Duration Function()? clock,
  }) : clock = clock ?? _stopwatchClock();

  static Duration Function() _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// Detik yang sudah dimainkan tetapi belum tersimpan.
  double get pendingSeconds => _pending;

  /// Dipanggil sebelum bermain supaya dompet siap dan waktunya mulai dihitung.
  Future<void> start() async {
    if (_lastSaved != null || _busy) return;
    _busy = true;
    try {
      await prepare();
      _lastSaved = clock();
    } catch (e) {
      debugPrint('Dompet poin belum bisa dibuka: $e');
      _retryAt = clock() + const Duration(seconds: 15);
    } finally {
      _busy = false;
    }
  }

  void add(double seconds) {
    _pending += seconds;
    if (_pending >= saveEverySeconds) unawaited(flush());
  }

  Future<void> flush() async {
    if (_busy || clock() < _retryAt) return;
    if (_lastSaved == null) await start();
    final lastSaved = _lastSaved;
    if (lastSaved == null || _busy) return;

    final seconds = min(
      min(_pending.floor(), (clock() - lastSaved).inSeconds),
      maxSecondsPerSave,
    );
    if (seconds <= 0) return;

    _busy = true;
    _pending -= seconds;
    try {
      await save(seconds);
      _lastSaved = clock();
    } catch (e) {
      // Dikembalikan supaya ikut kiriman berikutnya.
      _pending += seconds;
      _retryAt = clock() + const Duration(seconds: 15);
      debugPrint('Waktu main belum tersimpan: $e');
    } finally {
      _busy = false;
    }
  }
}
