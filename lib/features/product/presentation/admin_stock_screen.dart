import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/utils/currency_formatter.dart';
import 'package:digistore/features/home/data/catalog_repository.dart';
import 'package:digistore/features/home/domain/product_model.dart';

class AdminStockScreen extends ConsumerStatefulWidget {
  const AdminStockScreen({super.key});

  @override
  ConsumerState<AdminStockScreen> createState() => _AdminStockScreenState();
}

class _AdminStockScreenState extends ConsumerState<AdminStockScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _updatingIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addStock(ProductModel product, int amount) async {
    if (_updatingIds.contains(product.id)) return;
    setState(() => _updatingIds.add(product.id));
    try {
      await ref.read(catalogRepositoryProvider).addProductStock(
            productId: product.id,
            amount: amount,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stok ${product.name} bertambah +$amount (sekarang ${product.stock + amount}).',
          ),
          backgroundColor: const Color(0xFF067647),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menambah stok: $e'),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingIds.remove(product.id));
      }
    }
  }

  Future<void> _setStock(ProductModel product, int newStock) async {
    if (_updatingIds.contains(product.id)) return;
    setState(() => _updatingIds.add(product.id));
    try {
      await ref.read(catalogRepositoryProvider).setProductStock(
            productId: product.id,
            newStock: newStock,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stok ${product.name} diperbarui menjadi $newStock.'),
          backgroundColor: const Color(0xFF067647),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui stok: $e'),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingIds.remove(product.id));
      }
    }
  }

  Future<void> _showCustomStockDialog(ProductModel product) async {
    final result = await showDialog<({bool isAdd, int value})>(
      context: context,
      builder: (_) => _CustomStockDialog(product: product),
    );

    if (result == null) return;

    if (result.isAdd) {
      await _addStock(product, result.value);
    } else {
      await _setStock(product, result.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(
      productsProvider(ProductFilter(searchQuery: _searchQuery)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Panel Admin • Kelola Stok')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                hintText: 'Cari nama produk atau kategori...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) =>
                  Center(child: Text('Gagal memuat produk: $err')),
              data: (products) {
                if (products.isEmpty) {
                  return const Center(
                    child: Text(
                      'Produk tidak ditemukan.',
                      style: TextStyle(color: DigiTheme.inkSecondary),
                    ),
                  );
                }

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: products.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final product = products[index];
                    final isUpdating = _updatingIds.contains(product.id);
                    final imageUrl =
                        product.images.isNotEmpty ? product.images.first : '';

                    return _StockProductCard(
                      product: product,
                      imageUrl: imageUrl,
                      isUpdating: isUpdating,
                      onQuickAdd: (amount) => _addStock(product, amount),
                      onCustomEdit: () => _showCustomStockDialog(product),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StockProductCard extends StatelessWidget {
  final ProductModel product;
  final String imageUrl;
  final bool isUpdating;
  final ValueChanged<int> onQuickAdd;
  final VoidCallback onCustomEdit;

  const _StockProductCard({
    required this.product,
    required this.imageUrl,
    required this.isUpdating,
    required this.onQuickAdd,
    required this.onCustomEdit,
  });

  @override
  Widget build(BuildContext context) {
    final Color badgeBg;
    final Color badgeFg;
    final String badgeText;

    if (product.stock <= 0) {
      badgeBg = const Color(0xFFFEE4E2);
      badgeFg = DigiTheme.discountRed;
      badgeText = 'Stok Habis';
    } else if (product.stock <= 5) {
      badgeBg = const Color(0xFFFEF0C7);
      badgeFg = const Color(0xFFB54708);
      badgeText = 'Stok: ${product.stock}';
    } else {
      badgeBg = const Color(0xFFD1FADF);
      badgeFg = const Color(0xFF067647);
      badgeText = 'Stok: ${product.stock}';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DigiTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DigiTheme.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          errorWidget: (context, url, error) => Container(
                            color: DigiTheme.borderSubtle,
                            child: const Icon(
                              Icons.image_not_supported_outlined,
                              color: DigiTheme.inkSecondary,
                            ),
                          ),
                        )
                      : Container(
                          color: DigiTheme.borderSubtle,
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            color: DigiTheme.inkSecondary,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: DigiTheme.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${product.category} • ${product.effectivePrice.toRupiah()}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: DigiTheme.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badgeFg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final amount in const [1, 5, 10]) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: isUpdating ? null : () => onQuickAdd(amount),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      minimumSize: const Size(0, 36),
                      side: const BorderSide(color: DigiTheme.borderSubtle),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      '+$amount',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: isUpdating ? null : onCustomEdit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    backgroundColor: DigiTheme.accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: isUpdating
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.edit_outlined, size: 15),
                  label: const Text(
                    'Atur Stok',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomStockDialog extends StatefulWidget {
  final ProductModel product;

  const _CustomStockDialog({required this.product});

  @override
  State<_CustomStockDialog> createState() => _CustomStockDialogState();
}

class _CustomStockDialogState extends State<_CustomStockDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _isAddMode = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close([({bool isAdd, int value})? result]) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(result);
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null) return;
    if (_isAddMode && parsed <= 0) return;
    if (!_isAddMode && parsed < 0) return;
    _close((isAdd: _isAddMode, value: parsed));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.product.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Stok saat ini: ${widget.product.stock}',
            style: const TextStyle(
              color: DigiTheme.inkSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('Tambah (+)'),
                  selected: _isAddMode,
                  onSelected: (_) => setState(() => _isAddMode = true),
                  selectedColor: DigiTheme.inkPrimary,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _isAddMode ? Colors.white : DigiTheme.inkPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('Atur Total (=)'),
                  selected: !_isAddMode,
                  onSelected: (_) => setState(() => _isAddMode = false),
                  selectedColor: DigiTheme.inkPrimary,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: !_isAddMode ? Colors.white : DigiTheme.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              labelText: _isAddMode
                  ? 'Jumlah stok ditambahkan'
                  : 'Total stok baru',
              hintText: _isAddMode ? 'Contoh: 15' : 'Contoh: 25',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => _close(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(110, 42),
            backgroundColor: DigiTheme.accent,
          ),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
