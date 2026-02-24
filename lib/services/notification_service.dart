// lib/services/notification_service.dart
//
// Handles:
//   • flutter_local_notifications initialisation & channel setup
//   • Runtime POST_NOTIFICATIONS permission request (Android 13+)
//   • Exact-alarm permission check (Android 12+)
//   • Scheduling the two Fajr notifications with correct "next occurrence" logic
//   • Cancellation / re-scheduling on refresh

import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// ── Notification IDs ─────────────────────────────────────────────────────────
const int _kPreFajrNotifId = 100;
const int _kFajrNotifId    = 101;

// ── Android notification channel ─────────────────────────────────────────────
const String _kChannelId   = 'fajr_prayer_channel';
const String _kChannelName = 'Fajr Prayer Reminders';
const String _kChannelDesc = 'Reminds you before Fajr so you have time to make Dua';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialised = false;

  // ── Initialisation ─────────────────────────────────────────────────────────

  /// Must be called once before any other method — typically in main().
  Future<void> init() async {
    if (_initialised) return;

    // 1. Load timezone database and set local timezone.
    tz_data.initializeTimeZones();
    String rawTz = FlutterTimezone.getLocalTimezone().toString();
    print('[TZ] Raw timezone from flutter_timezone: "$rawTz"');

    // Some Android OEMs (e.g. OPPO/Realme) return the full platform string
    // "TimezoneInfo(Africa/Cairo, (locale: en_EG, name: Eastern European Standard Time))"
    // instead of the bare IANA identifier "Africa/Cairo".
    // Extract just the IANA portion so tz.getLocation() can find it.
    if (rawTz.startsWith('TimezoneInfo(')) {
      // Grab the text between the opening parenthesis and the first comma.
      rawTz = rawTz.substring('TimezoneInfo('.length).split(',').first.trim();
      print('[TZ] Extracted IANA name from OEM wrapper: "$rawTz"');
    }

    // Guard against any other unrecognised format — fall back to UTC rather
    // than crashing the app entirely.
    try {
      tz.setLocalLocation(tz.getLocation(rawTz));
      print('[TZ] tz.local set to: ${tz.local.name}');
    } catch (e) {
      print('[TZ] WARNING: Could not find timezone "$rawTz" → falling back to UTC. Error: $e');
      tz.setLocalLocation(tz.UTC);
    }

    // Sanity-check: compare tz.local offset vs the device OS offset.
    // DateTime.now() always uses the real device timezone regardless of tz.local.
    final deviceOffsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    final tzLocalOffsetMs = tz.local.currentTimeZone.offset;
    print('[TZ] Device OS timezone offset (ms):  $deviceOffsetMs  '
        '(${deviceOffsetMs ~/ 3600000}h ${(deviceOffsetMs % 3600000) ~/ 60000}m)');
    print('[TZ] tz.local timezone offset (ms):   $tzLocalOffsetMs  '
        '(${tzLocalOffsetMs ~/ 3600000}h ${(tzLocalOffsetMs % 3600000) ~/ 60000}m)');

    if (deviceOffsetMs != tzLocalOffsetMs) {
      print('[TZ] ⚠️  OFFSET MISMATCH — tz.local does not match device OS. '
          'Will use device-native DateTime epoch to ensure correct scheduling.');
    } else {
      print('[TZ] ✅ Offsets match — tz.local is correct.');
    }

    // ── 2. Plugin initialisation ─────────────────────────────────────────────
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      ),
    );

    _initialised = true;
    print('[NotifService] Initialised successfully.');
  }

  // ── Permission helpers ────────────────────────────────────────────────────

  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      if (status.isDenied || status.isPermanentlyDenied) return false;
      final exactAlarm = await Permission.scheduleExactAlarm.status;
      if (exactAlarm.isDenied) await Permission.scheduleExactAlarm.request();
    } else if (Platform.isIOS) {
      final result = await _plugin
          .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true, badge: true);
      return result ?? false;
    }
    return true;
  }

  Future<bool> hasPermission() async {
    if (Platform.isAndroid) return Permission.notification.isGranted;
    if (Platform.isIOS) {
      final s = await _plugin
          .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
          ?.checkPermissions();
      return s?.isEnabled ?? false;
    }
    return false;
  }

  // ── Core scheduling ───────────────────────────────────────────────────────

  Future<FajrScheduleResult> scheduleFajrNotifications({
    required String fajrTimeString,
  }) async {
    if (!_initialised) await init();

    print('\n[Fajr] ════════ scheduleFajrNotifications ════════');
    print('[Fajr] Input fajr string from API: "$fajrTimeString"');

    // ── 1. Parse "HH:mm" ─────────────────────────────────────────────────────
    final parts = fajrTimeString.split(':');
    if (parts.length != 2) {
      return FajrScheduleResult.failure('Invalid Fajr time format: "$fajrTimeString"');
    }
    final hour   = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return FajrScheduleResult.failure('Could not parse Fajr time: "$fajrTimeString"');
    }
    print('[Fajr] Parsed → hour=$hour, minute=$minute');

    // ── 2. Anchor on device-native local DateTime ─────────────────────────────
    //
    // KEY FIX: Dart's DateTime.now() ALWAYS reflects the device OS timezone,
    // regardless of what tz.local thinks. We use it to build our target
    // local time, then take its .millisecondsSinceEpoch (which is a true UTC
    // epoch value) and hand that to TZDateTime.fromMillisecondsSinceEpoch.
    // This means the alarm fires at the correct UTC instant no matter what
    // tz.local contains — completely sidestepping the OEM offset mismatch.
    //
    final nowDevice = DateTime.now(); // ← always correct local device time
    print('[Fajr] Device now (local):  $nowDevice');
    print('[Fajr] Device now (UTC):    ${nowDevice.toUtc()}');
    print('[Fajr] Device timezone:     ${nowDevice.timeZoneName}  '
        'offset=${nowDevice.timeZoneOffset}');

    // Build Fajr as a device-local DateTime for today.
    var fajrLocal = DateTime(
      nowDevice.year, nowDevice.month, nowDevice.day,
      hour, minute,
    );
    print('[Fajr] Fajr local (today):  $fajrLocal');
    print('[Fajr] Fajr UTC (today):    ${fajrLocal.toUtc()}');

    // ── 3. "Next occurrence" check ────────────────────────────────────────────
    if (fajrLocal.isBefore(nowDevice)) {
      fajrLocal = fajrLocal.add(const Duration(days: 1));
      print('[Fajr] Fajr already passed today → scheduling for tomorrow.');
    } else {
      print('[Fajr] Fajr is still ahead today → scheduling for today.');
    }
    print('[Fajr] Final Fajr local:  $fajrLocal');
    print('[Fajr] Final Fajr UTC:    ${fajrLocal.toUtc()}');

    // ── 4. Convert to TZDateTime using the correct UTC epoch ─────────────────
    // fajrLocal.millisecondsSinceEpoch is already the true UTC epoch for the
    // local time, so the TZDateTime will fire at exactly the right moment.
    final fajrTZ = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.local,
      fajrLocal.millisecondsSinceEpoch,
    );
    final preFajrLocal = fajrLocal.subtract(const Duration(minutes: 10));
    final preFajrTZ = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.local,
      preFajrLocal.millisecondsSinceEpoch,
    );

    print('[Fajr] TZDateTime for Fajr:       $fajrTZ  (tz.local=${tz.local.name})');
    print('[Fajr] TZDateTime for pre-Fajr:   $preFajrTZ');
    print('[Fajr] Epoch ms for Fajr:         ${fajrLocal.millisecondsSinceEpoch}');
    print('[Fajr] Epoch ms for pre-Fajr:     ${preFajrLocal.millisecondsSinceEpoch}');

    // ── 5. Cancel existing notifications ──────────────────────────────────────
    await _plugin.cancel(id: _kPreFajrNotifId);
    await _plugin.cancel(id: _kFajrNotifId);
    print('[Fajr] Cancelled previous notifications (IDs $_kPreFajrNotifId, $_kFajrNotifId).');

    final nowTZ = tz.TZDateTime.now(tz.local);

    // ── 6. Schedule Notification A — 10 min before Fajr ──────────────────────
    if (preFajrTZ.isAfter(nowTZ)) {
      await _plugin.zonedSchedule(
        id: _kPreFajrNotifId,
        title: '🌙 10 Minutes to Fajr',
        body: 'Prepare for prayer & open your Duaa list.',
        scheduledDate: preFajrTZ,
        notificationDetails: _buildNotifDetails(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      print('[Fajr] ✅ Scheduled pre-Fajr notification at: $preFajrTZ');
    } else {
      print('[Fajr] ⏭  Pre-Fajr time already passed — skipping pre-alarm.');
    }

    // ── 7. Schedule Notification B — at Fajr Adhan ───────────────────────────
    await _plugin.zonedSchedule(
      id: _kFajrNotifId,
      title: '☪️ Fajr Adhan',
      body: 'Perfect time for Dua. 20 minutes until Iqamah.',
      scheduledDate: fajrTZ,
      notificationDetails: _buildNotifDetails(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
    print('[Fajr] ✅ Scheduled Fajr Adhan notification at: $fajrTZ');
    print('[Fajr] ════════════════════════════════════════════\n');

    final isTomorrow = fajrLocal.day != nowDevice.day;
    return FajrScheduleResult.success(
      fajrTime:    fajrTimeString,
      scheduledAt: fajrLocal,
      isTomorrow:  isTomorrow,
    );
  }

  /// Cancel both Fajr notifications.
  Future<void> cancelFajrNotifications() async {
    await _plugin.cancel(id: _kPreFajrNotifId);
    await _plugin.cancel(id: _kFajrNotifId);
    print('[Fajr] Cancelled all Fajr notifications.');
  }

  // ── Internal helpers ──────────────────────────────────────────────────────

  NotificationDetails _buildNotifDetails() {
    final android = AndroidNotificationDetails(
      _kChannelId, _kChannelName,
      channelDescription: _kChannelDesc,
      importance:         Importance.max,
      priority:           Priority.high,
      playSound:          true,
      enableVibration:    true,
      fullScreenIntent:   true,
      category:           AndroidNotificationCategory.alarm,
      visibility:         NotificationVisibility.public,
      styleInformation:   const BigTextStyleInformation(''),
    );
    const ios = DarwinNotificationDetails(
      presentAlert: true, presentBadge: true, presentSound: true,
    );
    return NotificationDetails(android: android, iOS: ios);
  }
}

// ── Result object ─────────────────────────────────────────────────────────────

class FajrScheduleResult {
  final bool success;
  final String? error;
  final String? fajrTime;
  final DateTime? scheduledAt;
  final bool isTomorrow;

  const FajrScheduleResult._({
    required this.success,
    this.error,
    this.fajrTime,
    this.scheduledAt,
    this.isTomorrow = false,
  });

  factory FajrScheduleResult.success({
    required String fajrTime,
    required DateTime scheduledAt,
    bool isTomorrow = false,
  }) => FajrScheduleResult._(
    success: true, fajrTime: fajrTime,
    scheduledAt: scheduledAt, isTomorrow: isTomorrow,
  );

  factory FajrScheduleResult.failure(String message) =>
      FajrScheduleResult._(success: false, error: message);

  String get displayMessage {
    if (!success) return 'Could not schedule: ${error ?? "Unknown error"}';
    final when = isTomorrow ? 'tomorrow' : 'today';
    return 'Fajr alarm set for $fajrTime ($when)';
  }
}