import 'package:cloud_firestore/cloud_firestore.dart' show Blob;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/orders/presentation/admin_orders_screen.dart';
import 'package:digistore/features/product/presentation/admin_stock_screen.dart';
import 'package:digistore/features/profile/data/profile_repository.dart';
import 'package:digistore/features/profile/presentation/edit_profile_screen.dart';
import 'package:digistore/features/rewards/data/points_repository.dart';
import 'package:digistore/features/rewards/domain/points_wallet.dart';
import 'package:digistore/features/rewards/presentation/points_progress.dart';
import 'package:digistore/features/profile/presentation/saved_addresses_screen.dart';
import 'package:digistore/features/profile/presentation/widgets/profile_photo_editor.dart';
import 'package:digistore/features/wishlist/presentation/wishlist_screen.dart';

class ProfileScreen extends ConsumerWidget {
  final ValueChanged<int>? onSwitchTab;

  const ProfileScreen({super.key, this.onSwitchTab});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar Akun'),
        content: const Text('Apakah Anda yakin ingin keluar dari akun DigiStore?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: DigiTheme.discountRed),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authRepositoryProvider).signOut();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final profileAsync = ref.watch(userProfileProvider);
    final addressesAsync = ref.watch(userAddressesProvider);

    final data = profileAsync.value;
    final name = (data?['name'] as String?)?.trim().isNotEmpty == true
        ? data!['name'] as String
        : (user?.displayName ?? 'Pelanggan DigiStore');
    final email = (data?['email'] as String?) ?? (user?.email ?? '-');
    final phone = (data?['phone'] as String?) ?? '';
    final address = (data?['address'] as String?) ?? '';
    final isAdmin = (data?['role'] as String?) == 'admin';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'D';
    final photo = data?['photo'];
    final wallet =
        ref.watch(pointsWalletProvider).value ?? const PointsWallet();
    final addressCount = addressesAsync.value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Akun Saya'),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          // Kartu Profil Pengguna
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DigiTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DigiTheme.borderSubtle),
            ),
            child: Row(
              children: [
                ProfilePhotoEditor(
                  photo: photo is Blob ? photo.bytes : null,
                  initial: initial,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: DigiTheme.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: const TextStyle(
                          fontSize: 13,
                          color: DigiTheme.inkSecondary,
                        ),
                      ),
                      if (phone.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          phone,
                          style: const TextStyle(
                            fontSize: 12,
                            color: DigiTheme.inkSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit Profil',
                  icon: const Icon(Icons.edit_outlined, color: DigiTheme.accent),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EditProfileScreen(
                          initialName: name,
                          initialPhone: phone,
                          email: email,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Poin dari bermain game
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DigiTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DigiTheme.borderSubtle),
            ),
            child: PointsProgress(wallet: wallet),
          ),

          const SizedBox(height: 16),

          // Alamat Utama Tersimpan
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DigiTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DigiTheme.borderSubtle),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: DigiTheme.accent,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alamat Utama Pengiriman',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: DigiTheme.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        address.isNotEmpty
                            ? address
                            : 'Belum ada alamat utama. Tambahkan melalui Daftar Alamat.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: DigiTheme.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Menu Pintasan. Memakai Material supaya efek ketukan terlihat.
          Material(
            color: DigiTheme.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: DigiTheme.borderSubtle),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.map_outlined, color: DigiTheme.inkPrimary),
                  title: const Text('Daftar Alamat', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    addressCount > 0 ? '$addressCount alamat tersimpan' : 'Kelola banyak alamat pengantaran',
                    style: const TextStyle(fontSize: 12, color: DigiTheme.inkSecondary),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: DigiTheme.inkSecondary),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SavedAddressesScreen()),
                    );
                  },
                ),
                const Divider(height: 1, color: DigiTheme.borderSubtle),
                ListTile(
                  leading: const Icon(Icons.shopping_bag_outlined, color: DigiTheme.inkPrimary),
                  title: const Text('Keranjang Saya', style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: DigiTheme.inkSecondary),
                  onTap: () => onSwitchTab?.call(1),
                ),
                const Divider(height: 1, color: DigiTheme.borderSubtle),
                ListTile(
                  leading: const Icon(Icons.receipt_long_rounded, color: DigiTheme.inkPrimary),
                  title: const Text('Pesanan Saya', style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: DigiTheme.inkSecondary),
                  onTap: () => onSwitchTab?.call(2),
                ),
                const Divider(height: 1, color: DigiTheme.borderSubtle),
                ListTile(
                  leading: const Icon(Icons.favorite_border_rounded, color: DigiTheme.inkPrimary),
                  title: const Text('Favorit Saya', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'Produk yang disimpan di HP ini',
                    style: TextStyle(fontSize: 12, color: DigiTheme.inkSecondary),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: DigiTheme.inkSecondary),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const WishlistScreen()),
                    );
                  },
                ),
                if (isAdmin) ...[
                  const Divider(height: 1, color: DigiTheme.borderSubtle),
                  ListTile(
                    leading: const Icon(Icons.admin_panel_settings_outlined, color: DigiTheme.accent),
                    title: const Text(
                      'Panel Admin • Kelola Pesanan',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: DigiTheme.accent,
                      ),
                    ),
                    subtitle: const Text(
                      'Ubah status Diproses → Dikirim → Selesai',
                      style: TextStyle(fontSize: 12, color: DigiTheme.inkSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, color: DigiTheme.accent),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AdminOrdersScreen()),
                      );
                    },
                  ),
                  const Divider(height: 1, color: DigiTheme.borderSubtle),
                  ListTile(
                    leading: const Icon(Icons.inventory_2_outlined, color: DigiTheme.accent),
                    title: const Text(
                      'Panel Admin • Kelola Stok',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: DigiTheme.accent,
                      ),
                    ),
                    subtitle: const Text(
                      'Tambah atau perbarui stok produk',
                      style: TextStyle(fontSize: 12, color: DigiTheme.inkSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, color: DigiTheme.accent),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AdminStockScreen()),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Tombol Keluar
          MotionSpringTap(
            onTap: () => _confirmSignOut(context, ref),
            child: OutlinedButton.icon(
              onPressed: () => _confirmSignOut(context, ref),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar dari Akun'),
              style: OutlinedButton.styleFrom(
                foregroundColor: DigiTheme.discountRed,
                side: const BorderSide(color: DigiTheme.discountRed),
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
