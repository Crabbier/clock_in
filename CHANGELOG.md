# Changelog

## 2026-12-08

- Added plan-controlled GPS location verification with organization, branch,
  and employee-level settings. The kiosk can proceed without GPS when the
  effective policy makes location verification optional.
- Added developer-console management for organizations, subscriptions, plan
  limits, and feature entitlements, with separate developer authentication and
  scoped admin/manager access.
- Added employee self-service calendars, shift history, and leave requests,
  with administrator or location-scoped manager review.
- Added address geocoding for branch setup and province-based jurisdiction and
  time-zone suggestions while preserving administrator corrections.
- Added a shared brand palette, logo assets, and responsive navigation for the
  admin, developer, employee, and kiosk experiences.
- Added employee compensation and recurring weekly schedules, special shifts,
  historical payroll reference data, and employee-facing schedule and
  attendance calendars.
- Added an administrator monthly calendar with audited special-shift
  assignments, bulk employee days off, organization- or branch-wide closures,
  and daily attendance and gross-estimate details. These exceptions can be
  reversed without deleting recurring schedules or attendance history.
- Added kiosk break start/end events and administrator review, paid/unpaid
  classification, corrections, and audit history. Gross estimates are withheld
  when break tracking is incomplete or a break remains unclassified.
- Added preliminary daily gross estimates based on effective compensation and
  payable hours. Annual-salary shift details are identified as hourly-equivalent
  labor-cost estimates and require review.
- Added weekly, biweekly, semimonthly, and monthly pay periods, with configured
  payday offsets. Administrators can create and refresh payroll snapshots,
  review exceptions, approve and lock a period, and export a locked run as an
  Excel-compatible CSV. The export includes shift and employee totals and is
  protected against spreadsheet formula injection.
- Added the `payroll_export` plan entitlement and require it together with
  `daily_gross_estimates` for payroll-period review and export.
- Added database migrations for schedule calendars, break tracking, and payroll
  periods, expanded the schema checker, and documented the required migration
  order and payroll API.
- Added regression tests for schedule exceptions, break policies, pay-period
  boundaries, payroll API requests, snapshot staleness, and CSV safety.
- Retry read-only HTTP requests by default, but never automatically repeat
  attendance or other write requests without an idempotency guarantee.
- Warn kiosk users to verify their shift after an ambiguous attendance failure
  instead of encouraging an immediate retry.
- Let admins correct a location's suggested time zone and preserve custom
  time zones when editing locations.
- Expanded the admin shifts view with recent-shift totals and expandable
  employee shift summaries covering local clock times, location/time zone,
  GPS validation, elapsed and payable hours, effective rate, breaks, and
  estimated gross base pay. Multi-day shifts show daily detail; statutory
  holiday estimates remain separate and review flags are explicit. Pay details
  remain limited to admins on plans with the gross-estimate feature.
- Added `GET /admin/shifts/{id}/summary` and tests for summary aggregation,
  incomplete break data, role-based pay visibility, and the admin shift view.
- Shortened the clock-in confirmation to 2.6 seconds, removed the location
  from its message, and added an animated check mark in the kiosk welcome panel.
- Added optional clock-in photo capture with employee accept/cancel, organization
  and location policies, and the `clock_in_photos` Developer plan feature.
  Photos are stored outside the public web root, visible to admins and assigned
  location managers, access-audited, and removed after 30 days by a CLI purge
  job.

### Files added

- Brand assets: `assets/brand/arpeggio-lockup-navy.png`,
  `assets/brand/arpeggio-lockup-white.png`,
  `assets/brand/arpeggio-mark-navy.png`,
  `assets/brand/arpeggio-mark-white.png`.
- API commands and migrations: `api/bin/check_schema.php`,
  `api/bin/create_developer.php`,
  `api/bin/purge_clock_in_photos.php`,
  `api/database/migrate_break_tracking.sql`,
  `api/database/migrate_clock_in_photos.sql`,
  `api/database/migrate_developer_console.sql`,
  `api/database/migrate_employee_scheduling.sql`,
  `api/database/migrate_multi_tenant.sql`,
  `api/database/migrate_payroll_periods.sql`,
  `api/database/migrate_schedule_calendar.sql`.
- Private API storage protection: `api/private/.htaccess`.
- API modules: `api/src/developer.php`, `api/src/holidays.php`,
  `api/src/payroll.php`, `api/src/schedule_admin.php`,
  `api/src/scheduling.php`.
