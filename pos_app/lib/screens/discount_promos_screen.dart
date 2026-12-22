import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/discount_promo.dart';
import '../services/db_helper.dart';
import '../utils/formatters.dart';

class DiscountPromosScreen extends StatefulWidget {
  const DiscountPromosScreen({super.key});

  @override
  State<DiscountPromosScreen> createState() => _DiscountPromosScreenState();
}

class _DiscountPromosScreenState extends State<DiscountPromosScreen> {
  Future<List<DiscountPromo>> _promos = DBHelper.instance.getDiscountPromos();

  Future<void> _refresh() async {
    final promos = DBHelper.instance.getDiscountPromos();
    setState(() => _promos = promos);
    await promos;
  }

  Future<void> _save([DiscountPromo? existing]) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final valueController = TextEditingController(
      text: existing?.value.toString() ?? '',
    );
    var scope = existing?.scope ?? DiscountPromoScope.item;
    var type = existing?.type ?? DiscountPromoType.percentage;
    var startsAt = existing?.startsAt ?? DateUtils.dateOnly(DateTime.now());
    var endsAt =
        existing?.endsAt ?? DateTime.now().add(const Duration(days: 7));
    var isActive = existing?.isActive ?? true;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Tambah promo' : 'Edit promo'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nama promo',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Nama promo wajib diisi'
                              : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<DiscountPromoScope>(
                      value: scope,
                      decoration: const InputDecoration(
                        labelText: 'Penerapan',
                        border: OutlineInputBorder(),
                      ),
                      items: DiscountPromoScope.values
                          .map((item) => DropdownMenuItem(
                                value: item,
                                child: Text(item.label),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setDialogState(() => scope = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<DiscountPromoType>(
                            value: type,
                            decoration: const InputDecoration(
                              labelText: 'Jenis diskon',
                              border: OutlineInputBorder(),
                            ),
                            items: DiscountPromoType.values
                                .map((item) => DropdownMenuItem(
                                      value: item,
                                      child: Text(item.label),
                                    ))
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setDialogState(() => type = value);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: valueController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Nilai diskon',
                              prefixText: type == DiscountPromoType.nominal
                                  ? 'Rp '
                                  : null,
                              suffixText: type == DiscountPromoType.percentage
                                  ? '%'
                                  : null,
                              border: const OutlineInputBorder(),
                            ),
                            validator: (value) {
                              final amount = double.tryParse(
                                (value ?? '').trim().replaceAll(',', '.'),
                              );
                              if (amount == null ||
                                  !amount.isFinite ||
                                  amount <= 0 ||
                                  (type == DiscountPromoType.percentage &&
                                      amount > 100)) {
                                return type == DiscountPromoType.percentage
                                    ? 'Masukkan 0 sampai 100%'
                                    : 'Masukkan nominal lebih dari 0';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: startsAt,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) {
                                setDialogState(() {
                                  startsAt = DateUtils.dateOnly(picked);
                                  if (endsAt.isBefore(startsAt)) {
                                    endsAt = DateTime(
                                      startsAt.year,
                                      startsAt.month,
                                      startsAt.day,
                                      23,
                                      59,
                                      59,
                                    );
                                  }
                                });
                              }
                            },
                            icon: const Icon(Icons.event_outlined),
                            label: Text('Mulai ${_dateLabel(startsAt)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: endsAt,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) {
                                setDialogState(() {
                                  endsAt = DateTime(
                                    picked.year,
                                    picked.month,
                                    picked.day,
                                    23,
                                    59,
                                    59,
                                    999,
                                  );
                                });
                              }
                            },
                            icon: const Icon(Icons.event_available_outlined),
                            label: Text('Sampai ${_dateLabel(endsAt)}'),
                          ),
                        ),
                      ],
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Status aktif'),
                      value: isActive,
                      onChanged: (value) =>
                          setDialogState(() => isActive = value ?? false),
                    ),
                  ],
                ),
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    final name = nameController.text.trim();
    final value = double.tryParse(
      valueController.text.trim().replaceAll(',', '.'),
    );
    nameController.dispose();
    valueController.dispose();
    if (saved != true || value == null || !mounted) return;

    try {
      await DBHelper.instance.saveDiscountPromo(
        DiscountPromo(
          id: existing?.id ?? const Uuid().v4(),
          name: name,
          scope: scope,
          type: type,
          value: value,
          startsAt: startsAt,
          endsAt: endsAt,
          isActive: isActive,
        ),
      );
      await _refresh();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Promo gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _delete(DiscountPromo promo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus promo?'),
        content: Text('Promo "${promo.name}" akan dihapus dari master.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DBHelper.instance.deleteDiscountPromo(promo.id);
      await _refresh();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Promo gagal dihapus: $error')),
        );
      }
    }
  }

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _valueLabel(DiscountPromo promo) =>
      promo.type == DiscountPromoType.percentage
          ? '${promo.value}%'
          : formatCurrency(promo.value);

  String _statusLabel(DiscountPromo promo) {
    if (!promo.isActive) return 'Nonaktif';
    final now = DateTime.now();
    if (now.isBefore(promo.startsAt)) return 'Belum berlaku';
    if (now.isAfter(promo.endsAt)) return 'Kedaluwarsa';
    return 'Aktif';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Master Diskon & Promo')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _save,
          icon: const Icon(Icons.add),
          label: const Text('Tambah promo'),
        ),
        body: FutureBuilder<List<DiscountPromo>>(
          future: _promos,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text('Promo gagal dimuat: ${snapshot.error}'),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final promos = snapshot.data!;
            if (promos.isEmpty) {
              return const Center(child: Text('Belum ada diskon atau promo.'));
            }
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                itemCount: promos.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final promo = promos[index];
                  final active = _statusLabel(promo) == 'Aktif';
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(promo.scope == DiscountPromoScope.item
                            ? Icons.shopping_bag_outlined
                            : Icons.receipt_long_outlined),
                      ),
                      title: Text(promo.name),
                      subtitle: Text(
                        '${promo.scope.label} • ${_valueLabel(promo)}\n'
                        '${_dateLabel(promo.startsAt)} – ${_dateLabel(promo.endsAt)} • ${_statusLabel(promo)}',
                      ),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') _save(promo);
                          if (action == 'delete') _delete(promo);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Hapus')),
                        ],
                      ),
                      iconColor: active
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outline,
                    ),
                  );
                },
              ),
            );
          },
        ),
      );
}
