import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class DeveloperApiException implements Exception {
  const DeveloperApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DeveloperApi {
  DeveloperApi({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? _token;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  Future<void> signIn({required String email, required String password}) async {
    final response = await _request(
      'POST',
      'developer/auth/login',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
    final token = response['token'];
    if (token is! String || token.isEmpty) {
      throw const DeveloperApiException(
        'The server returned an invalid sign-in response.',
      );
    }
    _token = token;
  }

  Future<Map<String, dynamic>> currentUser() async {
    return _request('GET', 'developer/auth/me');
  }

  Future<void> signOut() async {
    try {
      await _request('POST', 'developer/auth/logout');
    } finally {
      _token = null;
    }
  }

  Future<List<Map<String, dynamic>>> organizations() async {
    final response = await _request('GET', 'developer/organizations');
    return _mapList(response['organizations']);
  }

  Future<List<Map<String, dynamic>>> plans() async {
    final response = await _request('GET', 'developer/plans');
    return _mapList(response['plans']);
  }

  Future<Map<String, dynamic>> createOrganization({
    required String name,
    required String slug,
    required String ownerEmail,
    required int planId,
    required String status,
    String? nextPaymentDueUtc,
  }) async {
    final response = await _request(
      'POST',
      'developer/organizations',
      body: {
        'name': name,
        'slug': slug,
        'owner_email': ownerEmail,
        'plan_id': planId,
        'status': status,
        'next_payment_due_at_utc': nextPaymentDueUtc,
      },
    );
    return _asMap(response);
  }

  Future<Map<String, dynamic>> updateSubscription(
    int organizationId, {
    required int planId,
    required String status,
    String? endsAtUtc,
    String? nextPaymentDueUtc,
    String? lastPaidAtUtc,
  }) async {
    final body = <String, dynamic>{
      'plan_id': planId,
      'status': status,
      'ends_at_utc': endsAtUtc,
      'next_payment_due_at_utc': nextPaymentDueUtc,
      'last_paid_at_utc': lastPaidAtUtc,
    };
    final response = await _request(
      'PATCH',
      'developer/organizations/$organizationId/subscription',
      body: body,
    );
    return _asMap(response['subscription']);
  }

  Future<bool> resendOwnerInvitation(int organizationId) async {
    final response = await _request(
      'POST',
      'developer/organizations/$organizationId/owner-invitation/resend',
    );
    return response['invitation_email_sent'] == true;
  }

  Future<Map<String, dynamic>> createPlan(Map<String, dynamic> plan) async {
    final response = await _request('POST', 'developer/plans', body: plan);
    return _asMap(response['plan']);
  }

  Future<Map<String, dynamic>> updatePlan(
    int id,
    Map<String, dynamic> plan,
  ) async {
    final response = await _request('PATCH', 'developer/plans/$id', body: plan);
    return _asMap(response['plan']);
  }

  Future<void> acceptInvitation({
    required String token,
    required String password,
  }) async {
    await _request(
      'POST',
      'developer/invitations/accept',
      body: {'token': token, 'password': password},
      authenticated: false,
    );
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    if (!isConfigured) {
      throw const DeveloperApiException('The API address is not configured.');
    }
    final normalizedBaseUrl = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final baseUri = Uri.tryParse(normalizedBaseUrl);
    if (baseUri == null || !baseUri.hasScheme || !baseUri.hasAuthority) {
      throw const DeveloperApiException(
        'The configured API address is invalid.',
      );
    }
    if (baseUri.scheme != 'https' &&
        !const bool.fromEnvironment('ALLOW_HTTP')) {
      throw const DeveloperApiException(
        'The API must use HTTPS. HTTP is allowed only for local development.',
      );
    }
    if (authenticated && _token == null) {
      throw const DeveloperApiException('Sign in to continue.');
    }

    final headers = <String, String>{'content-type': 'application/json'};
    if (authenticated) headers['authorization'] = 'Bearer $_token';

    try {
      final request = http.Request(method, baseUri.resolve(path))
        ..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 20));
      final response = await http.Response.fromStream(streamed);
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const DeveloperApiException(
          'The server returned an invalid response.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 401 && authenticated) _token = null;
        final message = decoded['message'];
        throw DeveloperApiException(
          message is String ? message : 'The request could not be completed.',
        );
      }
      return decoded;
    } on DeveloperApiException {
      rethrow;
    } on TimeoutException {
      throw const DeveloperApiException('The server took too long to respond.');
    } on http.ClientException {
      throw const DeveloperApiException(
        'Could not connect to the server. Check your network and try again.',
      );
    } on FormatException {
      throw const DeveloperApiException(
        'The server returned an invalid response.',
      );
    }
  }

  static List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) {
      throw const DeveloperApiException('The server returned an invalid list.');
    }
    return value.map(_asMap).toList(growable: false);
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is! Map) {
      throw const DeveloperApiException('The server returned invalid data.');
    }
    return Map<String, dynamic>.from(value);
  }
}
