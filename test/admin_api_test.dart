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

  test('loads calendar events and submits a bulk day-off assignment', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/admin/auth/login')) {
        return http.Response(
          jsonEncode({
            'token': 'admin-token',
            'user': {
              'id': 1,
              'email': 'admin@example.test',
              'role': 'admin',
              'locations': [],
            },
          }),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer admin-token');
      if (request.url.path.endsWith('/admin/location-validation-policy') &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'available': true,
            'schedule_calendar_available': true,
            'daily_gross_estimates_available': true,
            'organization_required': true,
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/admin/clock-in-photo-policy')) {
        expect(request.method, 'PATCH');
        expect(jsonDecode(request.body), {'required': true});
        return http.Response(
          jsonEncode({'available': true, 'organization_required': true}),
          200,
        );
      }
      if (request.url.path.endsWith('/admin/schedule/calendar')) {
        expect(request.method, 'GET');
        expect(request.url.queryParameters, {
          'from': '2026-12-01',
          'to': '2027-01-11',
          'location_id': '4',
        });
        return http.Response(jsonEncode({'events': []}), 200);
      }
      if (request.url.path.endsWith('/admin/schedule/day-offs')) {
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'employee_ids': [2, 5],
          'shift_date': '2026-12-24',
          'reason': 'Seasonal closure',
          'location_id': 4,
        });
        return http.Response(
          jsonEncode({'status': 'created', 'employees_affected': 2}),
          201,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    final api = AdminApi(
      baseUrl: 'https://api.example.test/api/',
      client: client,
    );
    await api.signIn(email: 'admin@example.test', password: 'password');

    final policy = await api.locationValidationPolicy();
    expect(policy['available'], isTrue);
    final photoPolicy = await api.updateClockInPhotoPolicy(isRequired: true);
    expect(photoPolicy['organization_required'], isTrue);
    final events = await api.scheduleCalendar(
      from: '2026-12-01',
      to: '2027-01-11',
      locationId: 4,
    );
    expect(events, isEmpty);
    final affected = await api.createCalendarDayOffs(
      employeeIds: [2, 5],
      shiftDate: '2026-12-24',
      reason: 'Seasonal closure',
      locationId: 4,
    );
    expect(affected, 2);
  });

  test('loads, classifies, and corrects employee breaks', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/admin/auth/login')) {
        return http.Response(
          jsonEncode({
            'token': 'admin-token',
            'user': {
              'id': 1,
              'email': 'admin@example.test',
              'role': 'admin',
              'locations': [],
            },
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/admin/shifts/25/breaks') &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'shift_id': 25,
            'break_tracking_complete': true,
            'breaks': [
              {
                'id': 6,
                'payment_classification': 'unclassified',
                'started_at_local_edit': '2026-12-01T12:00:00',
                'ended_at_local_edit': '2026-12-01T12:30:00',
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/admin/shifts/25/breaks/6')) {
        expect(request.method, 'PATCH');
        expect(jsonDecode(request.body), {
          'started_at': '2026-12-01T12:00:00',
          'ended_at': '2026-12-01T12:30:00',
          'payment_classification': 'unpaid',
          'reason': 'Confirmed unpaid break',
        });
        return http.Response(jsonEncode({'status': 'updated'}), 200);
      }
      if (request.url.path.endsWith('/admin/shifts/25/break-tracking')) {
        expect(request.method, 'PATCH');
        expect(jsonDecode(request.body), {
          'complete': true,
          'reason': 'Reviewed shift breaks',
        });
        return http.Response(
          jsonEncode({'shift_id': 25, 'break_tracking_complete': true}),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    final api = AdminApi(
      baseUrl: 'https://api.example.test/api/',
      client: client,
    );
    await api.signIn(email: 'admin@example.test', password: 'password');

    final review = await api.shiftBreaks(25);
    expect(review['break_tracking_complete'], isTrue);
    expect((review['breaks'] as List).single['id'], 6);
    await api.updateShiftBreak(
      shiftId: 25,
      breakId: 6,
      startedAt: '2026-12-01T12:00:00',
      endedAt: '2026-12-01T12:30:00',
      paymentClassification: 'unpaid',
      reason: 'Confirmed unpaid break',
    );
    await api.updateShiftBreakTracking(
      shiftId: 25,
      complete: true,
      reason: 'Reviewed shift breaks',
    );
  });

  test(
    'configures pay periods, reviews a run, and downloads its locked CSV',
    () async {
      final schedule = {
        'frequency': 'biweekly',
        'anchor_date': '2026-01-05',
        'pay_day_offset_days': 5,
      };
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/admin/auth/login')) {
          return http.Response(
            jsonEncode({
              'token': 'admin-token',
              'user': {
                'id': 1,
                'email': 'admin@example.test',
                'role': 'admin',
                'locations': [],
              },
            }),
            200,
          );
        }
        expect(request.headers['authorization'], 'Bearer admin-token');
        if (request.url.path.endsWith('/admin/pay-schedule') &&
            request.method == 'GET') {
          return http.Response(jsonEncode({'schedule': schedule}), 200);
        }
        if (request.url.path.endsWith('/admin/pay-schedule') &&
            request.method == 'PUT') {
          expect(jsonDecode(request.body), {
            ...schedule,
            'reason': 'Annual schedule review',
          });
          return http.Response(jsonEncode({'schedule': schedule}), 200);
        }
        if (request.url.path.endsWith('/admin/payroll/period')) {
          expect(request.url.queryParameters, {'on_date': '2026-01-18'});
          return http.Response(
            jsonEncode({
              'period': {
                'period_start': '2026-01-05',
                'period_end': '2026-01-18',
                'pay_date': '2026-01-23',
                'frequency': 'biweekly',
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/admin/payroll/runs') &&
            request.method == 'GET') {
          expect(request.url.queryParameters, {
            'from': '2026-01-05',
            'to': '2026-01-18',
          });
          return http.Response(
            jsonEncode({
              'runs': [
                {'id': 42, 'period_start': '2026-01-05'},
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/admin/payroll/runs') &&
            request.method == 'POST') {
          expect(jsonDecode(request.body), {'on_date': '2026-01-05'});
          return http.Response(
            jsonEncode({
              'run': {'id': 42, 'status': 'draft'},
              'lines': [],
            }),
            201,
          );
        }
        if (request.url.path.endsWith('/admin/payroll/runs/42')) {
          return http.Response(
            jsonEncode({
              'run': {'id': 42, 'status': 'draft'},
              'lines': [],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/admin/payroll/runs/42/refresh')) {
          expect(request.method, 'PATCH');
          return http.Response(
            jsonEncode({
              'run': {'id': 42, 'status': 'draft'},
              'lines': [],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/admin/payroll/runs/42/approve')) {
          expect(request.method, 'PATCH');
          expect(jsonDecode(request.body), {
            'accept_review_flags': true,
            'reason': 'Reviewed flagged shifts',
          });
          return http.Response(
            jsonEncode({
              'run': {'id': 42, 'status': 'approved'},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/admin/payroll/runs/42/lock')) {
          expect(request.method, 'PATCH');
          return http.Response(
            jsonEncode({
              'run': {'id': 42, 'status': 'locked'},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/admin/payroll/runs/42/export.csv')) {
          expect(request.method, 'GET');
          return http.Response.bytes(
            utf8.encode('\uFEFFemployee,total\r\n'),
            200,
          );
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });
      final api = AdminApi(
        baseUrl: 'https://api.example.test/api/',
        client: client,
      );
      await api.signIn(email: 'admin@example.test', password: 'password');

      expect((await api.payrollSchedule())?['frequency'], 'biweekly');
      await api.savePayrollSchedule({
        ...schedule,
        'reason': 'Annual schedule review',
      });
      expect(
        (await api.payrollPeriod('2026-01-18'))['period'],
        isA<Map<String, dynamic>>(),
      );
      expect(
        (await api.payrollRuns(
          from: '2026-01-05',
          to: '2026-01-18',
        )).single['id'],
        42,
      );
      expect((await api.createPayrollRun('2026-01-05'))['run']['id'], 42);
      expect((await api.payrollRun(42))['run']['status'], 'draft');
      expect((await api.refreshPayrollRun(42))['run']['status'], 'draft');
      await api.approvePayrollRun(
        42,
        acceptReviewFlags: true,
        reason: 'Reviewed flagged shifts',
      );
      await api.lockPayrollRun(42);
      expect(await api.exportPayrollRunCsv(42), '\uFEFFemployee,total\r\n');
    },
  );

  test('loads the detailed summary for an individual shift', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/admin/auth/login')) {
        return http.Response(
          jsonEncode({
            'token': 'admin-token',
            'user': {
              'id': 1,
              'email': 'admin@example.test',
              'role': 'admin',
              'locations': [],
            },
          }),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer admin-token');
      expect(request.method, 'GET');
      if (request.url.path.endsWith('/admin/shifts/25/photo')) {
        return http.Response.bytes([0xFF, 0xD8, 0xFF, 0xD9], 200);
      }
      expect(request.url.path.endsWith('/admin/shifts/25/summary'), isTrue);
      return http.Response(
        jsonEncode({
          'shift_id': 25,
          'elapsed_hours': 8.0,
          'payable_hours': 7.5,
          'gross_estimate_amount': 150.0,
          'gross_estimate_status': 'estimated',
          'segments': [],
        }),
        200,
      );
    });
    final api = AdminApi(
      baseUrl: 'https://api.example.test/api/',
      client: client,
    );
    await api.signIn(email: 'admin@example.test', password: 'password');

    final summary = await api.shiftSummary(25);
    expect(summary['elapsed_hours'], 8.0);
    expect(summary['payable_hours'], 7.5);
    expect(summary['gross_estimate_amount'], 150.0);
    expect(await api.shiftPhoto(25), [0xFF, 0xD8, 0xFF, 0xD9]);
  });
}
