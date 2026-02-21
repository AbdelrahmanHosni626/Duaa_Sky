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
// Using fixed IDs means re-scheduling always replaces the previous alarm —
// the user never ends up with duplicate notifications.
const int _kPreFajrNotifId = 100; // "10 minutes to Fajr"
const int _kFajrNotifId    = 101; // "Fajr Adhan"

// ── Android notification channel ─────────────────────────────────────────────
const String _kChannelId   = 'fajr_prayer_channel';
const String _kChannelName = 'Fajr Prayer Reminders';
const String _kChannelDesc =
    'Reminds you before Fajr so you have time to make Dua';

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

    // Some Android OEMs (e.g. OPPO/Realme) return the full platform string
    // "TimezoneInfo(Africa/Cairo, (locale: en_EG, name: Eastern European Standard Time))"
    // instead of the bare IANA identifier "Africa/Cairo".
    // Extract just the IANA portion so tz.getLocation() can find it.
    if (rawTz.startsWith('TimezoneInfo(')) {
      // Grab the text between the opening parenthesis and the first comma.
      rawTz = rawTz.substring('TimezoneInfo('.length).split(',').first.trim();
    }

    // Guard against any other unrecognised format — fall back to UTC rather
    // than crashing the app entirely.
    try {
      tz.setLocalLocation(tz.getLocation(rawTz));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    // 2. Platform-specific initialisation settings.
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher', // uses the default app icon as notification icon
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false, // we ask manually at the right moment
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
  }

  // ── Permission helpers ────────────────────────────────────────────────────

  /// Request POST_NOTIFICATIONS (Android 13+) and exact-alarm permission.
  /// Returns true if notifications are enabled after the request.
  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      // POST_NOTIFICATIONS — needed on Android 13+.
      final status = await Permission.notification.request();
      if (status.isDenied || status.isPermanentlyDenied) return false;

      // Exact alarms — needed on Android 12+ for scheduled notifications.
      // Requesting this opens the system settings screen; we just check here.
      final exactAlarm = await Permission.scheduleExactAlarm.status;
      if (exactAlarm.isDenied) {
        await Permission.scheduleExactAlarm.request();
      }
    } else if (Platform.isIOS) {
      final result = await _plugin
          .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true, badge: true);
      return result ?? false;
    }
    return true;
  }

  /// Returns true if the user has granted notification permission.
  Future<bool> hasPermission() async {
    if (Platform.isAndroid) {
      return Permission.notification.isGranted;
    } else if (Platform.isIOS) {
      final settings = await _plugin
          .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
          ?.checkPermissions();
      return settings?.isEnabled ?? false;
    }
    return false;
  }

  // ── Core scheduling ───────────────────────────────────────────────────────

  /// Parse "HH:mm" from the API, apply "next occurrence" logic, then schedule
  /// both the pre-Fajr reminder and the Fajr Adhan notification.
  ///
  /// Returns a [FajrScheduleResult] describing what was scheduled (or why it
  /// failed) — the UI can display this to the user.
  Future<FajrScheduleResult> scheduleFajrNotifications({
    required String fajrTimeString, // e.g. "05:12"
  }) async {
    if (!_initialised) await init();

    // ── 1. Parse "HH:mm" ───────────────────────────────────────────────────
    final parts = fajrTimeString.split(':');
    if (parts.length != 2) {
      return FajrScheduleResult.failure(
          'Invalid Fajr time format: "$fajrTimeString"');
    }

    final hour   = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return FajrScheduleResult.failure(
          'Could not parse Fajr time: "$fajrTimeString"');
    }

    // ── 2. Build today's Fajr DateTime in the device's local timezone ──────
    final now   = tz.TZDateTime.now(tz.local);
    var fajrDT  = tz.TZDateTime(
      tz.local,
      now.year, now.month, now.day,
      hour, minute,
    );

    // ── 3. "Next occurrence" check ─────────────────────────────────────────
    // If Fajr has already passed today (e.g. it's 10 AM and Fajr was 05:12),
    // schedule for TOMORROW so the alarm always fires in the future.
    if (fajrDT.isBefore(now)) {
      fajrDT = fajrDT.add(const Duration(days: 1));
    }

    final preFajrDT = fajrDT.subtract(const Duration(minutes: 10));

    // ── 4. Cancel any existing Fajr notifications ──────────────────────────
    await _plugin.cancel(id: _kPreFajrNotifId);
    await _plugin.cancel(id: _kFajrNotifId);

    // ── 5. Schedule Notification A — 10 min before Fajr ───────────────────
    // Only schedule the pre-alarm if it's still in the future after adding 1 day.
    if (preFajrDT.isAfter(now)) {
      await _plugin.zonedSchedule(
        id: _kPreFajrNotifId,
        scheduledDate: preFajrDT,
        notificationDetails: _buildNotifDetails(
          channelId:   _kChannelId,
          channelName: _kChannelName,
          channelDesc: _kChannelDesc,
        ),
        title: '🌙 10 Minutes to Fajr',
        body: 'Prepare for prayer & open your Duaa list.',
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }

    // ── 6. Schedule Notification B — at Fajr Adhan time ───────────────────
    await _plugin.zonedSchedule(
      id: _kFajrNotifId,
      title: '☪️ Fajr Adhan',
      body: 'Perfect time for Duaa. 20 minutes until Iqamah.',
      scheduledDate: fajrDT,
      notificationDetails: _buildNotifDetails(
        channelId:   _kChannelId,
        channelName: _kChannelName,
        channelDesc: _kChannelDesc,
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );

    return FajrScheduleResult.success(
      fajrTime:    fajrTimeString,
      scheduledAt: fajrDT,
      isTomorrow:  fajrDT.day != now.day,
    );
  }

  /// Cancel both Fajr notifications (e.g. user disables the feature).
  Future<void> cancelFajrNotifications() async {
    await _plugin.cancel(id: _kPreFajrNotifId);
    await _plugin.cancel(id: _kFajrNotifId);
  }

  // ── Internal helpers ──────────────────────────────────────────────────────

  NotificationDetails _buildNotifDetails({
    required String channelId,
    required String channelName,
    required String channelDesc,
  }) {
    final android = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      importance: Importance.max,
      priority:   Priority.high,
      // Plays the device's default notification sound.
      playSound: true,
      enableVibration: true,
      // Show a full-screen intent (heads-up) even when the screen is off.
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      styleInformation: const BigTextStyleInformation(''),
    );

    const ios = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    return NotificationDetails(android: android, iOS: ios);
  }
}

// ── Result object ─────────────────────────────────────────────────────────────

/// Returned by [scheduleFajrNotifications] so the UI knows what happened.
class FajrScheduleResult {
  final bool success;
  final String? error;

  /// The raw "HH:mm" string from the API.
  final String? fajrTime;

  /// The exact DateTime that was scheduled (in local timezone).
  final DateTime? scheduledAt;

  /// True when Fajr was in the past today, so the notification was pushed to
  /// tomorrow.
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
  }) =>
      FajrScheduleResult._(
        success:     true,
        fajrTime:    fajrTime,
        scheduledAt: scheduledAt,
        isTomorrow:  isTomorrow,
      );

  factory FajrScheduleResult.failure(String message) =>
      FajrScheduleResult._(success: false, error: message);

  /// Human-readable summary for the UI banner.
  String get displayMessage {
    if (!success) return 'Could not schedule: ${error ?? "Unknown error"}';
    final when = isTomorrow ? 'tomorrow' : 'today';
    return 'Fajr alarm set for $fajrTime ($when)';
  }
}