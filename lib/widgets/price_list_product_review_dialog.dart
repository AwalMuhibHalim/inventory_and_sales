import 'package:flutter/material.dart';

import '../services/price_list_ocr_service.dart';
import '../utils/formatters.dart';

Future<List<PriceListProduct>?> showPriceListProductReviewDialog(
  BuildContext context,
  List<PriceListProduct> products,
) {
  final selected = List<bool>.filled(products.length, true);

  return showDialog<List<PriceListProduct>>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text('Periksa hasil foto (${products.length} produk)'),
        content: SizedBox(
          width: 520,
          height: MediaQuery.of(context).size.height * 0.55,
          child: ListView.builder(
            itemCount: products.length,
            itemBuilder: (context, index) => CheckboxListTile(
              value: selected[index],
              onChanged: (value) => setDialogState(
                () => selected[index] = value ?? false,
              ),
              title: Text(products[index].name),
              subtitle: Text(formatCurrency(products[index].price)),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: selected.contains(true)
                ? () => Navigator.pop(
                      dialogContext,
                      [
                        for (var index = 0; index < products.length; index++)
                          if (selected[index]) products[index],
                      ],
                    )
                : null,
            child: const Text('Pilih'),
          ),
        ],
      ),
    ),
  );
}
