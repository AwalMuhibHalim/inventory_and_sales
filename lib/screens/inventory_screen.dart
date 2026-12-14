import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/product.dart';
import '../providers/inventory_provider.dart';
import '../utils/formatters.dart';
import '../widgets/product_image_carousel.dart';
import 'product_form_screen.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Inventory')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Cari produk / SKU / kategori...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
              onChanged: inventory.setSearchQuery,
            ),
          ),
          Expanded(
            child: inventory.isLoading
                ? const Center(child: CircularProgressIndicator())
                : inventory.products.isEmpty
                    ? const Center(child: Text('Belum ada produk.'))
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 80),
                        itemCount: inventory.products.length,
                        itemBuilder: (context, index) {
                          final product = inventory.products[index];
                          return _ProductTile(
                            product: product,
                            lowStockThreshold: inventory.lowStockThreshold,
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProductFormScreen()),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk'),
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  final Product product;
  final int lowStockThreshold;

  const _ProductTile({
    required this.product,
    required this.lowStockThreshold,
  });

  @override
  Widget build(BuildContext context) {
    final lowStock = product.stock <= lowStockThreshold;
    final grossMargin =
        product.costPrice == null ? null : product.price - product.costPrice!;
    final marginPercent =
        grossMargin == null ? null : grossMargin / product.price * 100;
    final hppSummary = product.costPrice == null
        ? 'HPP belum diisi'
        : 'HPP ${formatCurrency(product.costPrice!)} • Laba kotor ${formatCurrency(grossMargin!)}'
            '${marginPercent == null ? '' : ' (${marginPercent.toStringAsFixed(1)}%)'}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ShadCard(
        width: double.infinity,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 52,
                height: 52,
                child: ProductImageCarousel(images: product.images, height: 52),
              ),
            ),
            title: Text(product.name),
            subtitle: Text(
              '${product.sku} • ${product.category}\n$hppSummary',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatCurrency(product.price),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Stok: ${product.stock}',
                  style: TextStyle(
                    color: lowStock
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: lowStock ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductFormScreen(product: product),
                ),
              );
            },
            onLongPress: () => _confirmDelete(context, product),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, Product product) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Produk'),
        content: Text('Yakin ingin menghapus "${product.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () async {
              await context.read<InventoryProvider>().deleteProduct(product.id);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
