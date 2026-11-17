import 'dart:convert';

import 'package:clock_in_clock_out/data/admin_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'signs in and attaches the in-memory bearer token to admin requests',
    () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/admin/auth/login')) {
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {
            'email': 'admin@example.test',
            'password': 'correct-horse-battery-staple',
          });
          return http.Response(
            jsonEncode({
              'token': 'one-time-session-token',
              'user': {
                'id': 7,
                'email': 'admin@example.test',
                'role': 'admin',
                'locations': [],
              },
            }),
            200,
          );
        }

        expect(request.url.path.endsWith('/admin/auth/me'), isTrue);
        expect(
          request.headers['authorization'],
          'Bearer one-time-session-token',
        );
        return http.Response(
          jsonEncode({
            'id': 7,
            'email': 'admin@example.test',
            'role': 'admin',
            'locations': [],
          }),
          200,
        );
      });

      final api = AdminApi(
        baseUrl: 'https://mysite.test/new_app/api/public/',
        client: client,
      );
      final user = await api.signIn(
        email: 'admin@example.test',
        password: 'correct-horse-battery-staple',
      );
      expect(user['role'], 'admin');
      expect((await api.currentUser())['email'], 'admin@example.test');
    },
  );

  test('reports server-provided authorization errors', () async {
    final api = AdminApi(
      baseUrl: 'https://mysite.test/api/',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': 'authentication_required',
            'message': 'Sign in to continue.',
          }),
          401,
        ),
      ),
    );

    await expectLater(
      api.currentUser(),
      throwsA(
        isA<AdminApiException>().having(
          (error) => error.message,
          'message',
          'Sign in to continue.',
        ),
      ),
    );
  });
}
