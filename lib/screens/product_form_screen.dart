import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/product.dart';
import '../providers/inventory_provider.dart';
import '../widgets/product_image_carousel.dart';

class ProductFormScreen extends StatefulWidget {
  final Product? product;

  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _costPriceCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  final List<String> _images = [];
  bool _isPickingImages = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) _images.addAll(p.images);
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _skuCtrl = TextEditingController(text: p?.sku ?? '');
    _categoryCtrl = TextEditingController(text: p?.category ?? '');
    _costPriceCtrl = TextEditingController(
      text: p?.costPrice?.toStringAsFixed(0) ?? '',
    );
    _priceCtrl = TextEditingController(
        text: p != null ? p.price.toStringAsFixed(0) : '');
    _stockCtrl =
        TextEditingController(text: p != null ? p.stock.toString() : '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _categoryCtrl.dispose();
    _costPriceCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final inventory = context.read<InventoryProvider>();
    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final category = _categoryCtrl.text.trim();
    final costPrice =
        double.parse(_costPriceCtrl.text.trim().replaceAll(',', '.'));
    final price = double.parse(_priceCtrl.text.trim().replaceAll(',', '.'));
    final stock = int.parse(_stockCtrl.text.trim());

    try {
      if (_isEditing) {
        final updated = widget.product!.copyWith(
          name: name,
          sku: sku,
          category: category,
          costPrice: costPrice,
          price: price,
          stock: stock,
          images: List.unmodifiable(_images),
        );
        await inventory.updateProduct(updated);
      } else {
        await inventory.addProduct(
          name: name,
          sku: sku,
          category: category,
          costPrice: costPrice,
          price: price,
          stock: stock,
          images: List.unmodifiable(_images),
        );
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Produk gagal disimpan: $e')));
    }
  }

  Future<void> _pickImages() async {
    setState(() => _isPickingImages = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
        withData: true,
      );
      if (result != null && mounted) {
        final selected = result.files
            .where((file) => file.bytes != null)
            .map((file) => base64Encode(file.bytes!));
        setState(() => _images.addAll(selected));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gambar gagal dimuat: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingImages = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Produk' : 'Tambah Produk'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ShadCard(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Foto Produk (${_images.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: ProductImageCarousel(images: _images, height: 190),
                  ),
                  const SizedBox(height: 12),
                  ShadButton.outline(
                    width: double.infinity,
                    onPressed: _isPickingImages ? null : _pickImages,
                    leading: _isPickingImages
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_photo_alternate_outlined),
                    child: const Text('Pilih beberapa gambar'),
                  ),
                  if (_images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 78,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                base64Decode(_images[index]),
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              top: 0,
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _images.removeAt(index)),
                                child: const CircleAvatar(
                                  radius: 12,
                                  backgroundColor: Colors.black54,
                                  child: Icon(
                                    Icons.close,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            ShadCard(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Informasi Produk',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Nama Produk'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _skuCtrl,
                    decoration: const InputDecoration(labelText: 'SKU / Kode'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _categoryCtrl,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _costPriceCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Harga HPP / Modal',
                      prefixText: 'Rp ',
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Wajib diisi';
                      final value =
                          double.tryParse(v.trim().replaceAll(',', '.'));
                      if (value == null || !value.isFinite || value < 0) {
                        return 'HPP harus angka nol atau lebih';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _priceCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Harga Jual (Rp)',
                      prefixText: 'Rp ',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Wajib diisi';
                      final value =
                          double.tryParse(v.trim().replaceAll(',', '.'));
                      if (value == null || !value.isFinite || value <= 0) {
                        return 'Harga harus lebih dari 0';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _stockCtrl,
                    decoration: const InputDecoration(labelText: 'Stok Awal'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Wajib diisi';
                      final value = int.tryParse(v.trim());
                      if (value == null || value < 0) {
                        return 'Stok harus bilangan bulat 0 atau lebih';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  ShadButton(
                    width: double.infinity,
                    onPressed: _save,
                    leading: const Icon(Icons.save_outlined),
                    child: Text(
                      _isEditing ? 'Simpan Perubahan' : 'Simpan Produk',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
