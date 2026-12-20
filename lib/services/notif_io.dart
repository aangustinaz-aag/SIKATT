import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class Notif {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static String? _lastBody;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('followup', 'Followup temuan',
        channelDescription: 'Pengingat temuan yang mendekati atau melewati batas waktu',
        importance: Importance.high, priority: Priority.high),
  );

  static Future<void> init() async {
    if (_ready) return;
    try {
      await _p.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      await _p
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {}
  }

  /// Tampilkan ringkasan saat aplikasi dibuka, dan pasang pengingat harian.
  static Future<void> summary({required int late, required int soon, required int reminder}) async {
    await init();
    if (!_ready) return;
    final total = late + soon + reminder;
    if (total == 0) {
      await _p.cancel(2);
      return;
    }
    final parts = <String>[
      if (late > 0) '$late lewat batas',
      if (soon > 0) '$soon kurang dari 24 jam',
      if (reminder > 0) '$reminder bobot 1 sudah > 7 hari',
    ];
    final body = 'Temuan perlu tindak lanjut: ${parts.join(', ')}.';
    if (body == _lastBody) return;
    _lastBody = body;
    await _p.show(1, 'SIKATT · Followup', body, _details);
    await _p.cancel(2);
    await _p.periodicallyShow(2, 'SIKATT · Followup', body, RepeatInterval.daily, _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle);
  }
}
