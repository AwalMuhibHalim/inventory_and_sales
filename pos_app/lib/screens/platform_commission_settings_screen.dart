import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/transaction.dart';
import '../services/db_helper.dart';

class PlatformCommissionSettingsScreen extends StatefulWidget {
  const PlatformCommissionSettingsScreen({super.key});

  @override
  State<PlatformCommissionSettingsScreen> createState() =>
      _PlatformCommissionSettingsScreenState();
}

class _PlatformCommissionSettingsScreenState
    extends State<PlatformCommissionSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = {
    SalesChannel.gojek: TextEditingController(text: '0'),
    SalesChannel.shopee: TextEditingController(text: '0'),
    SalesChannel.grab: TextEditingController(text: '0'),
  };
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadRates();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRates() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final rates = await DBHelper.instance.getPlatformCommissionRates();
      if (!mounted) return;
      for (final entry in rates.entries) {
        _controllers[entry.key]!.text = entry.value.toString();
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  double? _rateValue(String value) {
    final rate = double.tryParse(value.trim().replaceAll(',', '.'));
    if (rate == null || !rate.isFinite || rate < 0 || rate >= 100) {
      return null;
    }
    return rate;
  }

  String? _validateRate(String? value, SalesChannel channel) {
    if (_rateValue(value ?? '') == null) {
      return 'Masukkan komisi 0 sampai kurang dari 100%';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final rates = {
      for (final channel in _controllers.keys)
        channel: _rateValue(_controllers[channel]!.text)!,
    };
    setState(() => _isSaving = true);
    try {
      await DBHelper.instance.savePlatformCommissionRates(rates);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Komisi platform berhasil disimpan')),
      );
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan komisi platform: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Komisi E-commerce')),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ShadCard(
                      width: double.infinity,
                      padding: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tarif komisi default',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Tarif ini dipakai saat memilih platform di keranjang. Tarif dapat disesuaikan untuk transaksi tertentu dan tarif yang dipakai akan disimpan pada transaksi.',
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Harga platform = harga jual ÷ (1 − komisi/100), agar pendapatan bersih mendekati harga jual biasa.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_loadError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Text(
                          'Gagal memuat tarif: $_loadError',
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ..._controllers.keys.map(
                      (channel) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextFormField(
                          controller: _controllers[channel],
                          enabled: !_isSaving,
                          decoration: InputDecoration(
                            labelText: 'Komisi ${channel.label}',
                            suffixText: '%',
                            border: const OutlineInputBorder(),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (value) => _validateRate(value, channel),
                        ),
                      ),
                    ),
                    ShadButton(
                      width: double.infinity,
                      onPressed: _isSaving ? null : _save,
                      leading: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      child: Text(_isSaving ? 'Menyimpan...' : 'Simpan tarif'),
                    ),
                  ],
                ),
              ),
      );
}
