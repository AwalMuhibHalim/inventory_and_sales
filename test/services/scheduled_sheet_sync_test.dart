import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_and_sales/services/scheduled_sheet_sync.dart';

void main() {
  group('nextAutomaticBackupAt', () {
    test('returns the next local midnight', () {
      final result = nextAutomaticBackupAt(DateTime(2026, 12, 20, 23, 59));

      expect(result, DateTime(2026, 12, 21));
    });

    test('schedules the following midnight when called at midnight', () {
      final result = nextAutomaticBackupAt(DateTime(2026, 12, 20));

      expect(result, DateTime(2026, 12, 21));
    });
  });
}
