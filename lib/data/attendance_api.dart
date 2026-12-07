import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../location/device_location_service.dart';
import 'api_retry.dart';

class ClockResult {
  const ClockResult({
    required this.action,
    required this.employeeName,
    required this.recordedAt,
    this.locationName,
    this.hoursWorked,
  });

  final String action;
  final String employeeName;
  final DateTime recordedAt;
  final String? locationName;
  final double? hoursWorked;

  factory ClockResult.fromJson(Map<String, dynamic> json) {
    final action = json['action'];
    final employeeName = json['employee_name'];
    final recordedAt = json['recorded_at'];
    final locationName = json['location_name'];
    final hoursWorked = json['hours_worked'];
    if (action is! String ||
        (action != 'clocked_in' && action != 'clocked_out') ||
        employeeName is! String ||
        recordedAt is! String ||
        (locationName != null && locationName is! String) ||
        (hoursWorked != null && hoursWorked is! num)) {
      throw const ClockApiException('The server returned an invalid response.');
    }

    return ClockResult(
      action: action,
      employeeName: employeeName,
      recordedAt: DateTime.parse(recordedAt).toLocal(),
      locationName: locationName as String?,
      hoursWorked: (hoursWorked as num?)?.toDouble(),
    );
  }
}

class ClockApiException implements Exception {
  const ClockApiException(this.message);

  final String message;
}

class AttendanceApi {
  AttendanceApi({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client();

  static const _uncertainResultMessage =
      'Attendance may have been recorded. Ask a manager to check your shift before trying again.';

  final String baseUrl;
  final http.Client _client;

  Future<ClockResult> clock({
    required String pin,
    required DeviceLocation location,
  }) async {
    if (baseUrl.trim().isEmpty) {
      throw const ClockApiException(
        'The attendance API is not configured for this app.',
      );
    }

    final normalizedBaseUrl = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final uri = Uri.tryParse(normalizedBaseUrl);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      throw const ClockApiException('The configured API address is invalid.');
    }
    if (uri.scheme != 'https' && !const bool.fromEnvironment('ALLOW_HTTP')) {
      throw const ClockApiException(
        'The API must use HTTPS. HTTP is allowed only for local development.',
      );
    }

    try {
      final response = await ApiRetry.send(
        client: _client,
        method: 'POST',
        uri: uri.resolve('clock-events'),
        headers: const {'content-type': 'application/json'},
        body: jsonEncode({
          'pin': pin,
          'latitude': location.latitude,
          'longitude': location.longitude,
          'accuracy_m': location.accuracyMeters,
        }),
        timeout: const Duration(seconds: 20),
      );
      if (response.statusCode == 408 || response.statusCode >= 500) {
        throw const ClockApiException(_uncertainResultMessage);
      }
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        throw const ClockApiException(
          'The server returned an invalid response.',
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = payload['message'];
        throw ClockApiException(
          message is String ? message : 'Unable to record attendance.',
        );
      }

      return ClockResult.fromJson(payload);
    } on ClockApiException {
      rethrow;
    } on TimeoutException {
      throw const ClockApiException(_uncertainResultMessage);
    } on SocketException {
      throw const ClockApiException(_uncertainResultMessage);
    } on http.ClientException {
      throw const ClockApiException(_uncertainResultMessage);
    } on FormatException {
      throw const ClockApiException(_uncertainResultMessage);
    }
  }
}
