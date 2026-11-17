import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/admin_api.dart';
import 'data/attendance_api.dart';
import 'features/admin/admin_screen.dart';
import 'features/employee/employee_portal_screen.dart';
import 'features/kiosk/kiosk_screen.dart';
import 'data/employee_api.dart';
import 'location/device_location_service.dart';

class ClockInClockOutApp extends StatelessWidget {
  const ClockInClockOutApp({super.key});

  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _appMode = String.fromEnvironment(
    'APP_MODE',
    defaultValue: 'kiosk',
  );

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
      supportedLocales: const [Locale('en'), Locale('es')],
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
        'admin' => AdminScreen(api: AdminApi(baseUrl: _apiBaseUrl)),
        'employee' => EmployeePortalScreen(
          api: EmployeeApi(baseUrl: _apiBaseUrl),
        ),
        _ => KioskScreen(
          api: AttendanceApi(baseUrl: _apiBaseUrl),
          locationService: DeviceLocationService(),
        ),
      },
    );
  }
}
