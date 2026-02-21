// lib/providers/prayer_provider.dart

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/person.dart';
import '../services/notification_service.dart';
import '../services/prayer_time_service.dart';

const String _peopleBox    = 'people';
const String _settingsBox  = 'settings';

// ── Hive settings keys ────────────────────────────────────────────────────────
const String _kTargetDate  = 'target_date';   // ISO-8601 string
const String _kFajrTime    = 'fajr_time';     // "HH:mm" last fetched value
const String _kNotifEnabled = 'notif_enabled'; // "true" / "false"

class PrayerProvider extends ChangeNotifier {
  // ── Dependencies ────────────────────────────────────────────────────────────
  final _prayerTimeSvc  = PrayerTimeService();
  final _notifSvc       = NotificationService.instance;

  late Box<Person>  _box;
  late Box<String>  _settings;
  final _uuid = const Uuid();
  final _rng  = Random();

  // ── State ────────────────────────────────────────────────────────────────────

  /// End-of-Ramadan target date set by the user.
  DateTime? _targetDate;
  DateTime? get targetDate => _targetDate;

  /// Raw "HH:mm" Fajr time string from the last successful API fetch.
  /// Null until a fetch has completed.
  String? _fajrTimeString;
  String? get fajrTimeString => _fajrTimeString;

  /// True while [refreshFajrNotifications] is in progress.
  bool _isLoadingFajr = false;
  bool get isLoadingFajr => _isLoadingFajr;

  /// Message from the last [refreshFajrNotifications] call.
  /// Shown in the UI as a status banner.
  String? _fajrStatusMessage;
  String? get fajrStatusMessage => _fajrStatusMessage;

  /// Whether the user has enabled Fajr notifications.
  bool _notifEnabled = true;
  bool get notifEnabled => _notifEnabled;

  // ── People getters ───────────────────────────────────────────────────────────

  List<Person> get people     => _box.values.toList();
  List<Person> get unselected => people.where((p) => !p.isSelected).toList();
  List<Person> get selected   => people.where((p) => p.isSelected).toList();

  int get totalCount     => people.length;
  int get remainingCount => unselected.length;
  int get doneCount      => selected.length;

  // ── Ramadan pacing ────────────────────────────────────────────────────────────

  /// Calendar days remaining until [targetDate].
  /// Returns 1 minimum to avoid division by zero.
  int get daysRemaining {
    if (_targetDate == null) return 1;
    final today  = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final target = DateTime(_targetDate!.year, _targetDate!.month, _targetDate!.day);
    return target.difference(today).inDays.clamp(1, 9999);
  }

  /// ⌈ unselected / daysRemaining ⌉ — never less than 1.
  int get dailyTarget {
    if (remainingCount == 0) return 0;
    return (remainingCount / daysRemaining).ceil().clamp(1, remainingCount);
  }

  // ── Init ──────────────────────────────────────────────────────────────────────

  Future<void> init() async {
    _box      = Hive.box<Person>(_peopleBox);
    _settings = Hive.box<String>(_settingsBox);

    // Restore persisted state.
    final storedDate = _settings.get(_kTargetDate);
    if (storedDate != null) _targetDate = DateTime.tryParse(storedDate);

    _fajrTimeString = _settings.get(_kFajrTime);
    _notifEnabled   = (_settings.get(_kNotifEnabled) ?? 'true') == 'true';

    notifyListeners();

    // Auto-refresh notifications in the background so the alarm is always
    // set correctly every time the app opens — no user action required.
    // We don't await so the UI renders immediately.
    if (_notifEnabled) {
      refreshFajrNotifications(silent: true);
    }
  }

  // ── Target date ───────────────────────────────────────────────────────────────

  Future<void> setTargetDate(DateTime date) async {
    _targetDate = DateTime(date.year, date.month, date.day);
    await _settings.put(_kTargetDate, _targetDate!.toIso8601String());
    notifyListeners();
  }

  Future<void> clearTargetDate() async {
    _targetDate = null;
    await _settings.delete(_kTargetDate);
    notifyListeners();
  }

  // ── Notification toggle ───────────────────────────────────────────────────────

  Future<void> setNotificationsEnabled(bool enabled) async {
    _notifEnabled = enabled;
    await _settings.put(_kNotifEnabled, enabled ? 'true' : 'false');

    if (!enabled) {
      await _notifSvc.cancelFajrNotifications();
      _fajrStatusMessage = 'Fajr notifications disabled.';
    } else {
      await refreshFajrNotifications();
    }
    notifyListeners();
  }

