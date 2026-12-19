import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/scheduled_order.dart';
import 'db_helper.dart';

class ScheduledOrderNotificationService {
  ScheduledOrderNotificationService._();

  static final ScheduledOrderNotificationService instance =
      ScheduledOrderNotificationService._();
  static final _notifications = FlutterLocalNotificationsPlugin();
  Timer? _timer;
  BuildContext? _context;

  Future<void> initialize(BuildContext context) async {
    _context = context;
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    await _notifications.initialize(
      const InitializationSettings(android: androidSettings),
    );
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
    await checkAndNotify();
    _timer ??= Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(checkAndNotify());
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _context = null;
  }

  Future<void> checkAndNotify() async {
    final due = await DBHelper.instance.getDueReminders();
    for (final order in due) {
      await _showSystemNotification(order);
      await DBHelper.instance.markScheduledOrderReminderSent(order.id);
      await _showInAppPopup(order);
    }
  }

  Future<void> _showSystemNotification(ScheduledOrder order) async {
    await _notifications.show(
      order.id.hashCode,
      'Pemesanan jatuh tempo dalam 6 jam',
      '${order.customerName} • ${order.dueAt.hour.toString().padLeft(2, '0')}:${order.dueAt.minute.toString().padLeft(2, '0')}',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'scheduled_orders',
          'Pengingat pemesanan terjadwal',
          channelDescription: 'Pengingat pesanan 6 jam sebelum jatuh tempo',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
      ),
    );
  }

  Future<void> _showInAppPopup(ScheduledOrder order) async {
    final context = _context;
    if (context == null || !context.mounted) return;
    await SystemSound.play(SystemSoundType.alert);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: const Text('Pengingat pemesanan'),
        content: Text(
          '${order.customerName} akan jatuh tempo pada '
          '${order.dueAt.day}/${order.dueAt.month}/${order.dueAt.year} '
          'pukul ${order.dueAt.hour.toString().padLeft(2, '0')}:${order.dueAt.minute.toString().padLeft(2, '0')} '
          '(sekitar 6 jam lagi).',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }
}
