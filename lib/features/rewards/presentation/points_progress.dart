import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';

/// Saldo poin dan kemajuan menuju hadiah waktu main berikutnya.
class PointsProgress extends StatelessWidget {
  final PointsWallet wallet;

  /// Warna terang untuk dipakai di atas latar gelap game.
  final bool onDark;

  const PointsProgress({super.key, required this.wallet, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final strong = onDark ? Colors.white : DigiTheme.inkPrimary;
    final soft = onDark ? Colors.white70 : DigiTheme.inkSecondary;
    const gold = Color(0xFFF5A524);
    const targetMinutes = PointsWallet.secondsPerReward ~/ 60;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.stars_rounded, color: gold, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${wallet.balance} poin',
                style: TextStyle(
                  color: strong,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              'senilai ${PointsWallet.toRupiah(wallet.balance).toRupiah()}',
              style: TextStyle(color: soft, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: wallet.progress,
            minHeight: 7,
            color: gold,
            backgroundColor: onDark ? Colors.white12 : DigiTheme.borderSubtle,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Main ${wallet.minutesTowardsNext} dari $targetMinutes menit • '
          'hadiah +${PointsWallet.pointsPerReward} poin',
          style: TextStyle(color: soft, fontSize: 12),
        ),
      ],
    );
  }
}
