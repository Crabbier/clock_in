import 'package:clock_in_clock_out/data/attendance_api.dart';
import 'package:clock_in_clock_out/features/kiosk/kiosk_screen.dart';
import 'package:clock_in_clock_out/location/device_location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnusedLocationService extends DeviceLocationService {}

void main() {
  testWidgets('kiosk confirms only after a six-digit code is entered', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KioskScreen(
          api: AttendanceApi(baseUrl: 'https://api.example.test/'),
          locationService: _UnusedLocationService(),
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
}
