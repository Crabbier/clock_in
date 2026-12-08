import 'dart:convert';

import 'package:clock_in_clock_out/data/admin_api.dart';
import 'package:clock_in_clock_out/features/admin/admin_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('admin calendar shows worked hours and creates a bulk day off', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var bulkDayOffCreated = false;
    var breakClassified = false;
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/admin/auth/login')) {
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
      if (path.endsWith('/admin/locations')) {
        return http.Response(
          jsonEncode({
            'locations': [
              {
                'id': 4,
                'name': 'Main site',
                'address': '1 Main Street',
                'latitude': 43.6,
                'longitude': -79.3,
                'radius_meters': 150,
                'max_accuracy_meters': 50,
                'location_verification_required': null,
                'timezone': 'America/Toronto',
                'jurisdiction': 'ON',
                'quebec_easter_holiday': 'good_friday',
                'is_active': true,
              },
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/admin/employees')) {
        return http.Response(
          jsonEncode({
            'employees': [
              {
                'id': 7,
                'full_name': 'Alex Doe',
                'is_active': true,
                'has_open_shift': false,
                'has_portal_account': false,
                'locations': [
                  {'id': 4, 'name': 'Main site'},
                ],
              },
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/admin/shifts')) {
        return http.Response(jsonEncode({'shifts': []}), 200);
      }
      if (path.endsWith('/admin/leave-requests')) {
        return http.Response(jsonEncode({'leave_requests': []}), 200);
      }
      if (path.endsWith('/admin/location-validation-policy')) {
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
      if (path.endsWith('/admin/schedule/calendar')) {
        final from = DateTime.parse(request.url.queryParameters['from']!);
        final eventDate = from.add(const Duration(days: 7));
        return http.Response(
          jsonEncode({
            'events': [
              {
                'type': 'actual',
                'id': 25,
                'date':
                    '${eventDate.year.toString().padLeft(4, '0')}-'
                    '${eventDate.month.toString().padLeft(2, '0')}-'
                    '${eventDate.day.toString().padLeft(2, '0')}',
                'employee_id': 7,
                'employee_name': 'Alex Doe',
                'location_id': 4,
                'location_name': 'Main site',
                'start_time': '09:00',
                'end_time': '17:00',
                'hours': 8.0,
                'status': 'worked',
                'break_tracking_complete': true,
                'unclassified_break_count': 1,
                'unpaid_break_minutes': 0,
                'payable_hours': null,
                'gross_estimate_amount': null,
                'gross_estimate_status': 'requires_review',
                'gross_estimate_reason':
                    'Classify each break as paid or unpaid.',
              },
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/admin/shifts/25/breaks') && request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'shift_id': 25,
            'break_tracking_complete': true,
            'breaks': [
              {
                'id': 6,
                'started_at_local_edit': '2026-12-01T12:00:00',
                'ended_at_local_edit': '2026-12-01T12:30:00',
                'payment_classification': 'unclassified',
                'classification_note': null,
              },
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/admin/shifts/25/breaks/6')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['payment_classification'], 'unpaid');
        expect(body['reason'], 'Confirmed unpaid break');
        breakClassified = true;
        return http.Response(jsonEncode({'status': 'updated'}), 200);
      }
      if (path.endsWith('/admin/schedule/day-offs')) {
        bulkDayOffCreated = true;
        expect(request.method, 'POST');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['employee_ids'], [7]);
        expect(body['shift_date'], isA<String>());
        expect(body['reason'], 'Seasonal closure');
        expect(body['location_id'], isNull);
        return http.Response(
          jsonEncode({'status': 'created', 'employees_affected': 1}),
          201,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final api = AdminApi(
      baseUrl: 'https://api.example.test/api/',
      client: client,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AdminScreen(
          api: api,
          locale: const Locale('en'),
          onLocaleChanged: (_) {},
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).at(0), 'admin@example.test');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    final eventDate = DateTime.now();
    final gridStart = DateTime(eventDate.year, eventDate.month).subtract(
      Duration(days: DateTime(eventDate.year, eventDate.month).weekday - 1),
    );
    final workedDate = gridStart.add(const Duration(days: 7));
    await tester.tap(find.text('${workedDate.day}').first);
    await tester.pumpAndSettle();

    expect(find.text('Alex Doe · Worked'), findsOneWidget);
    expect(find.textContaining('8.00 h'), findsOneWidget);
    await tester.tap(find.byTooltip('Review breaks'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Review breaks · Alex Doe'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit break'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unclassified').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unpaid').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Reason',
      ),
      'Confirmed unpaid break',
    );
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();

    expect(breakClassified, isTrue);
    await tester.tap(find.text('Assign day off'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Reason',
      ),
      'Seasonal closure',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(bulkDayOffCreated, isTrue);
    expect(find.text('Calendar updated.'), findsOneWidget);
  });
}
