import 'package:clock_in_clock_out/data/admin_api.dart';
import 'package:clock_in_clock_out/features/admin/admin_screen.dart';
import 'package:clock_in_clock_out/l10n/ui_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

void main() {
  test('Locations and Shifts admin copy is translated', () {
    expect(
      translateUiText(
        'El GPS identifica la sucursal; cada empleado solo puede fichar en las asignadas.',
        const Locale('en'),
      ),
      'GPS identifies the location; employees can only clock in at assigned locations.',
    );
    expect(
      translateUiText('Registro de turnos', const Locale('fr')),
      'Registre des quarts',
    );
    expect(
      translateUiText(
        'Las horas se muestran en la zona horaria de cada sucursal.',
        const Locale('en'),
      ),
      'Times are shown in each location’s time zone.',
    );
  });

  testWidgets('admin login changes between English, French and Spanish', (
    tester,
  ) async {
    var locale = const Locale('en');
    final api = AdminApi(
      baseUrl: 'https://api.example.test/',
      client: MockClient((_) async => throw StateError('Unexpected API call')),
    );

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: AdminScreen(
            api: api,
            locale: locale,
            onLocaleChanged: (value) => setState(() => locale = value),
          ),
        ),
      ),
    );

    expect(find.text('Sign in with your work account.'), findsOneWidget);
    await tester.tap(find.text('FR'));
    await tester.pumpAndSettle();
    expect(
      find.text('Connectez-vous avec votre compte professionnel.'),
      findsOneWidget,
    );

    await tester.tap(find.text('ES'));
    await tester.pumpAndSettle();
    expect(
      find.text('Inicia sesión con tu cuenta de trabajo.'),
      findsOneWidget,
    );
  });
}
