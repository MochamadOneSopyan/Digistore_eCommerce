import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/database/local_database_service.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/home/data/catalog_repository.dart';
import 'package:digistore/features/home/domain/product_model.dart';
import 'package:digistore/features/product/presentation/product_detail_screen.dart';

class WishlistScreen extends ConsumerStatefulWidget {
  const WishlistScreen({super.key});

  @override
  ConsumerState<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends ConsumerState<WishlistScreen> {
  List<WishlistItem> _wishlist = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWishlist();
  }

  Future<void> _loadWishlist() async {
    try {
      final list = await ref.read(localDatabaseServiceProvider).getWishlistItems();
      if (mounted) setState(() => _wishlist = list);
    } catch (e) {
      _showMessage('Gagal memuat favorit: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openProduct(WishlistItem item) async {
    ProductModel? product;
    try {
      product = await ref
          .read(catalogRepositoryProvider)
          .getProductById(item.productId);
    } catch (_) {
      _showMessage('Rincian produk belum bisa dibuka. Periksa koneksi internet.');
      return;
    }
    if (!mounted) return;
    if (product == null) {
      _showMessage('${item.productName} sudah tidak dijual.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product!)),
    );
    if (mounted) await _loadWishlist();
  }

  Future<void> _deleteItem(String productId) async {
    await ref.read(localDatabaseServiceProvider).deleteWishlist(productId);
    await _loadWishlist();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item dihapus dari Wishlist lokal (SQLite).')),
      );
    }
  }

  Future<void> _editNoteDialog(WishlistItem item) async {
    final ctrl = TextEditingController(text: item.note);
    final newNote = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Catatan Favorit (SQLite Update)'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'Misal: Rencana beli saat promo gajian',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (newNote != null && mounted) {
      await ref
          .read(localDatabaseServiceProvider)
          .updateWishlistNote(item.productId, newNote);
      await _loadWishlist();
    }
  }

  Future<void> _clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Semua Favorit?'),
        content: const Text('Tindakan ini akan menghapus seluruh data Wishlist dari database SQLite lokal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DigiTheme.discountRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Semua'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await ref.read(localDatabaseServiceProvider).clearWishlist();
      await _loadWishlist();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorit Saya (SQLite CRUD)'),
        actions: [
          if (_wishlist.isNotEmpty)
            IconButton(
              tooltip: 'Hapus Semua',
              icon: const Icon(Icons.delete_sweep_rounded, color: DigiTheme.discountRed),
              onPressed: _clearAll,
            ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _wishlist.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.favorite_border_rounded,
                            size: 72,
                            color: DigiTheme.inkSecondary,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Belum Ada Perangkat Favorit',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Tekan ikon hati pada rincian perangkat untuk menyimpannya ke database SQLite lokal.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: DigiTheme.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: _wishlist.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = _wishlist[index];
                      final validImg = (item.imageUrl.isNotEmpty && item.imageUrl.startsWith('http'))
                          ? item.imageUrl
                          : 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=500';

                      return MotionSpringTap(
                        onTap: () => _openProduct(item),
                        child: Container(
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
                                  imageUrl: validImg,
                                  height: 72,
                                  width: 72,
                                  fit: BoxFit.cover,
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
                                    Text(
                                      item.price.toRupiah(),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: DigiTheme.inkPrimary,
                                      ),
                                    ),
                                    if (item.note.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Catatan: ${item.note}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color: DigiTheme.accent,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_note_rounded, color: DigiTheme.accent),
                                    onPressed: () => _editNoteDialog(item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, color: DigiTheme.discountRed),
                                    onPressed: () => _deleteItem(item.productId),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
