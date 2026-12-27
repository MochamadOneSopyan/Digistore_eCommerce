import 'dart:math';

/// Dompet poin dari bermain game.
///
/// Yang disimpan hanya total waktu main dan total poin yang sudah dipakai;
/// saldo selalu dihitung dari keduanya. Angka di sini harus sama dengan
/// firestore.rules dan midtrans-backend/lib/pricing.js.
class PointsWallet {
  static const int secondsPerReward = 60 * 60;
  static const int pointsPerReward = 10;
  static const int rupiahPerPoint = 1;

  /// Sisa tagihan terkecil setelah potongan poin.
  static const int minimumPayment = 10000;

  final int playSeconds;
  final int pointsSpent;

  const PointsWallet({this.playSeconds = 0, this.pointsSpent = 0});

  factory PointsWallet.fromMap(Map<String, dynamic>? map) => PointsWallet(
        playSeconds: (map?['playSeconds'] as num?)?.toInt() ?? 0,
        pointsSpent: (map?['pointsSpent'] as num?)?.toInt() ?? 0,
      );

  int get earned => playSeconds ~/ secondsPerReward * pointsPerReward;

  int get balance => max(0, earned - pointsSpent);

  /// Menit main yang sudah terkumpul menuju hadiah berikutnya (0 sampai 59).
  int get minutesTowardsNext => playSeconds % secondsPerReward ~/ 60;

  double get progress => playSeconds % secondsPerReward / secondsPerReward;

  /// Poin terbanyak yang bisa dipakai untuk tagihan sebesar [total] rupiah.
  int redeemableFor(int total) =>
      min(balance, max(0, total - minimumPayment) ~/ rupiahPerPoint);

  static int toRupiah(int points) => points * rupiahPerPoint;
}
