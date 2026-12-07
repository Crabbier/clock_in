import 'package:clock_in_clock_out/data/api_retry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('retries a network failure once', () async {
    var attempts = 0;
    final client = MockClient((_) async {
      attempts++;
      if (attempts == 1) {
        throw http.ClientException('Temporary network failure');
      }
      return http.Response('{}', 200);
    });

    final response = await ApiRetry.send(
      client: client,
      method: 'GET',
      uri: Uri.parse('https://api.example.test/health'),
      timeout: const Duration(seconds: 5),
    );

    expect(attempts, 2);
    expect(response.statusCode, 200);
  });

  test('retries retryable server responses', () async {
    var attempts = 0;
    final client = MockClient((_) async {
      attempts++;
      if (attempts == 1) {
        return http.Response('{"error":"temporary_unavailable"}', 503);
      }
      return http.Response('{}', 200);
    });

    final response = await ApiRetry.send(
      client: client,
      method: 'GET',
      uri: Uri.parse('https://api.example.test/health'),
      timeout: const Duration(seconds: 5),
    );

    expect(attempts, 2);
    expect(response.statusCode, 200);
  });

  test('does not retry authorization responses', () async {
    var attempts = 0;
    final client = MockClient((_) async {
      attempts++;
      return http.Response(
        '{"error":"unauthorized","message":"Sign in again."}',
        401,
      );
    });

    final response = await ApiRetry.send(
      client: client,
      method: 'GET',
      uri: Uri.parse('https://api.example.test/admin/auth/me'),
      timeout: const Duration(seconds: 5),
    );

    expect(attempts, 1);
    expect(response.statusCode, 401);
  });

  test('does not retry a write after a server error', () async {
    var attempts = 0;
    final response = await ApiRetry.send(
      client: MockClient((_) async {
        attempts++;
        return http.Response('{"error":"temporary_unavailable"}', 503);
      }),
      method: 'POST',
      uri: Uri.parse('https://api.example.test/clock-events'),
      timeout: const Duration(seconds: 5),
    );

    expect(attempts, 1);
    expect(response.statusCode, 503);
  });

  test('does not retry a write after a network failure', () async {
    var attempts = 0;
    await expectLater(
      ApiRetry.send(
        client: MockClient((_) async {
          attempts++;
          throw http.ClientException('Response lost');
        }),
        method: 'PATCH',
        uri: Uri.parse('https://api.example.test/locations/1'),
        timeout: const Duration(seconds: 5),
      ),
      throwsA(isA<http.ClientException>()),
    );

    expect(attempts, 1);
  });
}
