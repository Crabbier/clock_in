import 'dart:convert';

import 'package:clock_in_clock_out/data/attendance_api.dart';
import 'package:clock_in_clock_out/features/kiosk/kiosk_screen.dart';
import 'package:clock_in_clock_out/location/device_location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _UnusedLocationService extends DeviceLocationService {}

void main() {
  testWidgets('kiosk language picker changes the visible copy', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var locale = const Locale('en');
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: KioskScreen(
            api: AttendanceApi(baseUrl: 'https://api.example.test/'),
            locationService: _UnusedLocationService(),
            locale: locale,
            onLocaleChanged: (value) => setState(() => locale = value),
          ),
        ),
      ),
    );

    expect(find.text('Welcome to work.'), findsOneWidget);
    await tester.tap(find.text('FR'));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenue au travail.'), findsOneWidget);

    await tester.tap(find.text('ES'));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido al trabajo.'), findsOneWidget);
  });

  testWidgets('kiosk confirms only after a six-digit code is entered', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KioskScreen(
          api: AttendanceApi(baseUrl: 'https://api.example.test/'),
          locationService: _UnusedLocationService(),
          locale: const Locale('en'),
          onLocaleChanged: (_) {},
        ),
      ),
    );

    final confirmButton = find.byType(FilledButton);
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

    for (final digit in ['1', '2', '3', '4', '5']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

    await tester.tap(find.text('6'));
    await tester.pump();
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNotNull);
    expect(find.text('123456'), findsNothing);
  });

  testWidgets('kiosk records attendance without requesting GPS when optional', (
    tester,
  ) async {
    final api = AttendanceApi(
      baseUrl: 'https://api.example.test/',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/clock-context')) {
          expect(jsonDecode(request.body), {'pin': '123456'});
          return http.Response(
            jsonEncode({
              'employee_name': 'Test Employee',
              'open_shift_location_id': null,
              'locations': [
                {
                  'id': 8,
                  'name': 'Main site',
                  'location_verification_required': false,
                },
              ],
            }),
            200,
          );
        }
        expect(request.url.path.endsWith('/clock-events'), isTrue);
        expect(jsonDecode(request.body), {
          'pin': '123456',
          'action': 'clock_in',
          'location_id': 8,
        });
        return http.Response(
          jsonEncode({
            'action': 'clocked_in',
            'employee_name': 'Test Employee',
            'location_name': 'Main site',
            'recorded_at': '2026-11-14T20:00:00Z',
            'hours_worked': null,
          }),
          201,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: KioskScreen(
          api: api,
          locationService: _UnusedLocationService(),
          locale: const Locale('en'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    for (final digit in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      find.textContaining('Clock-in recorded for Test Employee'),
      findsOneWidget,
    );
  });

  testWidgets('kiosk starts a break without requesting GPS', (tester) async {
    final api = AttendanceApi(
      baseUrl: 'https://api.example.test/',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/clock-context')) {
          return http.Response(
            jsonEncode({
              'employee_name': 'Test Employee',
              'open_shift_location_id': 8,
              'shift_status': 'working',
              'locations': [
                {
                  'id': 8,
                  'name': 'Main site',
                  'location_verification_required': true,
                },
              ],
            }),
            200,
          );
        }
        expect(jsonDecode(request.body), {
          'pin': '123456',
          'action': 'break_start',
        });
        return http.Response(
          jsonEncode({
            'action': 'break_started',
            'employee_name': 'Test Employee',
            'location_name': 'Main site',
            'recorded_at': '2026-11-14T20:00:00Z',
            'hours_worked': null,
          }),
          201,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: KioskScreen(
          api: api,
          locationService: _UnusedLocationService(),
          locale: const Locale('en'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    for (final digit in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Start break'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(
      find.textContaining('Break started for Test Employee'),
      findsOneWidget,
    );
  });

  testWidgets('kiosk records an unconfirmed break review before clock-out', (
    tester,
  ) async {
    final api = AttendanceApi(
      baseUrl: 'https://api.example.test/',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/clock-context')) {
          return http.Response(
            jsonEncode({
              'employee_name': 'Test Employee',
              'open_shift_location_id': 8,
              'shift_status': 'working',
              'locations': [
                {
                  'id': 8,
                  'name': 'Main site',
                  'location_verification_required': false,
                },
              ],
            }),
            200,
          );
        }
        expect(jsonDecode(request.body), {
          'pin': '123456',
          'action': 'clock_out',
          'breaks_complete': false,
          'location_id': 8,
        });
        return http.Response(
          jsonEncode({
            'action': 'clocked_out',
            'employee_name': 'Test Employee',
            'location_name': 'Main site',
            'recorded_at': '2026-11-14T20:00:00Z',
            'hours_worked': null,
          }),
          201,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: KioskScreen(
          api: api,
          locationService: _UnusedLocationService(),
          locale: const Locale('en'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    for (final digit in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Clock out'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Needs manager review'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(
      find.textContaining('Clock-out recorded for Test Employee'),
      findsOneWidget,
    );
  });
}
