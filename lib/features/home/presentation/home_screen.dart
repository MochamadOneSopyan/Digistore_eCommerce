import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/cart/data/cart_repository.dart';
import 'package:digistore/features/cart/presentation/cart_screen.dart';
import 'package:digistore/features/home/data/catalog_repository.dart';
import 'package:digistore/features/home/data/catalog_seeder.dart';
import 'package:digistore/features/home/presentation/widgets/brand_hub.dart';
import 'package:digistore/features/home/presentation/widgets/hero_banner_carousel.dart';
import 'package:digistore/features/home/presentation/widgets/product_card.dart';
import 'package:digistore/features/product/presentation/product_detail_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String? _selectedBrandId;
  String _selectedCategory = 'Semua';

  final List<String> _categories = [
    'Semua',
    'Smartphone',
    'Tablet',
    'Laptop',
  ];

  @override
  void initState() {
    super.initState();
    _initSeeder();
  }

  Future<void> _initSeeder() async {
    try {
      await CatalogSeeder.seedIfEmpty();
    } catch (e) {
      // Katalog awal hanya bisa dibuat oleh akun admin.
      debugPrint('Katalog awal tidak dibuat: $e');
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bannersAsync = ref.watch(bannersProvider);
    final brandsAsync = ref.watch(brandsProvider);
    final cartCountAsync = ref.watch(cartCountProvider);

    final filter = ProductFilter(
      brandId: _selectedBrandId,
      category: _selectedCategory,
      searchQuery: _searchCtrl.text,
    );

    final productsAsync = ref.watch(productsProvider(filter));

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(bannersProvider);
            ref.invalidate(brandsProvider);
            ref.invalidate(productsProvider(filter));
          },
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // 1. Header & App Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      const Text(
                        'Digistore',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          color: DigiTheme.inkPrimary,
                        ),
                      ),
                      const Spacer(),
                      Stack(
                        children: [
                          IconButton(
                            tooltip: 'Keranjang',
                            icon: const Icon(Icons.shopping_bag_outlined, color: DigiTheme.inkPrimary),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const CartScreen()),
                              );
                            },
                          ),
                          cartCountAsync.when(
                            data: (count) {
                              if (count == 0) return const SizedBox.shrink();
                              return Positioned(
                                right: 6,
                                top: 6,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: DigiTheme.accent,
                                    shape: BoxShape.circle,
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 18,
                                    minHeight: 18,
                                  ),
                                  child: Text(
                                    count > 99 ? '99+' : '$count',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              );
                            },
                            loading: () => const SizedBox.shrink(),
                            error: (err, stack) => const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // 2. Search Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Cari iPhone, Galaxy, iPad...',
                      prefixIcon: const Icon(Icons.search_rounded, color: DigiTheme.inkSecondary),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 20),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 16)),

              // 3. Hero Banner Carousel
              SliverToBoxAdapter(
                child: bannersAsync.when(
                  data: (banners) => HeroBannerCarousel(
                    banners: banners,
                    onBannerTap: (targetBrandId) {
                      setState(() => _selectedBrandId = targetBrandId);
                    },
                  ),
                  loading: () => const SizedBox(
                    height: 170,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (err, stack) => const SizedBox.shrink(),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 20)),

              // 4. Brand Hub (Etalase Merek Resmi)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Mitra Resmi',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: DigiTheme.inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    brandsAsync.when(
                      data: (brands) => BrandHub(
                        brands: brands,
                        selectedBrandId: _selectedBrandId,
                        onBrandSelected: (brandId) {
                          setState(() => _selectedBrandId = brandId);
                        },
                      ),
                      loading: () => const SizedBox(
                        height: 42,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (err, stack) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 20)),

              // 5. Filter Kategori
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _categories.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      final isSelected = _selectedCategory == cat;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: isSelected,
                        onSelected: (_) => setState(() => _selectedCategory = cat),
                        selectedColor: DigiTheme.inkPrimary,
                        backgroundColor: DigiTheme.canvas,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : DigiTheme.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: isSelected ? DigiTheme.inkPrimary : DigiTheme.borderSubtle,
                          ),
                        ),
                        showCheckmark: false,
                      );
                    },
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 16)),

              // 6. Title Seksi Produk
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    'Katalog Perangkat',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: DigiTheme.inkPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              ),

              // 7. Grid Produk
              productsAsync.when(
                data: (products) {
                  if (products.isEmpty) {
                    return const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(
                          'Perangkat tidak ditemukan.',
                          style: TextStyle(color: DigiTheme.inkSecondary),
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.58,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final product = products[index];
                          return ProductCard(
                            product: product,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ProductDetailScreen(product: product),
                                ),
                              );
                            },
                          )
                              .animate(delay: Duration(milliseconds: 50 * (index < 6 ? index : 6)))
                              .fadeIn(duration: 300.ms)
                              .slideY(begin: 0.08, end: 0);
                        },
                        childCount: products.length,
                      ),
                    ),
                  );
                },
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, stack) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text('Gagal memuat produk: $err'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
