import 'package:clock_in_clock_out/data/employee_api.dart';
import 'package:clock_in_clock_out/features/employee/employee_portal_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

void main() {
  testWidgets('employee portal has Spanish and English sign-in copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EmployeePortalScreen(
          api: EmployeeApi(
            baseUrl: 'https://api.example.test/',
            client: MockClient(
              (_) async => throw StateError('Unexpected API call'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Bienvenido de nuevo'), findsOneWidget);
    expect(find.text('Correo electrónico'), findsOneWidget);

    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
  });
}
