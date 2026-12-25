import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/database/local_database_service.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/core/services/notification_service.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/cart/data/cart_repository.dart';
import 'package:digistore/features/cart/presentation/cart_screen.dart';
import 'package:digistore/features/home/domain/product_model.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final ProductModel product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  ConsumerState<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  final PageController _imagePageCtrl = PageController();
  int _selectedImageIndex = 0;
  String? _selectedVariant;
  String? _selectedCapacity;
  bool _isAddingToCart = false;
  bool _isWishlisted = false;

  static const String _fallbackImage =
      'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=800';

  List<ProductColorVariant> get _colorVariants =>
      widget.product.resolvedColorVariants;

  List<String> get _capacities => widget.product.resolvedCapacities;

  int get _activePrice => widget.product.getPriceForCapacity(_selectedCapacity);

  int get _activeOriginalPrice =>
      widget.product.getOriginalPriceForCapacity(_selectedCapacity);

  String get _combinedVariantLabel {
    final parts = <String>[
      if (_selectedVariant != null && _selectedVariant!.isNotEmpty)
        _selectedVariant!,
      if (_selectedCapacity != null && _selectedCapacity!.isNotEmpty)
        _selectedCapacity!,
    ];
    return parts.isNotEmpty ? parts.join(' • ') : 'Default';
  }

  List<String> get _galleryImages {
    final urls = <String>[];
    for (final img in widget.product.images) {
      if (img.isNotEmpty && !urls.contains(img)) urls.add(img);
    }
    for (final v in _colorVariants) {
      if (v.imageUrl.isNotEmpty && !urls.contains(v.imageUrl)) {
        urls.add(v.imageUrl);
      }
    }
    return urls.isNotEmpty ? urls : const [_fallbackImage];
  }

  int get _activeStock => widget.product.getStockForVariant(_selectedVariant);

  String get _activeImageUrl {
    final fromVariant = widget.product.getImageForVariant(_selectedVariant);
    if (fromVariant.isNotEmpty) return fromVariant;
    return _galleryImages.first;
  }

  @override
  void initState() {
    super.initState();
    if (_colorVariants.isNotEmpty) {
      _selectedVariant = _colorVariants.first.name;
    } else if (widget.product.variants.isNotEmpty) {
      _selectedVariant = widget.product.variants.first;
    }
    if (_capacities.isNotEmpty) {
      _selectedCapacity = _capacities.first;
    }
    _checkWishlist();
  }

  Color _parseHexColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF9CA3AF);
    final cleaned = hex.replaceAll('#', '');
    final value = int.tryParse(
      cleaned.length == 6 ? 'FF$cleaned' : cleaned,
      radix: 16,
    );
    return value != null ? Color(value) : const Color(0xFF9CA3AF);
  }

  void _selectColorVariant(ProductColorVariant variant) {
    final images = _galleryImages;
    final targetIndex =
        variant.imageUrl.isNotEmpty ? images.indexOf(variant.imageUrl) : -1;

    setState(() {
      _selectedVariant = variant.name;
      if (targetIndex >= 0) {
        _selectedImageIndex = targetIndex;
      }
    });

    if (targetIndex >= 0 && _imagePageCtrl.hasClients) {
      _imagePageCtrl.animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _checkWishlist() async {
    final status = await ref
        .read(localDatabaseServiceProvider)
        .isWishlisted(widget.product.id);
    if (mounted) setState(() => _isWishlisted = status);
  }

  Future<void> _toggleWishlist() async {
    final dbService = ref.read(localDatabaseServiceProvider);
    if (_isWishlisted) {
      await dbService.deleteWishlist(widget.product.id);
      if (mounted) {
        setState(() => _isWishlisted = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perangkat dihapus dari Wishlist (SQLite).')),
        );
      }
    } else {
      await dbService.insertWishlist(widget.product);
      if (mounted) {
        setState(() => _isWishlisted = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perangkat disimpan ke Wishlist (SQLite).'),
            backgroundColor: Color(0xFF067647),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _imagePageCtrl.dispose();
    super.dispose();
  }

  Future<void> _addToCart() async {
    if (_activeStock <= 0) return;
    setState(() => _isAddingToCart = true);

    try {
      final variantLabel = _combinedVariantLabel;
      await ref.read(cartRepositoryProvider).addToCart(
            product: widget.product,
            variant: variantLabel,
            imageUrl: _activeImageUrl,
            unitPrice: _activePrice,
          );

      // Trigger System Tray Notification
      await ref.read(notificationServiceProvider).showNotification(
            title: 'Keranjang Belanja',
            body: '${widget.product.name} ($variantLabel) berhasil ditambahkan ke keranjang Anda.',
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${widget.product.name} ($variantLabel) ditambahkan ke keranjang.',
          ),
          backgroundColor: const Color(0xFF067647),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          action: SnackBarAction(
            label: 'Lihat',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CartScreen()),
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isAddingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final images = _galleryImages;
    final colorVariants = _colorVariants;
    final activeStock = _activeStock;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rincian Perangkat'),
        actions: [
          IconButton(
            tooltip: 'Favorit (SQLite)',
            icon: Icon(
              _isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _isWishlisted ? DigiTheme.discountRed : DigiTheme.inkPrimary,
            ),
            onPressed: _toggleWishlist,
          ),
          IconButton(
            tooltip: 'Keranjang',
            icon: const Icon(Icons.shopping_bag_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CartScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Galeri Gambar Produk (otomatis berganti saat warna dipilih)
                  SizedBox(
                    height: 320,
                    child: Stack(
                      children: [
                        PageView.builder(
                          controller: _imagePageCtrl,
                          itemCount: images.length,
                          onPageChanged: (index) => setState(() => _selectedImageIndex = index),
                          itemBuilder: (context, index) {
                            final imgUrl = images[index];
                            return Hero(
                              tag: index == 0 ? 'product_image_${product.id}' : 'detail_image_$index',
                              child: CachedNetworkImage(
                                imageUrl: imgUrl,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                placeholder: (context, url) => Container(
                                  color: DigiTheme.canvas,
                                  child: const Center(child: CircularProgressIndicator()),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  color: DigiTheme.canvas,
                                  child: const Icon(Icons.devices_other_rounded, size: 64),
                                ),
                              ),
                            );
                          },
                        ),
                        if (_selectedVariant != null)
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: _parseHexColor(
                                        product.findColorVariant(_selectedVariant)?.hex,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 1),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _selectedVariant!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (images.length > 1)
                          Positioned(
                            bottom: 12,
                            left: 0,
                            right: 0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(images.length, (index) {
                                final isSelected = _selectedImageIndex == index;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  height: 6,
                                  width: isSelected ? 18 : 6,
                                  decoration: BoxDecoration(
                                    color: isSelected ? DigiTheme.accent : Colors.black26,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                );
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // 2. Info Utama Produk
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: DigiTheme.canvas,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: DigiTheme.borderSubtle),
                              ),
                              child: Text(
                                product.category.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: DigiTheme.inkSecondary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: activeStock > 0
                                    ? const Color(0xFFE8F5E9)
                                    : const Color(0xFFFFEBEE),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                activeStock > 0
                                    ? 'Stok Tersedia ($activeStock)'
                                    : 'Stok Habis',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: activeStock > 0
                                      ? const Color(0xFF067647)
                                      : DigiTheme.discountRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        Text(
                          product.name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: DigiTheme.inkPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 12),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              _activePrice.toRupiah(),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: DigiTheme.inkPrimary,
                              ),
                            ),
                            if (product.discountPrice != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                _activeOriginalPrice.toRupiah(),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: DigiTheme.inkSecondary,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: DigiTheme.discountRed,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'Hemat ${product.discountPercentage}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Divider(color: DigiTheme.borderSubtle, height: 1),
                        ),

                        if (colorVariants.isNotEmpty) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Pilih Warna',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: DigiTheme.inkPrimary,
                                ),
                              ),
                              Text(
                                activeStock > 0
                                    ? 'Stok warna: $activeStock unit'
                                    : 'Warna habis',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: activeStock > 0
                                      ? const Color(0xFF067647)
                                      : DigiTheme.discountRed,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: colorVariants.map((variant) {
                              final isSelected = _selectedVariant == variant.name;
                              final isOutOfStock = variant.stock <= 0;
                              final swatchColor = _parseHexColor(variant.hex);
                              final isLightSwatch = swatchColor.computeLuminance() > 0.75;

                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _selectColorVariant(variant),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? DigiTheme.inkPrimary
                                        : isOutOfStock
                                            ? DigiTheme.canvas
                                            : DigiTheme.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? DigiTheme.inkPrimary
                                          : DigiTheme.borderSubtle,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 16,
                                        height: 16,
                                        decoration: BoxDecoration(
                                          color: swatchColor,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isSelected
                                                ? Colors.white70
                                                : isLightSwatch
                                                    ? Colors.black26
                                                    : Colors.transparent,
                                            width: 1.2,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        variant.name,
                                        style: TextStyle(
                                          color: isSelected
                                              ? Colors.white
                                              : isOutOfStock
                                                  ? DigiTheme.inkSecondary
                                                  : DigiTheme.inkPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          decoration: isOutOfStock
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? Colors.white.withValues(alpha: 0.18)
                                              : isOutOfStock
                                                  ? const Color(0xFFFFEBEE)
                                                  : DigiTheme.canvas,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          isOutOfStock ? 'Habis' : '${variant.stock}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isSelected
                                                ? Colors.white
                                                : isOutOfStock
                                                    ? DigiTheme.discountRed
                                                    : DigiTheme.inkSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Divider(color: DigiTheme.borderSubtle, height: 1),
                          ),
                        ],

                        if (_capacities.isNotEmpty) ...[
                          const Text(
                            'Pilih Kapasitas',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _capacities.map((capacity) {
                              final isSelected = _selectedCapacity == capacity;
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => setState(() => _selectedCapacity = capacity),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: isSelected ? DigiTheme.inkPrimary : DigiTheme.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? DigiTheme.inkPrimary : DigiTheme.borderSubtle,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    capacity,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : DigiTheme.inkPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Divider(color: DigiTheme.borderSubtle, height: 1),
                          ),
                        ],

                        const Text(
                          'Deskripsi Spesifikasi',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: DigiTheme.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          product.description,
                          style: const TextStyle(
                            fontSize: 14,
                            color: DigiTheme.inkSecondary,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: DigiTheme.surface,
              border: Border(top: BorderSide(color: DigiTheme.borderSubtle)),
            ),
            child: SafeArea(
              top: false,
              child: MotionSpringTap(
                onTap: (activeStock > 0 && !_isAddingToCart) ? _addToCart : null,
                child: ElevatedButton(
                  onPressed: (activeStock > 0 && !_isAddingToCart) ? _addToCart : null,
                  child: _isAddingToCart
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          activeStock > 0
                              ? '+ Tambah ke Keranjang'
                              : 'Stok Warna Habis',
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
