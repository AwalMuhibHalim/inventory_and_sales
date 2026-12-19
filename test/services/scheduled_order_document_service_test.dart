import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/models/scheduled_order.dart';
import 'package:inventory_and_sales/services/scheduled_order_document_service.dart';

void main() {
  test('creates a PDF document for a scheduled order', () async {
    final order = ScheduledOrder(
      id: 'order-1',
      customerName: 'Nadia',
      shippingCost: 12000,
      shippingAddress: 'Jl. Mawar No. 8',
      bankName: 'Bank Contoh',
      accountHolder: 'Toko POS',
      accountNumber: '1234567890',
      dueAt: DateTime(2026, 12, 20, 10),
      createdAt: DateTime(2026, 12, 19, 10),
      total: 85000,
      items: const [
        ScheduledOrderItem(
          productId: 'product-1',
          productName: 'Brownies',
          price: 85000,
          qty: 1,
        ),
      ],
    );

    final bytes = await ScheduledOrderDocumentService.createPdf(order);

    expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
    expect(
      ScheduledOrderDocumentService.filename(order),
      'pesanan-terjadwal-order-1.pdf',
    );
  });
}
