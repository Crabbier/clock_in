import 'dart:convert';

import 'package:clock_in_clock_out/data/admin_api.dart';
import 'package:clock_in_clock_out/features/admin/admin_screen.dart';
import 'package:clock_in_clock_out/widgets/app_navigation_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('shift details show hours, break classification, and gross pay', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var summaryRequested = false;
    final api = AdminApi(
      baseUrl: 'https://api.example.test/api/',
      client: MockClient((request) async {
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
          return http.Response(jsonEncode({'locations': []}), 200);
        }
        if (path.endsWith('/admin/employees')) {
          return http.Response(
            jsonEncode({
              'employees': [
                {
                  'id': 7,
                  'full_name': 'Alex Doe',
                  'is_active': true,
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
          expect(request.url.queryParameters['limit'], '100');
          return http.Response(
            jsonEncode({
              'shifts': [
                {
                  'id': 25,
                  'employee_id': 7,
                  'employee_name': 'Alex Doe',
                  'location_id': 4,
                  'location_name': 'Main site',
                  'timezone': 'America/Toronto',
                  'clocked_in_at_utc': '2026-12-01T14:00:00Z',
                  'clocked_out_at_utc': '2026-12-01T22:00:00Z',
                  'clocked_in_at_local': '2026-12-01 09:00 EST',
                  'clocked_out_at_local': '2026-12-01 17:00 EST',
                  'hours_worked': 8.0,
                  'clock_in_accuracy_meters': 12.0,
                  'clock_in_distance_meters': 45.0,
                  'clock_out_accuracy_meters': 15.0,
                  'clock_out_distance_meters': 38.0,
                  'clock_in_validation_method': 'geofence',
                  'clock_out_validation_method': 'geofence',
                },
              ],
            }),
            200,
          );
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
              'payroll_export_available': true,
              'organization_required': true,
            }),
            200,
          );
        }
        if (path.endsWith('/admin/shifts/25/summary')) {
          summaryRequested = true;
          return http.Response(
            jsonEncode({
              'shift_id': 25,
              'timezone': 'America/Toronto',
              'elapsed_hours': 8.0,
              'break_tracking_complete': true,
              'unclassified_break_count': 0,
              'unpaid_break_minutes': 30.0,
              'payable_hours': 7.5,
              'gross_estimate_amount': 150.0,
              'gross_estimate_status': 'estimated',
              'effective_hourly_rate': 20.0,
              'rate_varies': false,
              'compensation_type': 'hourly',
              'gross_estimate_reasons': [],
              'breaks': [
                {
                  'work_date': '2026-12-01',
                  'segment_start_time': '12:00',
                  'segment_end_time': '12:30',
                  'payment_classification': 'unpaid',
                  'minutes': 30.0,
                },
              ],
              'segments': [
                {
                  'work_date': '2026-12-01',
                  'start_time': '09:00',
                  'end_time': '17:00',
                  'elapsed_hours': 8.0,
                  'payable_hours': 7.5,
                  'unpaid_break_minutes': 30.0,
                  'breaks': [],
                  'compensation_type': 'hourly',
                  'effective_hourly_rate': 20.0,
                  'gross_estimate_amount': 150.0,
                  'gross_estimate_status': 'estimated',
                  'gross_estimate_reason': null,
                  'gross_estimate_note': null,
                  'gross_estimate_scope': 'hourly_base_wages',
                  'holiday_name': null,
                  'holiday_work_pay': null,
                },
              ],
            }),
            200,
          );
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      }),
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

    await tester.tap(find.text('Shifts').first);
    await tester.pumpAndSettle();
    expect(find.text('Recent shifts'), findsOneWidget);
    expect(find.text('Alex Doe'), findsOneWidget);
    await tester.tap(find.text('Alex Doe'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ExpansionTile).last);
    await tester.pumpAndSettle();

    expect(summaryRequested, isTrue);
    expect(find.text('CAD 150.00'), findsWidgets);
    expect(find.text('7.50 h'), findsOneWidget);
    expect(find.textContaining('12:00–12:30'), findsOneWidget);
    expect(find.textContaining('Unpaid'), findsWidgets);
    expect(find.text('Estimated'), findsOneWidget);
    expect(find.textContaining('Accuracy: 12 m'), findsOneWidget);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('mobile-preview'),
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
    final mobileShiftsNavigation = find.descendant(
      of: find.byType(AppBottomNavigationBar),
      matching: find.text('Shifts'),
    );
    await tester.ensureVisible(mobileShiftsNavigation);
    await tester.tap(mobileShiftsNavigation);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Alex Doe'));
    await tester.tap(find.text('Alex Doe'));
    await tester.pumpAndSettle();
    final mobileShiftTile = find.byType(ExpansionTile).last;
    await tester.scrollUntilVisible(
      mobileShiftTile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(mobileShiftTile);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('CAD 150.00'), findsWidgets);
  });
}
