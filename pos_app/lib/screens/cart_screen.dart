import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:uuid/uuid.dart';

import '../models/scheduled_order.dart';
import '../models/discount_promo.dart';
import '../models/transaction.dart';
import '../providers/cart_provider.dart';
import '../providers/inventory_provider.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';
import '../services/receipt_service.dart';
import '../services/thermal_printer_service.dart';
import '../utils/receipt_formatter.dart';
import 'bank_accounts_screen.dart';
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
  List<DiscountPromo> _availablePromos = [];
  bool _promosLoading = true;
  String? _promosError;

  @override
  void initState() {
    super.initState();
    _loadPlatformRates();
    _loadPromos();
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

    Future<void> _loadPromos() async {
      try {
        final now = DateTime.now();
        final promos =
            (await DBHelper.instance.getDiscountPromos(activeOnly: true))
                .where((promo) => promo.isAvailableAt(now))
                .toList();
        if (!mounted) return;
        final cart = context.read<CartProvider>();
        final availableIds = promos.map((promo) => promo.id).toSet();
        for (final line in cart.lines) {
          if (line.promo != null && !availableIds.contains(line.promo!.id)) {
            cart.setItemPromo(line.product.id, null);
          }
        }
        if (cart.transactionPromo != null &&
            !availableIds.contains(cart.transactionPromo!.id)) {
          cart.setTransactionPromo(null);
        }
        setState(() {
          _availablePromos = promos;
          _promosError = null;
        });
      } on Exception catch (error) {
        if (mounted) setState(() => _promosError = error.toString());
      } finally {
        if (mounted) setState(() => _promosLoading = false);
      }
    }

    String _promoLabel(DiscountPromo promo) =>
        '${promo.name} (${promo.type == DiscountPromoType.percentage ? '${promo.value}%' : formatCurrency(promo.value)})';

    DiscountPromo? _promoById(List<DiscountPromo> promos, String? id) {
      if (id == null || id.isEmpty) return null;
      for (final promo in promos) {
        if (promo.id == id) return promo;
      }
      return null;
    }

    Widget _itemPromoPicker(CartProvider cart, CartLine line) {
      final promos = _availablePromos
          .where((promo) => promo.scope == DiscountPromoScope.item)
          .toList();
      return DropdownButtonFormField<String>(
        value: line.promo?.id ?? '',
        decoration: const InputDecoration(
          labelText: 'Diskon item',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          const DropdownMenuItem(value: '', child: Text('Tanpa diskon')),
          ...promos.map(
            (promo) => DropdownMenuItem(
              value: promo.id,
              child: Text(_promoLabel(promo), overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
        onChanged: _promosLoading || cart.isCheckingOut
            ? null
            : (id) => cart.setItemPromo(
                  line.product.id,
                  _promoById(promos, id),
                ),
      );
    }

    Widget _transactionPromoPicker(CartProvider cart) {
      final promos = _availablePromos
          .where((promo) => promo.scope == DiscountPromoScope.transaction)
          .toList();
      return DropdownButtonFormField<String>(
        value: cart.transactionPromo?.id ?? '',
        decoration: const InputDecoration(
          labelText: 'Diskon transaksi',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          const DropdownMenuItem(value: '', child: Text('Tanpa promo')),
          ...promos.map(
            (promo) => DropdownMenuItem(
              value: promo.id,
              child: Text(_promoLabel(promo), overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
        onChanged: _promosLoading || cart.isCheckingOut
            ? null
            : (id) => cart.setTransactionPromo(_promoById(promos, id)),
      );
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
                onChanged: _ratesLoading || cart.isCheckingOut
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
                  enabled: !cart.isCheckingOut,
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
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal checkout: $e')),
      );
    }
  }

  Future<void> _scheduleOrder(CartProvider cart) async {
    var bankAccounts = await DBHelper.instance.getBankAccounts();
    if (!mounted) return;
    if (bankAccounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tambahkan rekening di master data terlebih dahulu.'),
        ),
      );
      await Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const BankAccountsScreen()),
      );
      if (!mounted) return;
      bankAccounts = await DBHelper.instance.getBankAccounts();
      if (!mounted) return;
      if (bankAccounts.isEmpty) return;
    }

    final customerController = TextEditingController();
    final notesController = TextEditingController();
    final shippingCostController = TextEditingController(text: '0');
    final shippingAddressController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var selectedBankAccountId = bankAccounts.first.id;
    var dueDate = DateTime.now().add(const Duration(hours: 24));
    TimeOfDay dueTime = TimeOfDay(hour: dueDate.hour, minute: dueDate.minute);

    if (!mounted) return;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Jadwalkan pemesanan'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: customerController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama pemesan',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validateRequiredField,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: shippingCostController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Biaya pengiriman',
                      prefixText: 'Rp ',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final parsed = double.tryParse(
                        (value ?? '').trim().replaceAll(',', '.'),
                      );
                      return parsed == null || !parsed.isFinite || parsed < 0
                          ? 'Masukkan biaya pengiriman yang valid'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: shippingAddressController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Alamat pengiriman',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validateRequiredField,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedBankAccountId,
                    decoration: const InputDecoration(
                      labelText: 'Rekening pembayaran',
                      border: OutlineInputBorder(),
                    ),
                    items: bankAccounts
                        .map(
                          (account) => DropdownMenuItem(
                            value: account.id,
                            child: Text(
                              '${account.bankName} • ${account.accountNumber}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedBankAccountId = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Catatan',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: dueDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setDialogState(() => dueDate = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              dueTime.hour,
                              dueTime.minute,
                            ));
                      }
                    },
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(
                      '${dueDate.day}/${dueDate.month}/${dueDate.year}',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: dueTime,
                      );
                      if (picked != null) {
                        setDialogState(() {
                          dueTime = picked;
                          dueDate = DateTime(
                            dueDate.year,
                            dueDate.month,
                            dueDate.day,
                            picked.hour,
                            picked.minute,
                          );
                        });
                      }
                    },
                    icon: const Icon(Icons.access_time),
                    label: Text(dueTime.format(context)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Simpan jadwal'),
            ),
          ],
        ),
      ),
    );
    final customerName = customerController.text.trim();
    final notes = notesController.text.trim();
    final shippingAddress = shippingAddressController.text.trim();
    final shippingCost = double.tryParse(
      shippingCostController.text.trim().replaceAll(',', '.'),
    );
    customerController.dispose();
    notesController.dispose();
    shippingCostController.dispose();
    shippingAddressController.dispose();
    if (result != true || !mounted) return;

    if (!dueDate.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waktu jatuh tempo harus di masa depan')),
      );
      return;
    }
    if (shippingCost == null || !shippingCost.isFinite || shippingCost < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Biaya pengiriman tidak valid')),
      );
      return;
    }
    final selectedAccount = bankAccounts.firstWhere(
      (account) => account.id == selectedBankAccountId,
    );

    final order = ScheduledOrder(
      id: const Uuid().v4(),
      customerName: customerName,
      shippingCost: shippingCost,
      shippingAddress: shippingAddress,
      bankAccountId: selectedAccount.id,
      bankName: selectedAccount.bankName,
      accountHolder: selectedAccount.accountHolder,
      accountNumber: selectedAccount.accountNumber,
      dueAt: dueDate,
      createdAt: DateTime.now(),
      notes: notes,
      total: cart.total,
      salesChannel: cart.salesChannel.name,
      commissionRate: cart.commissionRate,
      discountAmount: cart.discountTotal,
      transactionDiscount: cart.transactionDiscount,
      promoId: cart.transactionPromo?.id,
      promoName: cart.transactionPromo?.name,
      items: cart.lines
          .map(
            (line) => ScheduledOrderItem(
              productId: line.product.id,
              productName: line.product.name,
              price: cart.unitPrice(line.product),
              qty: line.qty,
              discountAmount: cart.lineDiscount(line),
              promoId: line.promo?.id,
              promoName: line.promo?.name,
            ),
          )
          .toList(),
    );
    await DBHelper.instance.insertScheduledOrder(order);
    cart.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pemesanan terjadwal berhasil disimpan')),
      );
    }
  }

  String? _validateRequiredField(String? value) =>
      value == null || value.trim().isEmpty ? 'Wajib diisi' : null;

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
              itemCount: cart.lines.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == 0) return _buildChannelCard(cart);
                final line = cart.lines[index - 1];
                return ShadCard(
                  width: double.infinity,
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
                      _itemPromoPicker(cart, line),
                      if (line.promo != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Diskon: -${formatCurrency(cart.lineDiscount(line))}',
                            style: TextStyle(color: colors.primary),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Harga jual: ${formatCurrency(line.product.price)}',
                                ),
                                if (cart.salesChannel.isPlatform)
                                  Text(
                                    'Harga ${cart.salesChannel.label}: ${formatCurrency(cart.unitPrice(line.product))}',
                                  ),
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
                            'Subtotal setelah diskon',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            formatCurrency(cart.lineTotal(line)),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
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
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_promosLoading) const LinearProgressIndicator(),
                      if (_promosError != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Promo gagal dimuat: $_promosError',
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      _transactionPromoPicker(cart),
                      const SizedBox(height: 8),
                      if (cart.discountTotal > 0) ...[
                        _summaryLine('Subtotal sebelum diskon', cart.subtotal),
                        if (cart.itemsDiscount > 0)
                          _summaryLine('Diskon item', -cart.itemsDiscount),
                        if (cart.transactionDiscount > 0)
                          _summaryLine(
                            'Diskon transaksi',
                            -cart.transactionDiscount,
                          ),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            cart.salesChannel.isPlatform
                                ? 'Total order platform (${cart.itemCount} item)'
                                : 'Total (${cart.itemCount} item)',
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
                      if (cart.salesChannel.isPlatform) ...[
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Diterima setelah komisi: ${formatCurrency(cart.netTotal)}',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: cart.isCheckingOut
                              ? null
                              : () => _scheduleOrder(cart),
                          icon: const Icon(Icons.schedule_outlined),
                          label: const Text('Jadwalkan pemesanan'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ShadButton(
                          width: double.infinity,
                          onPressed: cart.isCheckingOut
                              ? null
                              : () => _requestPayment(context, cart),
                          leading: cart.isCheckingOut
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colors.onPrimary,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline),
                          child: Text(
                            cart.isCheckingOut
                                ? 'Memproses...'
                                : cart.salesChannel.isPlatform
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
