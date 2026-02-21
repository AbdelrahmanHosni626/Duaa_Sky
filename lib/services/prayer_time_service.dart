// lib/services/prayer_time_service.dart
//
// Fetches today's prayer times from the Quran API.
// The endpoint auto-detects the caller's location via server-side IP lookup,
// so no query parameters or user-supplied coordinates are needed.

import 'package:dio/dio.dart';
import 'package:ramadan_duaa_sky/models/prayer_times.dart';

class PrayerTimeService {
  static const String _baseUrl =
      'https://quran.yousefheiba.com/api/getPrayerTimes';

  // ── Dio instance ──────────────────────────────────────────────────────────
  // Configured once; reused across calls to benefit from connection pooling.
  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );

  // ── Public API ────────────────────────────────────────────────────────────

  /// Fetches today's prayer times.
  /// Returns a [PrayerTimesResponse] — always non-null.
  /// Callers should check [PrayerTimesResponse.success] before using the data.
  Future<PrayerTimesResponse> fetchPrayerTimes() async {
    try {
      final response = await _dio.get('');

      if (response.statusCode != 200 || response.data == null) {
        return PrayerTimesResponse.failure(
          'Unexpected status code: ${response.statusCode}',
        );
      }

      // Dio may return Map<dynamic, dynamic> depending on the platform HTTP
      // client. Explicitly cast every key to String to satisfy the type system.
      final raw = response.data;
      final Map<String, dynamic> data;

      if (raw is Map) {
        data = raw.map((k, v) => MapEntry(k.toString(), v));
      } else {
        return PrayerTimesResponse.failure(
          'Unexpected response format: ${raw.runtimeType}',
        );
      }

      return PrayerTimesResponse.fromJson(data);
    } on DioException catch (e) {
      return PrayerTimesResponse.failure(_humaniseDioError(e));
    } catch (e) {
      return PrayerTimesResponse.failure('Unexpected error: $e');
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _humaniseDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Request timed out. Check your internet connection.';
      case DioExceptionType.connectionError:
        return 'No internet connection.';
      case DioExceptionType.badResponse:
        return 'Server error ${e.response?.statusCode ?? "unknown"}.';
      default:
        return e.message ?? 'Network error.';
    }
  }
}
