// lib/providers/prayer_provider.dart

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/person.dart';

const String _peopleBox    = 'people';
const String _settingsBox  = 'settings';
const String _targetDateKey = 'target_date'; // persisted as ISO-8601 string

class PrayerProvider extends ChangeNotifier {
  late Box<Person>  _box;
  late Box<String>  _settings;
  final _uuid = const Uuid();
  final _rng  = Random();

  // ─── State ───────────────────────────────────────────────────────────────

  /// The date the user wants to finish praying for everyone.
  /// Null until the user sets it for the first time.
  DateTime? _targetDate;
  DateTime? get targetDate => _targetDate;

  // ─── Derived getters ─────────────────────────────────────────────────────

  List<Person> get people    => _box.values.toList();
  List<Person> get unselected => people.where((p) => !p.isSelected).toList();
  List<Person> get selected   => people.where((p) => p.isSelected).toList();

  int get totalCount     => people.length;
  int get remainingCount => unselected.length;
  int get doneCount      => selected.length;

  /// Days from today (date-only, midnight-to-midnight) until [targetDate].
  /// Returns 1 minimum so we never divide by zero.
  int get daysRemaining {
    if (_targetDate == null) return 1;
    // Strip the time component from both sides — compare calendar days only.
    final today  = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final target = DateTime(_targetDate!.year, _targetDate!.month, _targetDate!.day);
    final diff   = target.difference(today).inDays;
    return diff.clamp(1, 999); // minimum 1 to avoid ÷0
  }

  /// How many names to pray for today to finish the list on time.
  /// Formula: ⌈ unselected / max(1, daysRemaining) ⌉
  int get dailyTarget => (remainingCount / daysRemaining).ceil();

  // ─── Init ────────────────────────────────────────────────────────────────

  Future<void> init() async {
    _box      = Hive.box<Person>(_peopleBox);
    _settings = Hive.box<String>(_settingsBox);

    // Restore persisted target date if present.
    final stored = _settings.get(_targetDateKey);
    if (stored != null) {
      _targetDate = DateTime.tryParse(stored);
    }

    notifyListeners();
  }

  // ─── Target date ─────────────────────────────────────────────────────────

  /// Persist the user-chosen finish date and immediately recalculate pacing.
  Future<void> setTargetDate(DateTime date) async {
    // Normalise to midnight so comparisons are day-accurate.
    _targetDate = DateTime(date.year, date.month, date.day);
    await _settings.put(_targetDateKey, _targetDate!.toIso8601String());
    notifyListeners();
  }

  /// Clear the target date (e.g. after Ramadan ends).
  Future<void> clearTargetDate() async {
    _targetDate = null;
    await _settings.delete(_targetDateKey);
    notifyListeners();
  }

  // ─── CRUD ────────────────────────────────────────────────────────────────

  // Minimum Euclidean distance between star centres in relative coords so
  // they never overlap and always stay individually tappable (56 px tap target).
  static const double _minDist    = 0.17;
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

  // ─── Selection ───────────────────────────────────────────────────────────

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