  // ── Fajr refresh ──────────────────────────────────────────────────────────────

  /// Fetches fresh prayer times from the API and reschedules both notifications.
  ///
  /// [silent] — when true, errors are swallowed (used for background auto-refresh
  /// on startup). When false the UI will display the error banner.
  Future<void> refreshFajrNotifications({bool silent = false}) async {
    if (_isLoadingFajr) return; // prevent concurrent refreshes
    _isLoadingFajr = true;
    _fajrStatusMessage = null;
    notifyListeners();

    try {
      // 1. Fetch from API.
      final response = await _prayerTimeSvc.fetchPrayerTimes();

      if (!response.success || response.prayerTimes == null) {
        _fajrStatusMessage = silent
            ? null
            : response.error ?? 'Failed to fetch prayer times.';
        // Fall back to the last cached value if we have one.
        if (_fajrTimeString != null && !silent) {
          _fajrStatusMessage =
          '${_fajrStatusMessage!}\n(Using cached time: $_fajrTimeString)';
        }
        return;
      }

      final fajrStr = response.prayerTimes!.fajr;

      // 2. Persist the new Fajr time.
      _fajrTimeString = fajrStr;
      await _settings.put(_kFajrTime, fajrStr);

      // 3. Schedule both notifications.
      if (_notifEnabled) {
        final result = await _notifSvc.scheduleFajrNotifications(
          fajrTimeString: fajrStr,
        );
        _fajrStatusMessage = result.displayMessage;
      }
    } catch (e) {
      if (!silent) _fajrStatusMessage = 'Unexpected error: $e';
    } finally {
      _isLoadingFajr = false;
      notifyListeners();
    }
  }

  // ── CRUD ──────────────────────────────────────────────────────────────────────

  static const double _minDist     = 0.17;
  static const int    _maxAttempts = 80;

  Future<void> addPerson(String name) async {
    if (name.trim().isEmpty) return;

    final existing = people.map((p) => (x: p.posX, y: p.posY)).toList();
    double posX = 0, posY = 0;
    bool placed = false;

    for (int attempt = 0; attempt < _maxAttempts; attempt++) {
      final cx = 0.07 + _rng.nextDouble() * 0.80;
      final cy = 0.05 + _rng.nextDouble() * 0.72;
      bool tooClose = false;
      for (final pos in existing) {
        final dx = cx - pos.x, dy = cy - pos.y;
        if (sqrt(dx * dx + dy * dy) < _minDist) { tooClose = true; break; }
      }
      if (!tooClose) { posX = cx; posY = cy; placed = true; break; }
    }

    if (!placed) {
      posX = 0.07 + _rng.nextDouble() * 0.80;
      posY = 0.05 + _rng.nextDouble() * 0.72;
    }

    final person = Person(
      id:        _uuid.v4(),
      name:      name.trim(),
      posX:      posX,
      posY:      posY,
      starScale: 0.5 + _rng.nextDouble() * 0.7,
    );

    await _box.put(person.id, person);
    notifyListeners();
  }

  Future<void> editPerson(String id, String newName) async {
    final p = _box.get(id);
    if (p == null || newName.trim().isEmpty) return;
    p.name = newName.trim();
    await p.save();
    notifyListeners();
  }

  Future<void> deletePerson(String id) async {
    await _box.delete(id);
    notifyListeners();
  }

  // ── Selection ─────────────────────────────────────────────────────────────────

  Future<List<Person>> selectRandom({int count = 1}) async {
    final pool = List<Person>.from(unselected)..shuffle(_rng);
    final picks = pool.take(count).toList();
    for (final p in picks) { p.isSelected = true; await p.save(); }
    notifyListeners();
    return picks;
  }

  Future<void> selectPerson(String id) async {
    final p = _box.get(id);
    if (p == null || p.isSelected) return;
    p.isSelected = true;
    await p.save();
    notifyListeners();
  }

  Future<void> unselectPerson(String id) async {
    final p = _box.get(id);
    if (p == null || !p.isSelected) return;
    p.isSelected = false;
    await p.save();
    notifyListeners();
  }

  Future<void> resetAll() async {
    for (final p in people) { p.isSelected = false; await p.save(); }
    notifyListeners();
  }
}