import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../models/product.dart';
import '../providers/inventory_provider.dart';
import '../services/db_helper.dart';
import '../services/price_list_ocr_service.dart';
import '../widgets/product_image_carousel.dart';
import '../widgets/price_list_product_review_dialog.dart';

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
  late final TextEditingController _costPriceCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  final List<String> _images = [];
  List<String> _categories = [];
  List<PriceListProduct> _priceListQueue = [];
  int _priceListTotal = 0;
  String? _selectedCategory;
  bool _isLoadingCategories = true;
  bool _isPickingImages = false;
  bool _isScanningPriceList = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) _images.addAll(p.images);
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _skuCtrl = TextEditingController(text: p?.sku ?? '');
    _selectedCategory = p?.category;
    _costPriceCtrl = TextEditingController(
      text: p?.costPrice?.toStringAsFixed(0) ?? '',
    );
    _priceCtrl = TextEditingController(
        text: p != null ? p.price.toStringAsFixed(0) : '');
    _stockCtrl =
        TextEditingController(text: p != null ? p.stock.toString() : '');
    _loadCategories();
    if (p == null) _loadSkuPreview();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _costPriceCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSkuPreview() async {
    try {
      final sku = await DBHelper.instance.getNextProductSku();
      if (mounted) setState(() => _skuCtrl.text = sku);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('SKU otomatis gagal dibuat: $error')),
        );
      }
    }
  }

  Future<void> _loadCategories({String? preferredCategory}) async {
    try {
      var categories = await DBHelper.instance.getCategories();
      final existingCategory = widget.product?.category.trim();
      if (existingCategory != null &&
          existingCategory.isNotEmpty &&
          !categories.any(
            (category) =>
                category.toLowerCase() == existingCategory.toLowerCase(),
          )) {
        await DBHelper.instance.addCategory(existingCategory);
        categories = await DBHelper.instance.getCategories();
      }

      if (!mounted) return;
      final preferred =
          preferredCategory ?? _selectedCategory ?? existingCategory;
      final selectedCategory = categories.cast<String?>().firstWhere(
            (category) =>
                category?.toLowerCase() == preferred?.toLowerCase(),
            orElse: () => null,
          );
      setState(() {
        _categories = categories;
        _selectedCategory = selectedCategory;
        _isLoadingCategories = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _isLoadingCategories = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Master kategori gagal dimuat: $error')),
        );
      }
    }
  }

  Future<void> _addCategory() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tambah kategori master'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nama kategori'),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(dialogContext, value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (name == null || !mounted) return;
    try {
      await DBHelper.instance.addCategory(name);
      await _loadCategories(preferredCategory: name);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kategori gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _scanPriceList() async {
    if (_isScanningPriceList || _priceListQueue.isNotEmpty) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    setState(() => _isScanningPriceList = true);
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        imageQuality: 95,
      );
      if (image == null || !mounted) return;

      final products =
          await PriceListOcrService().recognizePriceList(image.path);
      if (!mounted) return;
      if (products.isEmpty) {
        throw StateError(
          'Tidak ada pasangan nama produk dan harga yang terbaca. Coba foto yang lebih jelas.',
        );
      }

      final selected = await showPriceListProductReviewDialog(
        context,
        products,
      );
      if (selected == null || selected.isEmpty || !mounted) return;

      setState(() {
        _priceListQueue = selected;
        _priceListTotal = selected.length;
        _nameCtrl.text = selected.first.name;
        _priceCtrl.text = selected.first.price.toStringAsFixed(0);
        _costPriceCtrl.clear();
        _stockCtrl.clear();
      });
      await _loadSkuPreview();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Price list gagal dibaca: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanningPriceList = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final inventory = context.read<InventoryProvider>();
    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final category = _selectedCategory!;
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

      if (!_isEditing && _priceListQueue.length > 1) {
        final nextQueue = _priceListQueue.skip(1).toList();
        setState(() {
          _priceListQueue = nextQueue;
          _nameCtrl.text = nextQueue.first.name;
          _skuCtrl.clear();
          _costPriceCtrl.clear();
          _priceCtrl.text = nextQueue.first.price.toStringAsFixed(0);
          _stockCtrl.clear();
        });
        await _loadSkuPreview();
        if (mounted) {
          final position = _priceListTotal - nextQueue.length + 1;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Produk tersimpan. Periksa produk $position dari $_priceListTotal.',
              ),
            ),
          );
        }
        return;
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Produk gagal disimpan: $e')));
      }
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
                  if (!_isEditing) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _isScanningPriceList ||
                              _priceListQueue.isNotEmpty
                          ? null
                          : _scanPriceList,
                      icon: _isScanningPriceList
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        _isScanningPriceList
                            ? 'Membaca price list...'
                            : 'Isi dari foto price list',
                      ),
                    ),
                    if (_priceListQueue.isNotEmpty) ...[
                      Text(
                        'Price list • Produk '
                        '${_priceListTotal - _priceListQueue.length + 1} '
                        'dari $_priceListTotal. Periksa nama dan harga, lalu '
                        'isi HPP, stok, dan kategori.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _priceListQueue = [];
                          _priceListTotal = 0;
                        }),
                        icon: const Icon(Icons.close),
                        label: const Text('Batalkan sisa impor'),
                      ),
                    ],
                    const SizedBox(height: 14),
                  ] else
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
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'SKU / Kode',
                      helperText: 'Dibuat otomatis dengan format P00001.',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedCategory,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Kategori master',
                            hintText: _isLoadingCategories
                                ? 'Memuat kategori...'
                                : 'Pilih kategori',
                          ),
                          items: _categories
                              .map(
                                (category) => DropdownMenuItem(
                                  value: category,
                                  child: Text(
                                    category,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: _isLoadingCategories
                              ? null
                              : (category) => setState(
                                    () => _selectedCategory = category,
                                  ),
                          validator: (value) => value == null
                              ? 'Pilih atau tambahkan kategori'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: IconButton(
                          tooltip: 'Tambah kategori master',
                          onPressed:
                              _isLoadingCategories ? null : _addCategory,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ),
                    ],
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
