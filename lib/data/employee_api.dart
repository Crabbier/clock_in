import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_retry.dart';

class EmployeeApiException implements Exception {
  const EmployeeApiException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

class EmployeeApi {
  EmployeeApi({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? _token;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  Future<Map<String, dynamic>> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      'employee/auth/login',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
    final token = response['token'];
    final user = response['user'];
    if (token is! String || user is! Map) {
      throw const EmployeeApiException(
        'The server returned an invalid sign-in response.',
      );
    }
    _token = token;
    return Map<String, dynamic>.from(user);
  }

  Future<Map<String, dynamic>> currentUser() async {
    return _request('GET', 'employee/auth/me');
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _request(
      'POST',
      'employee/auth/change-password',
      body: {'current_password': currentPassword, 'new_password': newPassword},
    );
  }

  Future<void> signOut() async {
    try {
      await _request('POST', 'employee/auth/logout');
    } finally {
      _token = null;
    }
  }

  Future<List<Map<String, dynamic>>> shifts() async {
    final response = await _request('GET', 'employee/shifts');
    return _mapList(response['shifts']);
  }

  Future<Map<String, dynamic>> calendar({String? from, String? to}) async {
    final queryParameters = <String, String>{};
    if (from != null) queryParameters['from'] = from;
    if (to != null) queryParameters['to'] = to;
    return _request(
      'GET',
      'employee/calendar',
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    );
  }

  Future<List<Map<String, dynamic>>> leaveRequests() async {
    final response = await _request('GET', 'employee/leave-requests');
    return _mapList(response['leave_requests']);
  }

  Future<void> createLeaveRequest({
    required int locationId,
    required String leaveType,
    required String startDate,
    required String endDate,
    String? startTime,
    String? endTime,
    String? reason,
  }) async {
    await _request(
      'POST',
      'employee/leave-requests',
      body: {
        'location_id': locationId,
        'leave_type': leaveType,
        'start_date': startDate,
        'end_date': endDate,
        'start_time': startTime,
        'end_time': endTime,
        'reason': reason,
      },
    );
  }

  Future<void> cancelLeaveRequest(int id) async {
    await _request('POST', 'employee/leave-requests/$id/cancel');
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) async {
    if (!isConfigured) {
      throw const EmployeeApiException('The API address is not configured.');
    }
    final normalizedBaseUrl = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final baseUri = Uri.tryParse(normalizedBaseUrl);
    if (baseUri == null || !baseUri.hasScheme || !baseUri.hasAuthority) {
      throw const EmployeeApiException(
        'The configured API address is invalid.',
      );
    }
    if (baseUri.scheme != 'https' &&
        !const bool.fromEnvironment('ALLOW_HTTP')) {
      throw const EmployeeApiException(
        'The API must use HTTPS. HTTP is allowed only for local development.',
      );
    }
    if (authenticated && _token == null) {
      throw const EmployeeApiException('Sign in to continue.');
    }

    final uri = baseUri.resolve(path).replace(queryParameters: queryParameters);
    final headers = <String, String>{'content-type': 'application/json'};
    if (authenticated) headers['authorization'] = 'Bearer $_token';

    try {
      final response = await ApiRetry.send(
        client: _client,
        method: method,
        uri: uri,
        headers: headers,
        body: body == null ? null : jsonEncode(body),
        timeout: const Duration(seconds: 20),
      );
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const EmployeeApiException(
          'The server returned an invalid response.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message'];
        if (response.statusCode == 401 && authenticated) _token = null;
        throw EmployeeApiException(
          message is String ? message : 'The request could not be completed.',
          code: decoded['error'] is String ? decoded['error'] as String : null,
        );
      }
      return decoded;
    } on EmployeeApiException {
      rethrow;
    } on TimeoutException {
      throw const EmployeeApiException('The server took too long to respond.');
    } on http.ClientException {
      throw const EmployeeApiException(
        'Could not connect to the server. Check your network and try again.',
      );
    } on FormatException {
      throw const EmployeeApiException(
        'The server returned an invalid response.',
      );
    }
  }

  static List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) {
      throw const EmployeeApiException('The server returned an invalid list.');
    }
    return value
        .map((item) {
          if (item is! Map) {
            throw const EmployeeApiException(
              'The server returned invalid data.',
            );
          }
          return Map<String, dynamic>.from(item);
        })
        .toList(growable: false);
  }
}
