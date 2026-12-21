import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../providers/cart_provider.dart';
import '../providers/inventory_provider.dart';
import '../utils/formatters.dart';
import '../widgets/product_image_carousel.dart';
import 'barcode_scanner_screen.dart';
import 'cart_screen.dart';
import 'thermal_printer_settings_screen.dart';
import 'scheduled_orders_screen.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({
    super.key,
    this.onTransactionCompleted,
  });

  final VoidCallback? onTransactionCompleted;

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    final sku = barcode?.trim();
    if (sku == null || sku.isEmpty || !mounted) return;

    setState(() {
      _query = sku;
      _searchController.text = sku;
    });
    final found = context.read<InventoryProvider>().allProducts.any(
          (product) => product.sku.toLowerCase() == sku.toLowerCase(),
        );
    if (!found) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Produk dengan barcode "$sku" tidak ditemukan')),
      );
    }
  }

  Future<void> _openCart() async {
    final completed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CartScreen()),
    );
    if (completed == true && mounted) {
      widget.onTransactionCompleted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();

    final products = inventory.allProducts.where((p) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penjualan'),
        actions: [
          IconButton(
            tooltip: 'Pemesanan terjadwal',
            icon: const Icon(Icons.schedule_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ScheduledOrdersScreen(
                  onTransactionCompleted: widget.onTransactionCompleted,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Printer termal',
            icon: const Icon(Icons.print_outlined),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ThermalPrinterSettingsScreen())),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart),
                onPressed: _openCart,
              ),
              Selector<CartProvider, int>(
                selector: (_, cart) => cart.itemCount,
                builder: (context, itemCount, _) {
                  if (itemCount == 0) return const SizedBox.shrink();
                  return Positioned(
                    right: 6,
                    top: 6,
                    child: CircleAvatar(
                      radius: 8,
                      backgroundColor: Colors.red,
                      child: Text(
                        '$itemCount',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama, SKU, atau scan barcode...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Scan barcode produk',
                  onPressed: _scanBarcode,
                  icon: const Icon(Icons.qr_code_scanner),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: products.isEmpty
                ? const Center(child: Text('Produk tidak ditemukan.'))
                : LayoutBuilder(
                    builder: (context, constraints) {
                      const spacing = 10.0;
                      final gridWidth = constraints.maxWidth - 24;
                      final crossAxisCount = ((gridWidth + spacing) / 230)
                          .floor()
                          .clamp(2, 5)
                          .toInt();
                      final cardWidth =
                          (gridWidth - (crossAxisCount - 1) * spacing) /
                              crossAxisCount;
                      final imageHeight =
                          (cardWidth * 0.72).clamp(104.0, 170.0).toDouble();
                      final cardHeight = imageHeight + 108;

                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: spacing,
                          mainAxisSpacing: spacing,
                          childAspectRatio: cardWidth / cardHeight,
                        ),
                        itemCount: products.length,
                        itemBuilder: (context, index) {
                          final product = products[index];
                          final outOfStock = product.stock <= 0;

                          return ShadCard(
                            width: double.infinity,
                            padding: EdgeInsets.zero,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: outOfStock
                                    ? null
                                    : () => context
                                        .read<CartProvider>()
                                        .addProduct(product),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: ColoredBox(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .surfaceContainerHighest,
                                          child: ProductImageCarousel(
                                            images: product.images,
                                            height: imageHeight,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        product.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        formatCurrency(product.price),
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        outOfStock
                                            ? 'Stok habis'
                                            : 'Stok: ${product.stock}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: outOfStock
                                              ? Colors.red
                                              : Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton:
          Selector<CartProvider, ({bool isEmpty, double total})>(
        selector: (_, cart) => (isEmpty: cart.isEmpty, total: cart.total),
        builder: (context, cart, _) {
          if (cart.isEmpty) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: _openCart,
            icon: const Icon(Icons.shopping_cart_checkout),
            label: Text('Bayar (${formatCurrency(cart.total)})'),
          );
        },
      ),
    );
  }
}
