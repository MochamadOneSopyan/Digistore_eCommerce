import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';

/// Sakelar di checkout untuk menukar poin menjadi potongan harga.
class PointsRedeemTile extends StatelessWidget {
  final int balance;
  final int redeemable;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const PointsRedeemTile({
    super.key,
    required this.balance,
    required this.redeemable,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final String subtitle;
    if (balance == 0) {
      subtitle = 'Belum ada poin. Main game '
          '${PointsWallet.secondsPerReward ~/ 60} menit untuk dapat '
          '${PointsWallet.pointsPerReward} poin.';
    } else if (redeemable == 0) {
      subtitle = 'Anda punya $balance poin, tetapi total belanja terlalu kecil.';
    } else {
      subtitle = 'Pakai $redeemable dari $balance poin • hemat '
          '${PointsWallet.toRupiah(redeemable).toRupiah()}';
    }

    return Material(
      color: DigiTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: DigiTheme.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        secondary: const Icon(Icons.stars_rounded, color: Color(0xFFF5A524)),
        title: const Text(
          'Tukar Poin Game',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: DigiTheme.inkSecondary),
        ),
        value: value,
        onChanged: redeemable > 0 ? onChanged : null,
      ),
    );
  }
}
