import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  /// Backend URL. Override at build time:
  ///   flutter build web --dart-define=API_URL=https://your-api.example.com
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://l46waawgsrrcafxuhq3ip7zu5i0gbzge.lambda-url.ap-south-1.on.aws',
  );

  static const Duration _timeout = Duration(seconds: 30);

  /// Called when the session can't be refreshed (refresh token expired or revoked).
  /// main.dart sets this to send the user back to the login screen.
  static void Function()? onSessionExpired;

  static Future<void>? _refreshing;

  // ---------------------------------------------------------------------------
  // Token storage
  // ---------------------------------------------------------------------------

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  static Future<String?> _getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('refresh_token');
  }

  static Future<void> _saveSession(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', data['access_token']);
    if (data['refresh_token'] != null) {
      await prefs.setString('refresh_token', data['refresh_token']);
    }
    final user = data['user'];
    if (user is Map) {
      if (user['name'] != null) await prefs.setString('name', user['name']);
      if (user['email'] != null) await prefs.setString('email', user['email']);
    }
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token') != null ||
        prefs.getString('refresh_token') != null;
  }

  static Future<void> saveUserInfo(String name, String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('name', name);
    await prefs.setString('email', email);
  }

  // ---------------------------------------------------------------------------
  // Core request helper: attaches the token, refreshes once on 401,
  // and retries idempotent calls once if the server is still waking up.
  // ---------------------------------------------------------------------------

  static Future<http.Response> _send(
    String method,
    String path,
    Object? body,
    Duration timeout,
  ) async {
    final token = await getToken();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = Uri.parse('$baseUrl$path');
    final encoded = body == null ? null : jsonEncode(body);
    switch (method) {
      case 'GET':
        return http.get(uri, headers: headers).timeout(timeout);
      case 'POST':
        return http.post(uri, headers: headers, body: encoded).timeout(timeout);
      case 'PUT':
        return http.put(uri, headers: headers, body: encoded).timeout(timeout);
      case 'DELETE':
        return http.delete(uri, headers: headers).timeout(timeout);
      default:
        throw ArgumentError('Unsupported method $method');
    }
  }

  static Future<http.Response> _request(
    String method,
    String path, {
    Object? body,
    Duration timeout = _timeout,
  }) async {
    final idempotent = method != 'POST';
    http.Response response;
    try {
      response = await _send(method, path, body, timeout);
    } on TimeoutException {
      if (!idempotent) rethrow;
      response = await _send(method, path, body, timeout);
    } catch (_) {
      if (!idempotent) rethrow;
      await Future.delayed(const Duration(seconds: 2));
      response = await _send(method, path, body, timeout);
    }

    if (response.statusCode == 401) {
      final refreshed = await _refreshSession();
      if (refreshed) {
        response = await _send(method, path, body, timeout);
      }
    }
    return response;
  }

  /// Single-flight refresh: if several calls hit 401 at once, only one refresh runs.
  static Future<bool> _refreshSession() async {
    if (_refreshing != null) {
      await _refreshing;
      return (await getToken()) != null;
    }
    final completer = Completer<void>();
    _refreshing = completer.future;
    var ok = false;
    try {
      final refreshToken = await _getRefreshToken();
      if (refreshToken != null) {
        final response = await http
            .post(
              Uri.parse('$baseUrl/auth/refresh'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'refresh_token': refreshToken}),
            )
            .timeout(_timeout);
        if (response.statusCode == 200) {
          await _saveSession(jsonDecode(response.body));
          ok = true;
        }
      }
    } catch (e) {
      debugPrint('Token refresh failed: $e');
      // Network trouble: keep the stored session, the next call can try again.
      completer.complete();
      _refreshing = null;
      return false;
    }
    if (!ok) {
      await _clearSession();
      onSessionExpired?.call();
    }
    completer.complete();
    _refreshing = null;
    return ok;
  }

  static Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    final image = prefs.getString('profile_image');
    await prefs.clear();
    if (image != null) await prefs.setString('profile_image', image);
  }

  static dynamic _decode(http.Response response) {
    try {
      return jsonDecode(response.body);
    } catch (_) {
      return null;
    }
  }

  static String _errorMessage(dynamic data, String fallback) {
    if (data is Map && data['detail'] != null) {
      final detail = data['detail'];
      if (detail is String) return detail;
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        return (detail.first['msg'] ?? fallback).toString();
      }
    }
    return fallback;
  }

  static Future<Map<String, dynamic>> _simple(
    String method,
    String path, {
    Object? body,
    Duration timeout = _timeout,
    String fallbackError = 'Request failed',
  }) async {
    if (await getToken() == null && await _getRefreshToken() == null) {
      return {'success': false, 'message': 'Not logged in'};
    }
    try {
      final response = await _request(method, path, body: body, timeout: timeout);
      final data = _decode(response);
      if (response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'expired': response.statusCode == 401,
        'message': _errorMessage(data, fallbackError),
      };
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  // ---------------------------------------------------------------------------
  // Wake-up (Render free tier sleeps; first call can take ~a minute)
  // ---------------------------------------------------------------------------

  static Future<bool> wakeUp({Duration maxWait = const Duration(seconds: 90)}) async {
    final deadline = DateTime.now().add(maxWait);
    while (DateTime.now().isBefore(deadline)) {
      try {
        final response = await http
            .get(Uri.parse('$baseUrl/health'))
            .timeout(const Duration(seconds: 20));
        if (response.statusCode == 200) return true;
      } catch (_) {}
      await Future.delayed(const Duration(seconds: 3));
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Auth
  // ---------------------------------------------------------------------------

  static Future<Map<String, dynamic>> signup({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/signup'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'name': name, 'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 60));
      final data = _decode(response);
      if (response.statusCode == 200) {
        await _saveSession(data);
        return {'success': true, 'data': data};
      }
      return {'success': false, 'message': _errorMessage(data, 'Signup failed')};
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 60));
      final data = _decode(response);
      if (response.statusCode == 200) {
        await _saveSession(data);
        return {'success': true, 'token': data['access_token']};
      }
      return {'success': false, 'message': _errorMessage(data, 'Login failed')};
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  static Future<void> logout() async {
    final refreshToken = await _getRefreshToken();
    if (refreshToken != null) {
      try {
        await http
            .post(
              Uri.parse('$baseUrl/auth/logout'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'refresh_token': refreshToken}),
            )
            .timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  // ---------------------------------------------------------------------------
  // Calibration (server is the source of truth)
  // ---------------------------------------------------------------------------

  static Future<bool> isCalibrated() async {
    final profile = await getProfile();
    if (profile['success'] == true && profile['data'] is Map) {
      final calibrated = profile['data']['is_calibrated'] == true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('calibrated', calibrated);
      return calibrated;
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('calibrated') ?? false;
  }

  static Future<void> setCalibrated() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('calibrated', true);
  }

  // ---------------------------------------------------------------------------
  // Users
  // ---------------------------------------------------------------------------

  static Future<Map<String, dynamic>> getMe() => _simple('GET', '/users/me');

  static Future<Map<String, dynamic>> getProfile() => _simple('GET', '/users/profile');

  /// Sends only real values: nulls, zero and negatives are dropped so a blank
  /// field never wipes or corrupts the profile.
  static Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) {
    final clean = <String, dynamic>{};
    data.forEach((key, value) {
      if (value == null) return;
      if (value is num && value <= 0) return;
      if (value is String && value.trim().isEmpty) return;
      clean[key] = value;
    });
    if (clean.isEmpty) {
      return Future.value({'success': false, 'message': 'Nothing to update'});
    }
    return _simple('PUT', '/users/profile', body: clean, fallbackError: 'Could not save profile');
  }

  // ---------------------------------------------------------------------------
  // Workouts & exercises
  // ---------------------------------------------------------------------------

  static Future<Map<String, dynamic>> createWorkout({
    required String date,
    required String notes,
    int? durationMins,
  }) {
    return _simple('POST', '/workouts/', body: {
      'date': date,
      'notes': notes,
      if (durationMins != null) 'duration_mins': durationMins,
    });
  }

  static Future<Map<String, dynamic>> logExercise({
    required int sessionId,
    required String name,
    required int sets,
    required int reps,
    required double weightKg,
  }) {
    return _simple('POST', '/exercises/', body: {
      'session_id': sessionId,
      'name': name,
      'sets': sets,
      'reps': reps,
      'weight_kg': weightKg,
    });
  }

  static Future<Map<String, dynamic>> getWorkouts() => _simple('GET', '/workouts/');

  static Future<bool> deleteWorkout(int sessionId) async {
    final result = await _simple('DELETE', '/workouts/$sessionId');
    return result['success'] == true;
  }

  // ---------------------------------------------------------------------------
  // AI & progress
  // ---------------------------------------------------------------------------

  static Future<Map<String, dynamic>> getAIRecommendation({
    required String goal,
    required bool includeDiet,
    required bool includeWorkout,
  }) {
    return _simple(
      'POST',
      '/ai/recommend',
      body: {
        'goal': goal,
        'include_diet': includeDiet,
        'include_workout': includeWorkout,
      },
      timeout: const Duration(seconds: 60),
      fallbackError: 'AI request failed',
    );
  }

  static Future<Map<String, dynamic>> getProgressSummary() =>
      _simple('GET', '/progress/summary');

  // ---------------------------------------------------------------------------
  // Cached user info (instant UI while the network catches up)
  // ---------------------------------------------------------------------------

  static Future<String?> cachedName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('name');
  }

  // ---------------------------------------------------------------------------
  // Phase 2: progress, routines, check-ins, coach, notifications
  // ---------------------------------------------------------------------------

  static Future<Map<String, dynamic>> getProgressOverview({int? year, int? month}) {
    final q = (year != null && month != null) ? '?year=$year&month=$month' : '';
    return _simple('GET', '/progress/overview$q');
  }

  static Future<Map<String, dynamic>> getCalendar(int year, int month) =>
      _simple('GET', '/progress/calendar?year=$year&month=$month');

  static Future<Map<String, dynamic>> getVolumeTrend({int weeks = 12}) =>
      _simple('GET', '/progress/volume?weeks=$weeks');

  static Future<Map<String, dynamic>> getLifts() => _simple('GET', '/progress/lifts');

  static Future<Map<String, dynamic>> getLiftHistory(String name) =>
      _simple('GET', '/progress/lifts/${Uri.encodeComponent(name)}/history');

  static Future<Map<String, dynamic>> getPRs() => _simple('GET', '/progress/prs');

  static Future<Map<String, dynamic>> getRoutines() => _simple('GET', '/routines');

  static Future<Map<String, dynamic>> saveRoutine({
    int? id,
    required String name,
    required List<Map<String, dynamic>> exercises,
  }) {
    final body = {'name': name, 'exercises': exercises};
    return id == null
        ? _simple('POST', '/routines', body: body, fallbackError: 'Could not save routine')
        : _simple('PUT', '/routines/$id', body: body, fallbackError: 'Could not save routine');
  }

  static Future<bool> deleteRoutine(int id) async =>
      (await _simple('DELETE', '/routines/$id'))['success'] == true;

  static Future<Map<String, dynamic>> getCheckins() => _simple('GET', '/checkins');

  static Future<Map<String, dynamic>> getCheckinSummary() => _simple('GET', '/checkins/summary');

  static Future<Map<String, dynamic>> createCheckin({required double weightKg, double? heightCm}) =>
      _simple('POST', '/checkins',
          body: {'weight_kg': weightKg, if (heightCm != null && heightCm > 0) 'height_cm': heightCm},
          fallbackError: 'Could not save check-in');

  static Future<Map<String, dynamic>> getCoachMessages() => _simple('GET', '/coach/messages');

  static Future<Map<String, dynamic>> sendCoachMessage(String content) => _simple(
        'POST',
        '/coach/messages',
        body: {'content': content},
        timeout: const Duration(seconds: 60),
        fallbackError: 'Coach could not answer',
      );

  static Future<bool> clearCoachMessages() async =>
      (await _simple('DELETE', '/coach/messages'))['success'] == true;

  static Future<Map<String, dynamic>> getNotifications() => _simple('GET', '/notifications');

  static Future<void> markNotificationsRead() async {
    await _simple('POST', '/notifications/read-all');
  }
}
