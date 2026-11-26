import 'dart:convert';

import 'package:clock_in_clock_out/data/employee_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('employee login token authorizes shift and absence requests', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/employee/auth/login')) {
        return http.Response(
          jsonEncode({
            'token': 'employee-session-token',
            'user': {
              'id': 42,
              'full_name': 'Alex Employee',
              'email': 'alex@example.test',
              'must_change_password': false,
              'locations': [
                {'id': 5, 'name': 'Main site', 'timezone': 'America/Toronto'},
              ],
            },
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/employee/shifts')) {
        return http.Response(jsonEncode({'shifts': []}), 200);
      }
      if (request.url.path.endsWith('/employee/leave-requests')) {
        return http.Response(jsonEncode({'leave_requests': []}), 200);
      }
      return http.Response(jsonEncode({'id': 7, 'status': 'pending'}), 201);
    });

    final api = EmployeeApi(
      baseUrl: 'https://mysite.test/new_app/api/public/',
      client: client,
    );
    final user = await api.signIn(
      email: 'alex@example.test',
      password: 'a-temporary-password',
    );
    expect(user['must_change_password'], false);

    await api.shifts();
    await api.leaveRequests();
    await api.createLeaveRequest(
      locationId: 5,
      leaveType: 'vacation',
      startDate: '2026-12-01',
      endDate: '2026-12-02',
      reason: 'Family plans',
    );

    expect(requests, hasLength(4));
    for (final request in requests.skip(1)) {
      expect(request.headers['authorization'], 'Bearer employee-session-token');
    }
    expect(requests.last.method, 'POST');
    expect(jsonDecode(requests.last.body), {
      'location_id': 5,
      'leave_type': 'vacation',
      'start_date': '2026-12-01',
      'end_date': '2026-12-02',
      'start_time': null,
      'end_time': null,
      'reason': 'Family plans',
    });
  });

  test(
    'requests a bounded employee calendar with the chosen date range',
    () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/employee/auth/login')) {
          return http.Response(
            jsonEncode({
              'token': 'employee-token',
              'user': {
                'id': 42,
                'full_name': 'Alex Employee',
                'email': 'employee@example.test',
                'must_change_password': false,
                'locations': [],
              },
            }),
            200,
          );
        }
        expect(request.url.path, endsWith('/employee/calendar'));
        expect(request.url.queryParameters, {
          'from': '2026-11-01',
          'to': '2027-01-30',
        });
        return http.Response(
          jsonEncode({
            'from': '2026-11-01',
            'to': '2027-01-30',
            'events': [
              {
                'type': 'holiday',
                'date': '2026-12-25',
                'name': 'Christmas Day',
                'jurisdiction': 'ON',
              },
            ],
            'compensation': null,
          }),
          200,
        );
      });
      final api = EmployeeApi(
        baseUrl: 'https://api.example.test/',
        client: client,
      );
      await api.signIn(
        email: 'employee@example.test',
        password: 'valid-password',
      );
      final result = await api.calendar(from: '2026-11-01', to: '2027-01-30');

      expect(result['from'], '2026-11-01');
      expect((result['events'] as List).single['type'], 'holiday');
    },
  );
}
