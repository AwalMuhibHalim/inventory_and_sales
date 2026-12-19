import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../services/db_helper.dart';
import 'google_sheets_service.dart';

const _dailySheetSyncTask = 'daily_google_sheet_transaction_sync';
const _syncSlots = <int>[13, 17];

@pragma('vm:entry-point')
void googleSheetSyncCallbackDispatcher() {
  DartPluginRegistrant.ensureInitialized();
  WidgetsFlutterBinding.ensureInitialized();
  Workmanager().executeTask((task, inputData) async {
    if (task != _dailySheetSyncTask) return true;
    final hour = inputData?['hour'] as int?;
    if (hour == null || !_syncSlots.contains(hour)) return true;

    final now = DateTime.now();
    final db = DBHelper.instance;
    try {
      final settings = await db.getGoogleSheetsSettings();
      if (!settings.isConfigured || !settings.autoSync) return true;
      await scheduleNextDailySheetSync(hour, from: now);

      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));
      final transactions = (await db.getTransactions()).where((tx) {
        final date = tx.date.toLocal();
        return !date.isBefore(today) && date.isBefore(tomorrow);
      }).toList();
      final count = await GoogleSheetsService.instance
          .syncDailyTransactions(settings, transactions);
      await db.updateGoogleSheetsSyncStatus(
        syncAt: DateTime.now(),
        status:
            'Sinkronisasi terjadwal pukul ${hour.toString().padLeft(2, '0')}.00: $count transaksi hari ini',
      );
      return true;
    } catch (error) {
      try {
        await db.updateGoogleSheetsSyncStatus(
          syncAt: DateTime.now(),
          status: 'Sinkronisasi terjadwal gagal: $error',
        );
      } catch (statusError) {
        debugPrint(
            'Gagal menyimpan status sinkronisasi terjadwal: $statusError');
      }
      return false;
    }
  });
}

Future<void> initializeScheduledSheetSync() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  await Workmanager().initialize(googleSheetSyncCallbackDispatcher);
}

Future<void> scheduleDailySheetSyncs() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  final now = DateTime.now();
  for (final hour in _syncSlots) {
    await scheduleNextDailySheetSync(hour, from: now);
  }
}

Future<void> scheduleNextDailySheetSync(int hour,
    {required DateTime from}) async {
  if (defaultTargetPlatform != TargetPlatform.android ||
      !_syncSlots.contains(hour)) {
    return;
  }
  var scheduledAt = DateTime(from.year, from.month, from.day, hour);
  if (!scheduledAt.isAfter(from)) {
    scheduledAt = scheduledAt.add(const Duration(days: 1));
  }
  final dateKey =
      '${scheduledAt.year}${scheduledAt.month.toString().padLeft(2, '0')}${scheduledAt.day.toString().padLeft(2, '0')}';
  await Workmanager().registerOneOffTask(
    'google-sheet-$dateKey-$hour',
    _dailySheetSyncTask,
    inputData: {'hour': hour},
    initialDelay: scheduledAt.difference(from),
  );
}
