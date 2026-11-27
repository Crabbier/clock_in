import 'dart:convert';

import 'package:clock_in_clock_out/data/employee_api.dart';
import 'package:clock_in_clock_out/features/employee/employee_portal_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'employee portal defaults to English and supports French and Spanish',
    (tester) async {
      var locale = const Locale('en');
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: EmployeePortalScreen(
              api: EmployeeApi(
                baseUrl: 'https://api.example.test/',
                client: MockClient(
                  (_) async => throw StateError('Unexpected API call'),
                ),
              ),
              onLocaleChanged: (value) => setState(() => locale = value),
            ),
          ),
        ),
      );

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Email address'), findsOneWidget);

      await tester.tap(find.text('FR'));
      await tester.pumpAndSettle();

      expect(find.text('Bon retour'), findsOneWidget);
      expect(find.text('Adresse courriel'), findsOneWidget);

      await tester.tap(find.text('ES'));
      await tester.pumpAndSettle();
      expect(find.text('Bienvenido de nuevo'), findsOneWidget);
      expect(find.text('Correo electrónico'), findsOneWidget);
    },
  );

  testWidgets('employee calendar shows a holiday from the API', (tester) async {
    final today = DateTime.now();
    final todayKey =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    var calendarWasRequested = false;
    final api = EmployeeApi(
      baseUrl: 'https://api.example.test/',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/employee/auth/login')) {
          return http.Response(
            jsonEncode({
              'token': 'employee-token',
              'user': {
                'id': 42,
                'full_name': 'Alex Employee',
                'email': 'alex@example.test',
                'must_change_password': false,
                'locations': [],
                'compensation': null,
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
        if (request.url.path.endsWith('/employee/calendar')) {
          calendarWasRequested = true;
          return http.Response(
            jsonEncode({
              'from': todayKey,
              'to': todayKey,
              'events': [
                {
                  'type': 'holiday',
                  'date': todayKey,
                  'location_id': 3,
                  'location_name': 'Main site',
                  'jurisdiction': 'ON',
                  'name': 'Christmas Day',
                  'requires_review': false,
                },
              ],
              'compensation': null,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: EmployeePortalScreen(api: api, onLocaleChanged: (_) {}),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Email address'),
      'alex@example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'temporary-password',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar').last);
    await tester.pumpAndSettle();

    expect(calendarWasRequested, isTrue);
    expect(find.text('My calendar'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Christmas Day'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Christmas Day'),
      findsOneWidget,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data)
          .join(' | '),
    );
  });
}
