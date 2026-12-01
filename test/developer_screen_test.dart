import 'package:clock_in_clock_out/data/developer_api.dart';
import 'package:clock_in_clock_out/features/developer/developer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('developer console presents a separate internal sign-in', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DeveloperScreen(
          api: DeveloperApi(baseUrl: 'https://example.test/api/'),
          locale: const Locale('en'),
          onLocaleChanged: (_) {},
        ),
      ),
    );

    expect(find.text('Developer console'), findsOneWidget);
    expect(find.text('Internal access only'), findsOneWidget);
    expect(
      find.text(
        'Sign in with a developer account. Customer accounts cannot access this console.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Owner invitation screen requests the Owner-selected password', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OwnerInvitationScreen(
          api: DeveloperApi(baseUrl: 'https://example.test/api/'),
          token: 'one-time-invite-token',
          locale: const Locale('en'),
          onLocaleChanged: (_) {},
        ),
      ),
    );

    expect(find.text('Set up your Owner account'), findsOneWidget);
    expect(find.text('New password'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
    expect(find.text('Accept invitation'), findsOneWidget);
  });
}
