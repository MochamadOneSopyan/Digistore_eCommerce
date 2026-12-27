import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/cart/data/cart_repository.dart';
import 'package:digistore/features/cart/presentation/cart_screen.dart';
import 'package:digistore/features/game/presentation/survival_game_screen.dart';
import 'package:digistore/features/home/presentation/home_screen.dart';
import 'package:digistore/features/orders/data/order_repository.dart';
import 'package:digistore/features/orders/presentation/order_tracking_screen.dart';
import 'package:digistore/features/profile/presentation/profile_screen.dart';
import 'package:digistore/features/rewards/data/points_repository.dart';

class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() =>
      _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen> {
  int _currentIndex = 0;

  void _switchTab(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = ref.watch(cartCountProvider).value ?? 0;
    final pendingOrdersCount = ref.watch(userOrdersProvider).whenOrNull(
              data: (orders) =>
                  orders.where((o) => o.status == 'Menunggu Pembayaran').length,
            ) ??
        0;

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          const HomeScreen(),
          CartScreen(onExploreProducts: () => _switchTab(0)),
          const OrderTrackingScreen(),
          SurvivalGameScreen(
            isActive: _currentIndex == 3,
            wallet: ref.watch(pointsWalletProvider).value,
            recorder: ref.watch(playTimeRecorderProvider),
          ),
          ProfileScreen(onSwitchTab: _switchTab),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: DigiTheme.surface,
          border: Border(
            top: BorderSide(color: DigiTheme.borderSubtle, width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _switchTab,
          type: BottomNavigationBarType.fixed,
          backgroundColor: DigiTheme.surface,
          elevation: 0,
          selectedItemColor: DigiTheme.accent,
          unselectedItemColor: DigiTheme.inkSecondary,
          selectedLabelStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            BottomNavigationBarItem(
              icon: _NavBadgeIcon(
                icon: Icons.shopping_bag_outlined,
                count: cartCount,
              ),
              activeIcon: _NavBadgeIcon(
                icon: Icons.shopping_bag_rounded,
                count: cartCount,
              ),
              label: 'Keranjang',
            ),
            BottomNavigationBarItem(
              icon: _NavBadgeIcon(
                icon: Icons.receipt_long_outlined,
                count: pendingOrdersCount,
              ),
              activeIcon: _NavBadgeIcon(
                icon: Icons.receipt_long_rounded,
                count: pendingOrdersCount,
              ),
              label: 'Pesanan',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.sports_esports_outlined),
              activeIcon: Icon(Icons.sports_esports_rounded),
              label: 'Game',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'Saya',
            ),
          ],
        ),
      ),
    );
  }
}

class _NavBadgeIcon extends StatelessWidget {
  final IconData icon;
  final int count;

  const _NavBadgeIcon({
    required this.icon,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        if (count > 0)
          Positioned(
            right: -8,
            top: -5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: DigiTheme.discountRed,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DigiTheme.surface, width: 1.2),
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}
