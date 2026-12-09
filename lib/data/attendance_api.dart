import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
        !const {
          'clocked_in',
          'clocked_out',
          'break_started',
          'break_ended',
        }.contains(action) ||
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

  Future<ClockContext> clockContext({required String pin}) async {
    try {
      final response = await ApiRetry.send(
        client: _client,
        method: 'POST',
        uri: _endpoint('clock-context'),
        headers: const {'content-type': 'application/json'},
        body: jsonEncode({'pin': pin}),
        timeout: const Duration(seconds: 20),
      );
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        throw const ClockApiException(
          'The server returned an invalid response.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = payload['message'];
        throw ClockApiException(
          message is String ? message : 'Unable to verify the employee code.',
        );
      }
      return ClockContext.fromJson(payload);
    } on ClockApiException {
      rethrow;
    } on TimeoutException {
      throw const ClockApiException('The server took too long to respond.');
    } on SocketException {
      throw const ClockApiException(
        'Could not connect to the server. Check your network and try again.',
      );
    } on http.ClientException {
      throw const ClockApiException(
        'Could not connect to the server. Check your network and try again.',
      );
    } on FormatException {
      throw const ClockApiException('The server returned an invalid response.');
    }
  }

  Future<ClockResult> clock({
    required String pin,
    String? action,
    bool? breaksComplete,
    DeviceLocation? location,
    int? locationId,
    Uint8List? photoBytes,
    bool photoConsent = false,
  }) async {
    if ((photoConsent && photoBytes == null) ||
        (photoBytes != null &&
            (!photoConsent || photoBytes.isEmpty || action != 'clock_in'))) {
      throw const ClockApiException(
        'A clock-in photo and employee approval are both required.',
      );
    }
    final body = <String, dynamic>{'pin': pin};
    if (action != null) body['action'] = action;
    if (breaksComplete != null) {
      body['breaks_complete'] = breaksComplete;
    }
    if (location != null) {
      body.addAll({
        'latitude': location.latitude,
        'longitude': location.longitude,
        'accuracy_m': location.accuracyMeters,
      });
    }
    if (locationId != null) body['location_id'] = locationId;
    if (photoBytes != null) body['photo_consent'] = true;
    try {
      final response = photoBytes == null
          ? await ApiRetry.send(
              client: _client,
              method: 'POST',
              uri: _endpoint('clock-events'),
              headers: const {'content-type': 'application/json'},
              body: jsonEncode(body),
              timeout: const Duration(seconds: 20),
            )
          : await _sendClockInPhoto(body, photoBytes);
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

  Future<http.Response> _sendClockInPhoto(
    Map<String, dynamic> body,
    Uint8List photoBytes,
  ) async {
    final request = http.MultipartRequest('POST', _endpoint('clock-events'));
    for (final entry in body.entries) {
      request.fields[entry.key] = entry.value.toString();
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        'photo',
        photoBytes,
        filename: 'clock-in.jpg',
      ),
    );
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 20));
    return http.Response.fromStream(
      streamed,
    ).timeout(const Duration(seconds: 20));
  }

  Uri _endpoint(String endpoint) {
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
    return uri.resolve(endpoint);
  }
}

class ClockLocationOption {
  const ClockLocationOption({
    required this.id,
    required this.name,
    required this.locationVerificationRequired,
    this.clockInPhotoRequired = false,
  });

  final int id;
  final String name;
  final bool locationVerificationRequired;
  final bool clockInPhotoRequired;

  factory ClockLocationOption.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final required = json['location_verification_required'];
    final clockInPhotoRequired = json['clock_in_photo_required'];
    if (id is! num ||
        name is! String ||
        required is! bool ||
        (clockInPhotoRequired != null && clockInPhotoRequired is! bool)) {
      throw const ClockApiException(
        'The server returned invalid location data.',
      );
    }
    return ClockLocationOption(
      id: id.toInt(),
      name: name,
      locationVerificationRequired: required,
      clockInPhotoRequired: clockInPhotoRequired == true,
    );
  }
}

class ClockContext {
  const ClockContext({
    required this.employeeName,
    required this.locations,
    this.openShiftLocationId,
    this.shiftStatus,
  });

  final String employeeName;
  final List<ClockLocationOption> locations;
  final int? openShiftLocationId;
  final String? shiftStatus;

  factory ClockContext.fromJson(Map<String, dynamic> json) {
    final employeeName = json['employee_name'];
    final rawLocations = json['locations'];
    final openShiftLocationId = json['open_shift_location_id'];
    final rawShiftStatus = json['shift_status'];
    if (rawShiftStatus != null &&
        (rawShiftStatus is! String ||
            !const {'working', 'on_break'}.contains(rawShiftStatus))) {
      throw const ClockApiException(
        'The server returned invalid attendance status.',
      );
    }
    final shiftStatus =
        rawShiftStatus ?? (openShiftLocationId == null ? null : 'working');
    if (employeeName is! String ||
        rawLocations is! List ||
        (openShiftLocationId != null && openShiftLocationId is! num)) {
      throw const ClockApiException(
        'The server returned invalid attendance settings.',
      );
    }
    final locations = <ClockLocationOption>[];
    for (final rawLocation in rawLocations) {
      if (rawLocation is! Map) {
        throw const ClockApiException(
          'The server returned invalid location data.',
        );
      }
      locations.add(
        ClockLocationOption.fromJson(Map<String, dynamic>.from(rawLocation)),
      );
    }
    return ClockContext(
      employeeName: employeeName,
      locations: List.unmodifiable(locations),
      openShiftLocationId: (openShiftLocationId as num?)?.toInt(),
      shiftStatus: shiftStatus as String?,
    );
  }
}
