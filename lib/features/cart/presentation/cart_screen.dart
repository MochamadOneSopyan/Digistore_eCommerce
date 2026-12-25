import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/cart/data/cart_repository.dart';
import 'package:digistore/features/checkout/presentation/checkout_screen.dart';

class CartScreen extends ConsumerWidget {
  final VoidCallback? onExploreProducts;

  const CartScreen({super.key, this.onExploreProducts});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartItemsAsync = ref.watch(cartItemsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang Belanja'),
      ),
      body: cartItemsAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.shopping_bag_outlined,
                      size: 72,
                      color: DigiTheme.inkSecondary,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Keranjang Belanja Kosong',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: DigiTheme.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Jelajahi katalog dan tambahkan perangkat impian Anda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: DigiTheme.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    MotionSpringTap(
                      onTap: () {
                        if (onExploreProducts != null) {
                          onExploreProducts!();
                        } else if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                      },
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(200, 48),
                        ),
                        onPressed: () {
                          if (onExploreProducts != null) {
                            onExploreProducts!();
                          } else if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                        },
                        child: const Text('Mulai Belanja'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final totalPrice = items.fold<int>(
            0,
            (sum, item) => sum + item.totalPrice,
          );

          return Column(
            children: [
              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: DigiTheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DigiTheme.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CachedNetworkImage(
                              imageUrl: item.imageUrl,
                              height: 72,
                              width: 72,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: DigiTheme.canvas,
                                child: const Center(
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: DigiTheme.canvas,
                                child: const Icon(Icons.devices_other_rounded),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.productName,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: DigiTheme.inkPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                if (item.variant.isNotEmpty)
                                  Text(
                                    'Varian: ${item.variant}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: DigiTheme.inkSecondary,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Text(
                                  item.price.toRupiah(),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: DigiTheme.inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Controls: Quantity & Delete
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: EdgeInsets.zero,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: DigiTheme.discountRed,
                                  size: 20,
                                ),
                                onPressed: () {
                                  ref
                                      .read(cartRepositoryProvider)
                                      .removeItem(item.id);
                                },
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  InkWell(
                                    onTap: () {
                                      ref
                                          .read(cartRepositoryProvider)
                                          .updateQuantity(item.id, item.quantity - 1);
                                    },
                                    borderRadius: BorderRadius.circular(4),
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: DigiTheme.borderSubtle),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Icon(Icons.remove_rounded, size: 14),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    child: Text(
                                      '${item.quantity}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      ref
                                          .read(cartRepositoryProvider)
                                          .updateQuantity(item.id, item.quantity + 1);
                                    },
                                    borderRadius: BorderRadius.circular(4),
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: DigiTheme.borderSubtle),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Icon(Icons.add_rounded, size: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Bottom Checkout Bar
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: DigiTheme.surface,
                  border: Border(top: BorderSide(color: DigiTheme.borderSubtle)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Total Pembayaran',
                            style: TextStyle(
                              fontSize: 12,
                              color: DigiTheme.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            totalPrice.toRupiah(),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: MotionSpringTap(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CheckoutScreen(
                                  cartItems: items,
                                  totalPrice: totalPrice,
                                ),
                              ),
                            );
                          },
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CheckoutScreen(
                                    cartItems: items,
                                    totalPrice: totalPrice,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Lanjut Checkout'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Gagal memuat keranjang: $err')),
      ),
    );
  }
}
