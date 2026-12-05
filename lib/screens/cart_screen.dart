import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/inventory_provider.dart';
import '../utils/formatters.dart';
import '../services/receipt_service.dart';
import '../services/thermal_printer_service.dart';
import 'thermal_printer_settings_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  Future<void> _checkout(BuildContext context, double amountPaid) async {
    final cart = context.read<CartProvider>();
    final inventory = context.read<InventoryProvider>();
    final navigator = Navigator.of(context);
    final navigatorContext = navigator.context;
    final messenger = ScaffoldMessenger.of(context);

    try {
      final transaction = await cart.checkout(amountPaid: amountPaid);
      Object? inventoryRefreshError;
      try {
        await inventory.loadProducts();
      } catch (error) {
        inventoryRefreshError = error;
      }

      if (!navigatorContext.mounted) return;
      navigator.pop(true);

      showDialog(
        context: navigatorContext,
        builder: (ctx) => AlertDialog(
          title: const Text('Transaksi Berhasil'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total: ${formatCurrency(transaction.total)}\n'
                'Jumlah item: ${transaction.items.length}\n'
                '\nDibayar: ${formatCurrency(transaction.amountPaid)}'
                '\nKembalian: ${formatCurrency(transaction.changeDue)}',
              ),
              if (inventoryRefreshError != null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Transaksi berhasil, tetapi stok di tampilan belum diperbarui. '
                  'Buka kembali halaman inventory untuk memuat ulang.',
                  style: TextStyle(color: Colors.deepOrange),
                ),
              ],
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(
                    navigatorContext,
                    MaterialPageRoute(
                        builder: (_) => const ThermalPrinterSettingsScreen()));
              },
              icon: const Icon(Icons.bluetooth),
              label: const Text('Atur printer'),
            ),
            TextButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ReceiptService.print(transaction);
                } catch (error) {
                  messenger.showSnackBar(
                      SnackBar(content: Text('Struk gagal dicetak: $error')));
                }
              },
              icon: const Icon(Icons.print_outlined),
              label: const Text('Cetak struk'),
            ),
            TextButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ThermalPrinterService.printTransaction(transaction);
                  messenger.showSnackBar(const SnackBar(
                      content: Text('Struk dikirim ke printer termal')));
                } catch (error) {
                  messenger.showSnackBar(
                      SnackBar(content: Text('Cetak termal gagal: $error')));
                }
              },
              icon: const Icon(Icons.bluetooth_connected),
              label: const Text('Cetak termal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal checkout: $e')),
      );
    }
  }

  Future<void> _requestPayment(BuildContext context, CartProvider cart) async {
    final controller =
        TextEditingController(text: cart.total.toStringAsFixed(0));
    final amount = await showDialog<double>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Pembayaran tunai'),
              content: TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Uang diterima (Rp)', prefixText: 'Rp ')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Batal')),
                FilledButton(
                    onPressed: () {
                      final parsed =
                          double.tryParse(controller.text.replaceAll(',', '.'));
                      if (parsed == null ||
                          !parsed.isFinite ||
                          parsed < cart.total) {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                            content: Text(
                                'Nominal harus angka yang valid dan minimal sebesar total.')));
                        return;
                      }
                      Navigator.pop(ctx, parsed);
                    },
                    child: const Text('Lanjut'))
              ],
            ));
    controller.dispose();
    if (amount != null && context.mounted) await _checkout(context, amount);
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang'),
        actions: [
          if (!cart.isEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: cart.isCheckingOut
                  ? null
                  : () async {
                      final shouldClear = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Kosongkan keranjang?'),
                          content: const Text(
                            'Semua produk di keranjang akan dihapus.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Batal'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Kosongkan'),
                            ),
                          ],
                        ),
                      );
                      if (shouldClear == true && context.mounted) {
                        cart.clear();
                      }
                    },
              tooltip: 'Kosongkan keranjang',
            ),
        ],
      ),
      body: cart.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.shopping_cart_outlined,
                    size: 56,
                    color: colors.outline,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Keranjang masih kosong',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pilih produk untuk mulai berjualan.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
              itemCount: cart.lines.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final line = cart.lines[index];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.product.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    line.product.sku,
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Hapus produk',
                              visualDensity: VisualDensity.compact,
                              onPressed: cart.isCheckingOut
                                  ? null
                                  : () => cart.removeProduct(line.product.id),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(formatCurrency(line.product.price)),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Stok: ${line.product.stock}',
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Kurangi jumlah',
                              visualDensity: VisualDensity.compact,
                              onPressed: cart.isCheckingOut
                                  ? null
                                  : () => cart.decrementQty(line.product.id),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            SizedBox(
                              width: 28,
                              child: Text(
                                '${line.qty}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Tambah jumlah',
                              visualDensity: VisualDensity.compact,
                              onPressed: !cart.isCheckingOut &&
                                      line.qty < line.product.stock
                                  ? () => cart.incrementQty(line.product.id)
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Subtotal',
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              formatCurrency(line.subtotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    top: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total (${cart.itemCount} item)',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                        Text(
                          formatCurrency(cart.total),
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: cart.isCheckingOut
                            ? null
                            : () => _requestPayment(context, cart),
                        icon: cart.isCheckingOut
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.onPrimary,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline),
                        label: Text(
                          cart.isCheckingOut ? 'Memproses...' : 'Checkout',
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
