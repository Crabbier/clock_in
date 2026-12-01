import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/admin_api.dart';
import 'data/attendance_api.dart';
import 'features/admin/admin_screen.dart';
import 'features/employee/employee_portal_screen.dart';
import 'features/kiosk/kiosk_screen.dart';
import 'data/employee_api.dart';
import 'data/developer_api.dart';
import 'location/device_location_service.dart';
import 'features/developer/developer_screen.dart';

class ClockInClockOutApp extends StatefulWidget {
  const ClockInClockOutApp({super.key});

  @override
  State<ClockInClockOutApp> createState() => _ClockInClockOutAppState();
}

class _ClockInClockOutAppState extends State<ClockInClockOutApp> {
  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _appMode = String.fromEnvironment(
    'APP_MODE',
    defaultValue: 'kiosk',
  );
  Locale _locale = const Locale('en');

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF176B58);
    return MaterialApp(
      title: 'Clock In / Clock Out',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      locale: _locale,
      supportedLocales: const [Locale('en'), Locale('fr'), Locale('es')],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          surface: const Color(0xFFF6F8F7),
        ),
        scaffoldBackgroundColor: const Color(0xFFF6F8F7),
        fontFamily: 'Arial',
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFFFAFCFB),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: Color(0xFFDCE6E1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: seedColor, width: 1.5),
          ),
        ),
      ),
      home: switch (_appMode) {
        'admin' =>
          _ownerInvitationToken == null
              ? AdminScreen(
                  api: AdminApi(baseUrl: _apiBaseUrl),
                  locale: _locale,
                  onLocaleChanged: _setLocale,
                )
              : OwnerInvitationScreen(
                  api: DeveloperApi(baseUrl: _apiBaseUrl),
                  token: _ownerInvitationToken!,
                  locale: _locale,
                  onLocaleChanged: _setLocale,
                ),
        'developer' => DeveloperScreen(
          api: DeveloperApi(baseUrl: _apiBaseUrl),
          locale: _locale,
          onLocaleChanged: _setLocale,
        ),
        'employee' => EmployeePortalScreen(
          api: EmployeeApi(baseUrl: _apiBaseUrl),
          onLocaleChanged: _setLocale,
        ),
        _ => KioskScreen(
          api: AttendanceApi(baseUrl: _apiBaseUrl),
          locationService: DeviceLocationService(),
          locale: _locale,
          onLocaleChanged: _setLocale,
        ),
      },
    );
  }

  String? get _ownerInvitationToken {
    final token = Uri.base.queryParameters['owner_invite'];
    return token == null || token.isEmpty ? null : token;
  }

  void _setLocale(Locale locale) {
    if (!const ['en', 'fr', 'es'].contains(locale.languageCode)) return;
    setState(() => _locale = Locale(locale.languageCode));
  }
}
