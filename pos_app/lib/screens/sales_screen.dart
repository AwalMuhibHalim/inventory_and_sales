import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../providers/cart_provider.dart';
import '../providers/inventory_provider.dart';
import '../utils/formatters.dart';
import '../widgets/product_image_carousel.dart';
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
    final cart = context.watch<CartProvider>();

    final products = inventory.products.where((p) {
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
              if (cart.itemCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: CircleAvatar(
                    radius: 8,
                    backgroundColor: Colors.red,
                    child: Text(
                      '${cart.itemCount}',
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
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
              decoration: InputDecoration(
                hintText: 'Cari produk...',
                prefixIcon: const Icon(Icons.search),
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
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.72,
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
                                : () => cart.addProduct(product),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: ProductImageCarousel(
                                      images: product.images,
                                      height: 112,
                                    ),
                                  ),
                                  Text(
                                    product.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    formatCurrency(product.price),
                                    style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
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
                  ),
          ),
        ],
      ),
      floatingActionButton: cart.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _openCart,
              icon: const Icon(Icons.shopping_cart_checkout),
              label: Text('Bayar (${formatCurrency(cart.total)})'),
            ),
    );
  }
}
