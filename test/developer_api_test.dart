import 'dart:convert';

import 'package:clock_in_clock_out/data/developer_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('developer requests use a separate in-memory bearer token', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/developer/auth/login')) {
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'email': 'dev@example.test',
          'password': 'developer-password',
        });
        return http.Response(jsonEncode({'token': 'developer-token'}), 200);
      }

      expect(request.url.path.endsWith('/developer/organizations'), isTrue);
      expect(request.headers['authorization'], 'Bearer developer-token');
      return http.Response(
        jsonEncode({
          'organizations': [
            {
              'id': 12,
              'name': 'Northwind',
              'slug': 'northwind',
              'active_locations': 1,
              'active_employees': 20,
              'subscription': {'plan_id': 1, 'status': 'trialing'},
            },
          ],
        }),
        200,
      );
    });

    final api = DeveloperApi(
      baseUrl: 'https://mysite.test/api/',
      client: client,
    );
    await api.signIn(email: 'dev@example.test', password: 'developer-password');
    final organizations = await api.organizations();
    expect(organizations.single['slug'], 'northwind');
  });

  test('plan requests carry the selected feature entitlements', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/developer/auth/login')) {
        return http.Response(jsonEncode({'token': 'developer-token'}), 200);
      }
      expect(request.url.path.endsWith('/developer/plans'), isTrue);
      expect(request.method, 'POST');
      expect(request.headers['authorization'], 'Bearer developer-token');
      expect(jsonDecode(request.body), {
        'code': 'team',
        'feature_codes': ['location_verification', 'schedule_calendar'],
      });
      return http.Response(
        jsonEncode({
          'plan': {
            'id': 3,
            'code': 'team',
            'feature_codes': ['location_verification', 'schedule_calendar'],
          },
        }),
        201,
      );
    });
    final api = DeveloperApi(
      baseUrl: 'https://mysite.test/api/',
      client: client,
    );
    await api.signIn(email: 'dev@example.test', password: 'developer-password');
    final plan = await api.createPlan({
      'code': 'team',
      'feature_codes': ['location_verification', 'schedule_calendar'],
    });

    expect(plan['feature_codes'], [
      'location_verification',
      'schedule_calendar',
    ]);
  });

  test(
    'Owner invitation acceptance is public and sends only token/password',
    () async {
      final client = MockClient((request) async {
        expect(
          request.url.path.endsWith('/developer/invitations/accept'),
          isTrue,
        );
        expect(request.headers.containsKey('authorization'), isFalse);
        expect(jsonDecode(request.body), {
          'token': 'one-time-invite-token',
          'password': 'long-enough-owner-password',
        });
        return http.Response(jsonEncode({'status': 'accepted'}), 200);
      });

      final api = DeveloperApi(
        baseUrl: 'https://mysite.test/api/',
        client: client,
      );
      await api.acceptInvitation(
        token: 'one-time-invite-token',
        password: 'long-enough-owner-password',
      );
    },
  );
}
