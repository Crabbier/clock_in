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
import 'theme/app_palette.dart';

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
    const seedColor = AppPalette.tealDeep;
    const surfaceColor = AppPalette.canvas;
    final textTheme = Typography.material2021().black
        .apply(
          fontFamily: 'Manrope',
          bodyColor: AppPalette.text,
          displayColor: AppPalette.text,
        )
        .copyWith(
          headlineSmall: const TextStyle(
            fontSize: 24,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
          titleLarge: const TextStyle(
            fontSize: 19,
            height: 1.3,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
          titleMedium: const TextStyle(
            fontSize: 15,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: const TextStyle(fontSize: 15, height: 1.5),
          bodyMedium: const TextStyle(fontSize: 13, height: 1.45),
          bodySmall: const TextStyle(fontSize: 12, height: 1.4),
          labelLarge: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          labelMedium: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        );
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: seedColor,
          surface: surfaceColor,
        ).copyWith(
          primary: AppPalette.tealDeep,
          onPrimary: Colors.white,
          secondary: AppPalette.teal,
          onSecondary: AppPalette.tealInk,
          primaryContainer: AppPalette.tealSoft,
          onPrimaryContainer: AppPalette.tealDeep,
        );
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
        colorScheme: colorScheme,
        scaffoldBackgroundColor: surfaceColor,
        fontFamily: 'Manrope',
        textTheme: textTheme,
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppPalette.border),
          ),
        ),
        navigationRailTheme: NavigationRailThemeData(
          backgroundColor: AppPalette.navy,
          indicatorColor: AppPalette.teal,
          selectedIconTheme: const IconThemeData(color: AppPalette.tealInk),
          unselectedIconTheme: const IconThemeData(color: AppPalette.navMuted),
          selectedLabelTextStyle: const TextStyle(
            color: AppPalette.tealInk,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelTextStyle: const TextStyle(color: AppPalette.navMuted),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: AppPalette.navy,
          indicatorColor: AppPalette.teal,
          iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? AppPalette.tealInk : AppPalette.navMuted,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              color: selected ? AppPalette.tealInk : AppPalette.navMuted,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            );
          }),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppPalette.text,
          surfaceTintColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: const BorderSide(color: AppPalette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: AppPalette.tealDeep, width: 1.5),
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
