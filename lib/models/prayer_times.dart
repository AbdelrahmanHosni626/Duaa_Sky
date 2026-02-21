// lib/models/prayer_times_model.dart
//
// Models the JSON response from:
//   GET https://quran.yousefheiba.com/api/getPrayerTimes
//
// Trimmed to the fields the app actually uses — add more as needed.

class PrayerTimesResponse {
  /// True when the API call succeeded and prayer_times is populated.
  final bool success;

  /// Human-readable error message when [success] is false.
  final String? error;

  /// The actual prayer schedule for today.
  final PrayerTimes? prayerTimes;

  const PrayerTimesResponse({
    required this.success,
    this.error,
    this.prayerTimes,
  });

  factory PrayerTimesResponse.fromJson(Map<String, dynamic> json) {
    try {
      final timesJson = json['prayer_times'] as Map<String, dynamic>?;

      return PrayerTimesResponse(
        success: timesJson != null,
        prayerTimes:
        timesJson != null ? PrayerTimes.fromJson(timesJson) : null,
      );
    } catch (e) {
      return PrayerTimesResponse(
        success: false,
        error: 'JSON parse error: $e',
      );
    }
  }

  factory PrayerTimesResponse.failure(String message) =>
      PrayerTimesResponse(success: false, error: message);
}

class PrayerTimes {
  /// "HH:mm" 24-hour format, e.g. "05:12"
  final String fajr;
  final String sunrise;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;

  const PrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  factory PrayerTimes.fromJson(Map<String, dynamic> json) {
    // The API may send keys in different capitalisation; normalise defensively.
    String _get(String key) {
      return (json[key] ?? json[key.toLowerCase()] ?? '--:--') as String;
    }

    return PrayerTimes(
      fajr:    _get('Fajr'),
      sunrise: _get('Sunrise'),
      dhuhr:   _get('Dhuhr'),
      asr:     _get('Asr'),
      maghrib: _get('Maghrib'),
      isha:    _get('Isha'),
    );
  }

  @override
  String toString() =>
      'PrayerTimes(Fajr: $fajr, Sunrise: $sunrise, '
          'Dhuhr: $dhuhr, Asr: $asr, Maghrib: $maghrib, Isha: $isha)';
}