- API tests: `api/tests/clock_policy_test.php`,
  `api/tests/developer_validation_test.php`, `api/tests/holidays_test.php`,
  `api/tests/payroll_validation_test.php`,
  `api/tests/scheduling_validation_test.php`.
- Flutter modules: `lib/data/api_retry.dart`,
  `lib/data/developer_api.dart`, `lib/data/payroll_file_download.dart`,
  `lib/data/payroll_file_download_stub.dart`,
  `lib/data/payroll_file_download_web.dart`,
  `lib/features/developer/developer_screen.dart`,
  `lib/l10n/language_picker.dart`, `lib/l10n/ui_text.dart`,
  `lib/location/kiosk_camera_service.dart`,
  `lib/theme/app_palette.dart`, `lib/widgets/app_logo.dart`,
  `lib/widgets/app_navigation_rail.dart`.
- Flutter tests: `test/admin_calendar_test.dart`,
  `test/admin_localization_test.dart`, `test/api_retry_test.dart`,
  `test/admin_shifts_test.dart`, `test/app_navigation_rail_test.dart`,
  `test/developer_api_test.dart`,
  `test/developer_screen_test.dart`.
- Supporting documentation: `docs/session-auth-handoff.md`.

### Files modified

- Documentation and package configuration: `CHANGELOG.md`, `README.md`,
  `api.zip`, `pubspec.yaml`.
- API setup, schema, and routing: `api/bin/create_admin.php`,
  `api/bin/create_employee.php`, `api/bin/check_schema.php`,
  `api/config.example.php`, `api/database/schema.sql`,
  `api/public/index.php`.
- API modules and tests: `api/src/admin.php`, `api/src/bootstrap.php`,
  `api/src/clock.php`, `api/src/developer.php`, `api/src/employee.php`,
  `api/src/leave.php`, `api/src/schedule_admin.php`,
  `api/tests/admin_validation_test.php`,
  `api/tests/clock_policy_test.php`,
  `api/tests/developer_validation_test.php`.
- Flutter application and data clients: `lib/app.dart`,
  `lib/data/admin_api.dart`, `lib/data/attendance_api.dart`,
  `lib/data/employee_api.dart`, `lib/location/address_geocoding_service.dart`.
- Flutter interfaces: `lib/features/admin/admin_screen.dart`,
  `lib/features/developer/developer_screen.dart`,
  `lib/features/employee/employee_portal_screen.dart`,
  `lib/features/kiosk/kiosk_screen.dart`.
- Navigation and dependencies: `pubspec.yaml`.
- Shift-summary API and documentation: `api/src/schedule_admin.php`,
  `README.md`.
- Flutter tests: `test/admin_api_test.dart`,
  `test/attendance_api_test.dart`, `test/employee_api_test.dart`,
  `test/employee_portal_test.dart`,
  `test/location/address_geocoding_service_test.dart`,
  `api/tests/scheduling_validation_test.php`,
  `test/widget_test.dart`.
- Camera platform configuration: `android/app/src/main/AndroidManifest.xml`,
  `ios/Runner/Info.plist`, `macos/Runner/Info.plist`,
  `macos/Runner/DebugProfile.entitlements`,
  `macos/Runner/Release.entitlements`.
- Shift-summary localization updates: `lib/l10n/ui_text.dart`.

## 2026-12-03

- Fixed the organization lock helper in `api/src/admin.php` so it is available
  to location, employee, and plan-capacity operations.
- Fixed employee authorization queries that referenced the outer
  `e.organization_id` alias from an invalid nested `JOIN ON` clause.
- Added `api/bin/check_schema.php` to verify required migration tables and
  columns from the deployed database.
- Documented the deployed-database migration verification command.
- Added shared Flutter HTTP retry handling in `lib/data/api_retry.dart`.
- Applied retry handling to kiosk attendance, admin, employee, developer, and
  address-geocoding API calls. Retries occur once for timeouts, network
  failures, HTTP 408, HTTP 429, and HTTP 5xx responses.
- Added retry and transient clock-event regression tests.

## 2026-12-04

- Updated the admin location editor to use separate address, city, province,
  country, and postal-code fields.
- Added automatic geocoding after the location address fields stop changing.
- Added province-based Canadian jurisdiction and time-zone inference.
- Kept the time zone in the location editor as an automatically calculated,
  read-only value.
