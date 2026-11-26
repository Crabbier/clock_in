import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AdminApiException implements Exception {
  const AdminApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AdminApi {
  AdminApi({required this.baseUrl, http.Client? client})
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
      'admin/auth/login',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
    final token = response['token'];
    final user = response['user'];
    if (token is! String || user is! Map) {
      throw const AdminApiException(
        'The server returned an invalid sign-in response.',
      );
    }
    _token = token;
    return Map<String, dynamic>.from(user);
  }

  Future<Map<String, dynamic>> currentUser() async {
    return _request('GET', 'admin/auth/me');
  }

  Future<void> signOut() async {
    try {
      await _request('POST', 'admin/auth/logout');
    } finally {
      _token = null;
    }
  }

  Future<List<Map<String, dynamic>>> locations() async {
    final response = await _request('GET', 'admin/locations');
    return _mapList(response['locations']);
  }

  Future<Map<String, dynamic>> createLocation(
    Map<String, dynamic> location,
  ) async {
    final response = await _request('POST', 'admin/locations', body: location);
    return _asMap(response['location']);
  }

  Future<Map<String, dynamic>> updateLocation(
    int id,
    Map<String, dynamic> location,
  ) async {
    final response = await _request(
      'PATCH',
      'admin/locations/$id',
      body: location,
    );
    return _asMap(response['location']);
  }

  Future<List<Map<String, dynamic>>> employees() async {
    final response = await _request('GET', 'admin/employees');
    return _mapList(response['employees']);
  }

  Future<Map<String, dynamic>> createEmployee({
    required String fullName,
    required List<int> locationIds,
  }) async {
    return _request(
      'POST',
      'admin/employees',
      body: {'full_name': fullName, 'location_ids': locationIds},
    );
  }

  Future<void> updateEmployee(int id, Map<String, dynamic> changes) async {
    await _request('PATCH', 'admin/employees/$id', body: changes);
  }

  Future<Map<String, dynamic>> employeeEmployment(int id) async {
    return _request('GET', 'admin/employees/$id/employment');
  }

  Future<void> saveEmployeeEmployment(
    int id,
    Map<String, dynamic> employment,
  ) async {
    await _request('PUT', 'admin/employees/$id/employment', body: employment);
  }

  Future<List<Map<String, dynamic>>> employeePayHistory(int id) async {
    final response = await _request('GET', 'admin/employees/$id/pay-history');
    return _mapList(response['records']);
  }

  Future<int> importEmployeePayHistory(
    int employeeId,
    List<Map<String, dynamic>> records,
  ) async {
    final response = await _request(
      'POST',
      'admin/employees/$employeeId/pay-history',
      body: {'records': records},
    );
    final count = response['records_imported'];
    if (count is! num) {
      throw const AdminApiException(
        'The server returned an invalid payroll-history response.',
      );
    }
    return count.toInt();
  }

  Future<void> createEmployeeSpecialShift(
    int employeeId,
    Map<String, dynamic> shift,
  ) async {
    await _request(
      'POST',
      'admin/employees/$employeeId/special-shifts',
      body: shift,
    );
  }

  Future<void> cancelEmployeeSpecialShift(
    int employeeId,
    int specialShiftId,
  ) async {
    await _request(
      'PATCH',
      'admin/employees/$employeeId/special-shifts/$specialShiftId',
      body: const {'status': 'cancelled'},
    );
  }

  Future<String> resetEmployeePin(int id) async {
    final response = await _request('POST', 'admin/employees/$id/pin-reset');
    final pin = response['temporary_pin'];
    if (pin is! String) {
      throw const AdminApiException(
        'The server returned an invalid PIN response.',
      );
    }
    return pin;
  }

  Future<Map<String, dynamic>> createEmployeePortalAccount({
    required int employeeId,
    required String email,
  }) async {
    return _request(
      'POST',
      'admin/employees/$employeeId/portal-account',
      body: {'email': email},
    );
  }

  Future<String> resetEmployeePortalPassword(int employeeId) async {
    final response = await _request(
      'POST',
      'admin/employees/$employeeId/portal-account/password-reset',
    );
    final password = response['temporary_password'];
    if (password is! String) {
      throw const AdminApiException(
        'The server returned an invalid temporary password.',
      );
    }
    return password;
  }

  Future<List<Map<String, dynamic>>> shifts({
    int? locationId,
    String status = 'all',
  }) async {
    final query = <String, String>{'limit': '100', 'status': status};
    if (locationId != null) query['location_id'] = '$locationId';
    final response = await _request(
      'GET',
      'admin/shifts',
      queryParameters: query,
    );
    return _mapList(response['shifts']);
  }

  Future<void> adjustShift({
    required int id,
    required String clockedInAt,
    required String? clockedOutAt,
    required String reason,
  }) async {
    await _request(
      'PATCH',
      'admin/shifts/$id',
      body: {
        'clocked_in_at': clockedInAt,
        'clocked_out_at': clockedOutAt,
        'reason': reason,
      },
    );
  }

  Future<List<Map<String, dynamic>>> shiftAdjustments(int id) async {
    final response = await _request('GET', 'admin/shifts/$id/adjustments');
    return _mapList(response['adjustments']);
  }

  Future<List<Map<String, dynamic>>> leaveRequests({
    String status = 'pending',
    int? locationId,
  }) async {
    final query = <String, String>{'status': status};
    if (locationId != null) query['location_id'] = '$locationId';
    final response = await _request(
      'GET',
      'admin/leave-requests',
      queryParameters: query,
    );
    return _mapList(response['leave_requests']);
  }

  Future<void> decideLeaveRequest({
    required int id,
    required String decision,
    String? note,
  }) async {
    await _request(
      'PATCH',
      'admin/leave-requests/$id/decision',
      body: {'decision': decision, 'note': note},
    );
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) async {
    if (!isConfigured) {
      throw const AdminApiException('The API address is not configured.');
    }

    final normalizedBaseUrl = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final baseUri = Uri.tryParse(normalizedBaseUrl);
    if (baseUri == null || !baseUri.hasScheme || !baseUri.hasAuthority) {
      throw const AdminApiException('The configured API address is invalid.');
    }
    if (baseUri.scheme != 'https' &&
        !const bool.fromEnvironment('ALLOW_HTTP')) {
      throw const AdminApiException(
        'The API must use HTTPS. HTTP is allowed only for local development.',
      );
    }
    if (authenticated && _token == null) {
      throw const AdminApiException('Sign in to continue.');
    }

    final uri = baseUri.resolve(path).replace(queryParameters: queryParameters);
    final headers = <String, String>{'content-type': 'application/json'};
    if (authenticated) headers['authorization'] = 'Bearer $_token';

    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 20));
      final response = await http.Response.fromStream(streamed);
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const AdminApiException(
          'The server returned an invalid response.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message'];
        if (response.statusCode == 401 && authenticated) _token = null;
        throw AdminApiException(
          message is String ? message : 'The request could not be completed.',
        );
      }
      return decoded;
    } on AdminApiException {
      rethrow;
    } on TimeoutException {
      throw const AdminApiException('The server took too long to respond.');
    } on http.ClientException {
      throw const AdminApiException(
        'Could not connect to the server. Check your network and try again.',
      );
    } on FormatException {
      throw const AdminApiException('The server returned an invalid response.');
    }
  }

  static List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) {
      throw const AdminApiException('The server returned an invalid list.');
    }
    return value.map(_asMap).toList(growable: false);
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is! Map) {
      throw const AdminApiException('The server returned invalid data.');
    }
    return Map<String, dynamic>.from(value);
  }
}
