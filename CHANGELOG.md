# Changelog

## Unreleased

- Retry read-only HTTP requests by default, but never automatically repeat
  attendance or other write requests without an idempotency guarantee.
- Warn kiosk users to verify their shift after an ambiguous attendance failure
  instead of encouraging an immediate retry.
- Let admins correct a location's suggested time zone and preserve custom
  time zones when editing locations.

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
