import 'dart:convert';

import 'package:clock_in_clock_out/data/attendance_api.dart';
import 'package:clock_in_clock_out/location/device_location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('posts PIN and location and parses a clock-in response', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(
        request.url,
        Uri.parse('https://api.example.test/api/v1/clock-events'),
      );
      expect(request.headers['content-type'], 'application/json');
      expect(jsonDecode(request.body), {
        'pin': '123456',
        'latitude': 43.65,
        'longitude': -79.38,
        'accuracy_m': 10.0,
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
    });

    final api = AttendanceApi(
      baseUrl: 'https://api.example.test/api/v1/',
      client: client,
    );
    final result = await api.clock(
      pin: '123456',
      location: const DeviceLocation(
        latitude: 43.65,
        longitude: -79.38,
        accuracyMeters: 10,
      ),
    );

    expect(result.action, 'clocked_in');
    expect(result.employeeName, 'Test Employee');
    expect(result.locationName, 'Main site');
    expect(result.recordedAt.isUtc, isFalse);
    expect(result.hoursWorked, isNull);
  });

  test('reports API error messages to the caller', () async {
    final api = AttendanceApi(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': 'outside_geofence',
            'message': 'You must be at the work location to record attendance.',
          }),
          403,
        ),
      ),
    );

    expect(
      () => api.clock(
        pin: '123456',
        location: const DeviceLocation(
          latitude: 43.65,
          longitude: -79.38,
          accuracyMeters: 10,
        ),
      ),
      throwsA(
        isA<ClockApiException>().having(
          (error) => error.message,
          'message',
          'You must be at the work location to record attendance.',
        ),
      ),
    );
  });

  test('does not repeat a clock event after a server failure', () async {
    var attempts = 0;
    final api = AttendanceApi(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((_) async {
        attempts++;
        return http.Response(
          jsonEncode({
            'error': 'temporary_unavailable',
            'message': 'Try again.',
          }),
          503,
        );
      }),
    );

    await expectLater(
      api.clock(
        pin: '123456',
        location: const DeviceLocation(
          latitude: 43.65,
          longitude: -79.38,
          accuracyMeters: 10,
        ),
      ),
      throwsA(
        isA<ClockApiException>().having(
          (error) => error.message,
          'message',
          contains('check your shift'),
        ),
      ),
    );

    expect(attempts, 1);
  });

  test('does not repeat a clock event when the response is lost', () async {
    var attempts = 0;
    final api = AttendanceApi(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((_) async {
        attempts++;
        throw http.ClientException('Response lost after commit');
      }),
    );

    await expectLater(
      api.clock(
        pin: '123456',
        location: const DeviceLocation(
          latitude: 43.65,
          longitude: -79.38,
          accuracyMeters: 10,
        ),
      ),
      throwsA(
        isA<ClockApiException>().having(
          (error) => error.message,
          'message',
          contains('check your shift'),
        ),
      ),
    );
    expect(attempts, 1);
  });
}
