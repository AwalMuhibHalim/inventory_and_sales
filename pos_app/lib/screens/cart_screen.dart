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
                Navigator.push(navigatorContext, MaterialPageRoute(builder: (_) => const ThermalPrinterSettingsScreen()));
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
                  messenger.showSnackBar(SnackBar(content: Text('Struk gagal dicetak: $error')));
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
                  messenger.showSnackBar(const SnackBar(content: Text('Struk dikirim ke printer termal')));
                } catch (error) {
                  messenger.showSnackBar(SnackBar(content: Text('Cetak termal gagal: $error')));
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
    final controller = TextEditingController(text: cart.total.toStringAsFixed(0));
    final amount = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Pembayaran tunai'),
      content: TextField(controller: controller, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Uang diterima (Rp)', prefixText: 'Rp ')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), FilledButton(onPressed: () {
        final parsed = double.tryParse(controller.text.replaceAll(',', '.'));
        if (parsed == null || parsed < cart.total) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nominal harus angka dan minimal sebesar total.')));
          return;
        }
        Navigator.pop(ctx, parsed);
      }, child: const Text('Lanjut'))],
    ));
    controller.dispose();
    if (amount != null && context.mounted) await _checkout(context, amount);
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang'),
        actions: [
          if (!cart.isEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: cart.clear,
              tooltip: 'Kosongkan keranjang',
            ),
        ],
      ),
      body: cart.isEmpty
          ? const Center(child: Text('Keranjang masih kosong.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: cart.lines.length,
              itemBuilder: (context, index) {
                final line = cart.lines[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(line.product.name),
                    subtitle: Text(formatCurrency(line.product.price)),
                    leading: IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () =>
                          cart.decrementQty(line.product.id),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${line.qty}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: line.qty < line.product.stock
                              ? () => cart.incrementQty(line.product.id)
                              : null,
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () =>
                              cart.removeProduct(line.product.id),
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
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total'),
                          Text(
                            formatCurrency(cart.total),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => _requestPayment(context, cart),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Checkout'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
