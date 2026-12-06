import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/services/db_helper.dart';

void main() {
  test('low-stock threshold rejects values outside the supported range',
      () async {
    await expectLater(
      DBHelper.instance.setLowStockThreshold(-1),
      throwsArgumentError,
    );
    await expectLater(
      DBHelper.instance.setLowStockThreshold(10000),
      throwsArgumentError,
    );
  });
}
