import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiRetry {
  static const int defaultMaxAttempts = 2;

  static Future<http.Response> send({
    required http.Client client,
    required String method,
    required Uri uri,
    required Duration timeout,
    Map<String, String>? headers,
    String? body,
    int maxAttempts = defaultMaxAttempts,
  }) async {
    final attempts = maxAttempts < 1 ? 1 : maxAttempts;

    for (var attempt = 1; attempt <= attempts; attempt++) {
      try {
        final request = http.Request(method, uri)
          ..headers.addAll(headers ?? {});
        if (body != null) {
          request.body = body;
        }

        final streamed = await client.send(request).timeout(timeout);
        final response = await http.Response.fromStream(
          streamed,
        ).timeout(timeout);

        if (_isRetryableStatus(response.statusCode) && attempt < attempts) {
          await _waitBeforeRetry(attempt);
          continue;
        }
        return response;
      } on TimeoutException {
        if (attempt >= attempts) rethrow;
        await _waitBeforeRetry(attempt);
      } on http.ClientException {
        if (attempt >= attempts) rethrow;
        await _waitBeforeRetry(attempt);
      } on SocketException catch (error) {
        if (attempt >= attempts) {
          throw http.ClientException(error.message);
        }
        await _waitBeforeRetry(attempt);
      }
    }

    throw StateError('API retry attempts exhausted unexpectedly.');
  }

  static bool _isRetryableStatus(int statusCode) {
    return statusCode == 408 ||
        statusCode == 429 ||
        (statusCode >= 500 && statusCode <= 599);
  }

  static Future<void> _waitBeforeRetry(int completedAttempt) {
    return Future<void>.delayed(Duration(milliseconds: 250 * completedAttempt));
  }
}
