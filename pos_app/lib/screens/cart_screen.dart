import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/transaction.dart';
import '../providers/cart_provider.dart';
import '../providers/inventory_provider.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';
import '../services/receipt_service.dart';
import '../services/thermal_printer_service.dart';
import '../utils/receipt_formatter.dart';
import 'thermal_printer_settings_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _channelFormKey = GlobalKey<FormState>();
  final _commissionController = TextEditingController();
  final Map<SalesChannel, double> _platformRates = {};
  SalesChannel _selectedChannel = SalesChannel.store;
  bool _ratesLoading = true;
  String? _ratesError;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _loadPlatformRates();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final cart = context.read<CartProvider>();
    _selectedChannel = cart.salesChannel;
    _commissionController.text = cart.commissionRate.toString();
    _initialized = true;
  }

  @override
  void dispose() {
    _commissionController.dispose();
    super.dispose();
  }

  Future<void> _loadPlatformRates() async {
    try {
      final rates = await DBHelper.instance.getPlatformCommissionRates();
      if (mounted) setState(() => _platformRates.addAll(rates));
    } on Exception catch (error) {
      if (mounted) setState(() => _ratesError = error.toString());
    } finally {
      if (mounted) setState(() => _ratesLoading = false);
    }
  }

  double? _parseCommissionRate(String value) {
    final rate = double.tryParse(value.trim().replaceAll(',', '.'));
    if (rate == null || !rate.isFinite || rate < 0 || rate >= 100) {
      return null;
    }
    return rate;
  }

  String? _validateCommissionRate(String? value) =>
      _parseCommissionRate(value ?? '') == null
          ? 'Komisi harus 0 sampai kurang dari 100%'
          : null;

  void _selectChannel(SalesChannel channel, CartProvider cart) {
    final rate = channel.isPlatform ? _platformRates[channel] ?? 0.0 : 0.0;
    setState(() {
      _selectedChannel = channel;
      _commissionController.text = rate.toString();
    });
    cart.setSalesChannel(channel, rate);
  }

  Widget _buildChannelCard(CartProvider cart) => Form(
        key: _channelFormKey,
        child: ShadCard(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<SalesChannel>(
                value: _selectedChannel,
                decoration: const InputDecoration(
                  labelText: 'Saluran penjualan',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: SalesChannel.values
                    .map(
                      (channel) => DropdownMenuItem(
                        value: channel,
                        child: Text(channel.label),
                      ),
                    )
                    .toList(),
                onChanged: _ratesLoading
                    ? null
                    : (channel) {
                        if (channel != null) _selectChannel(channel, cart);
                      },
              ),
              if (_ratesLoading) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
              if (_ratesError != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Tarif default gagal dimuat: $_ratesError. Masukkan tarif transaksi secara manual.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (_selectedChannel.isPlatform) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _commissionController,
                  decoration: InputDecoration(
                    labelText: 'Komisi ${_selectedChannel.label}',
                    suffixText: '%',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: _validateCommissionRate,
                  onChanged: (value) {
                    final rate = _parseCommissionRate(value);
                    if (rate != null) {
                      cart.setSalesChannel(_selectedChannel, rate);
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Harga platform dihitung gross-up agar setelah komisi, pendapatan mendekati harga jual biasa.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                _summaryLine('Harga jual biasa', cart.baseTotal),
                _summaryLine('Komisi platform', cart.platformFee),
                _summaryLine('Pendapatan bersih', cart.netTotal, bold: true),
              ],
            ],
          ),
        ),
      );

  Widget _summaryLine(String label, double amount, {bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(
              formatCurrency(amount),
              style: TextStyle(fontWeight: bold ? FontWeight.bold : null),
            ),
          ],
        ),
      );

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
                'Saluran: ${transaction.salesChannel.label}\n'
                '${transaction.salesChannel.isPlatform ? 'Komisi: ${formatCurrency(transaction.platformFee)}\nPendapatan bersih: ${formatCurrency(transaction.netTotal)}\n' : ''}'
                'Jumlah item: ${transaction.items.length}\n'
                '${transaction.salesChannel.isPlatform ? 'Total order platform: ${formatCurrency(transaction.total)}' : '\nDibayar: ${formatCurrency(transaction.amountPaid)}\nKembalian: ${formatCurrency(transaction.changeDue)}'}',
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
              label: const Text('Cetak struk pelanggan'),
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
              label: const Text('Cetak termal pelanggan'),
            ),
            TextButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ThermalPrinterService.printTransaction(
                    transaction,
                    mode: ReceiptPrintMode.internal,
                  );
                  messenger.showSnackBar(const SnackBar(
                    content: Text('Rincian kasir dikirim ke printer termal'),
                  ));
                } catch (error) {
                  messenger.showSnackBar(
                    SnackBar(
                        content: Text('Rincian kasir gagal dicetak: $error')),
                  );
                }
              },
              icon: const Icon(Icons.summarize_outlined),
              label: const Text('Cetak rincian kasir'),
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
    if (_selectedChannel.isPlatform) {
      if (!(_channelFormKey.currentState?.validate() ?? false)) return;
      await _checkout(context, cart.total);
      return;
    }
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
                      if (parsed == null || parsed < cart.total) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text(
                                'Nominal harus angka dan minimal sebesar total.')));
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
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.shopping_cart_outlined,
                    size: 56,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Keranjang masih kosong',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pilih produk untuk mulai berjualan.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: cart.lines.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return _buildChannelCard(cart);
                final line = cart.lines[index - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ShadCard(
                    width: double.infinity,
                    padding: EdgeInsets.zero,
                    child: Material(
                      color: Colors.transparent,
                      child: ListTile(
                        title: Text(line.product.name),
                        subtitle: Text(
                          cart.salesChannel.isPlatform
                              ? 'Harga jual: ${formatCurrency(line.product.price)}\n'
                                  'Harga ${cart.salesChannel.label}: ${formatCurrency(cart.unitPrice(line.product))}'
                              : formatCurrency(line.product.price),
                        ),
                        leading: IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => cart.decrementQty(line.product.id),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${line.qty}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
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
                    ),
                  ),
                );
              },
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ShadCard(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            cart.salesChannel.isPlatform
                                ? 'Total order ${cart.salesChannel.label}'
                                : 'Total',
                          ),
                          Text(
                            formatCurrency(cart.total),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      if (cart.salesChannel.isPlatform) ...[
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Komisi: ${formatCurrency(cart.platformFee)} • Bersih: ${formatCurrency(cart.netTotal)}',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ShadButton(
                          width: double.infinity,
                          onPressed: () => _requestPayment(context, cart),
                          leading: const Icon(Icons.check_circle_outline),
                          child: Text(
                            cart.salesChannel.isPlatform
                                ? 'Catat penjualan ${cart.salesChannel.label}'
                                : 'Checkout',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
