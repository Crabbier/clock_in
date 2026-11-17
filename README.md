# Clock In / Clock Out

Flutter attendance kiosk and web-first administration portal backed by a PHP 8
REST API and MySQL/MariaDB.

## What's implemented

- Flutter kiosk for Android, iOS, web, Windows, macOS, and Linux.
- Admin web portal for locations, employees, PIN resets, shift review, and
  reasoned shift corrections with an audit history.
- Email/password admin and manager accounts with role- and location-scoped API
  access. Sessions use expiring bearer tokens held in memory by the app.
- Multiple work locations with GPS geofences and `America/Toronto` as the
  location form's default time zone.
- Employees can clock only at assigned locations; the API selects a matching
  location from device GPS and requires clock-out at the same location.
- Bilingual Spanish/English employee portal for private shift history and
  vacation, sick-leave, or other time-off requests, including partial days.
- Managers review requests for assigned locations; decisions and employee
  withdrawals are stored in an audit history.
- Employee portal accounts are provisioned by admins with a one-time temporary
  password and a required password change at first sign-in.
- MySQL schema, upgrade migration, CLI account setup, PIN hashing, UTC records,
  request validation, and rate limiting.

Payroll calculations, payroll exports, and CRA remittances are not implemented.
This is not a complete payroll system.

## Flutter app

Install Flutter for the target platform, then from the repository root run the
kiosk:

```powershell
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=https://api.example.com/
```

Run the admin portal in development with:

```powershell
flutter run -d chrome `
  --dart-define=APP_MODE=admin `
  --dart-define=API_BASE_URL=https://api.example.com/
```

Run the employee portal in development with:

```powershell
flutter run -d chrome `
  --dart-define=APP_MODE=employee `
  --dart-define=API_BASE_URL=https://api.example.com/
```

For production, use the HTTPS address of the deployed API. If hosting the API
under a path such as `https://example.com/api/v1/`, use that full base URL
instead. The kiosk build appends `clock-events`; admin and employee portal
builds append their respective API paths.

The kiosk is the default app mode. Build a separate web artifact with
`--dart-define=APP_MODE=admin` for the administration portal. Admin sessions
are intentionally not saved in browser storage; refreshing the page requires
signing in again. Employee sessions are also held in memory and require
sign-in again after a page refresh.

## REST API and HostGator setup

The API is in [`api/`](./api/). HostGator needs PHP 8+ with PDO MySQL and a
MySQL/MariaDB database. The Flutter app talks to this API; it must not connect
directly to MySQL.

If you install the API under a URL subfolder instead of using a subdomain,
set `base_path` in `config.php` to the URL path that maps to the API's
`public/` directory, without a trailing slash. For example, if
`https://mysite.com/new_app/clock_in/api/public/health` reaches the API front
controller, set:

```php
'base_path' => '/new_app/clock_in/api/public',
```

Then use
`https://mysite.com/new_app/clock_in/api/public/` as the Flutter API base URL.
Keep `security.allowed_origin` separate: for a web app served anywhere on
`https://mysite.com`, set it to `https://mysite.com` (origin only, no path).

### Local setup

1. Create a local database, then import [`api/database/schema.sql`](./api/database/schema.sql).
2. Copy `api/config.example.php` to `api/config.php`. Fill in the database
   credentials and a company-approved web origin. Generate separate random
   values of at least 32 characters for `pin_pepper` and `rate_limit_key`.
   Locations and their geofences are managed in the admin portal, not in this
   configuration file.
3. From the `api` folder, start PHP's local server:

   ```powershell
   php -S 127.0.0.1:8080 -t public public/router.php
   ```

4. Create an initial administrator from the API directory. The password is read
   from standard input so it does not have to appear in shell history:

   ```powershell
   $securePassword = Read-Host "Admin password (12+ characters)" -AsSecureString
   $plainPassword = [System.Net.NetworkCredential]::new("", $securePassword).Password
   $plainPassword | php bin/create_admin.php admin@example.test admin
   Remove-Variable securePassword,plainPassword
   ```

5. To run the Flutter admin portal locally, set `allowed_origin` in
   `api/config.php` to `http://localhost:5000`, then run:

   ```powershell
   flutter run -d chrome --web-port 5000 `
     --dart-define=APP_MODE=admin `
     --dart-define=API_BASE_URL=http://localhost:8080/api/v1/ `
     --dart-define=ALLOW_HTTP=true
   ```

   HTTP is only accepted by the Flutter client when the explicit
   `ALLOW_HTTP=true` build define is used. Do not use that define for releases.
6. Sign in, create each work location by entering its address and selecting
   **Obtener coordenadas**. The portal looks up the location with OpenStreetMap
   and uses default geofence settings of a 500 m radius and 100 m maximum GPS
   accuracy. The time zone defaults to `America/Toronto`. Then add employees and
   assign them to one or more active locations. Employee PINs are shown once
   after creation.
7. From the employee list, create a portal account for a test employee. The
   generated temporary password is shown once; deliver it securely. On first
   sign-in the employee must set a personal password. The portal does not send
   email or offer self-service password recovery; an admin can issue a new
   temporary password.

### HostGator deployment

1. In HostGator cPanel, create a MySQL database and user, and grant that user
   access to the database.
2. **Back up the existing database.** For a brand-new database, import
   `api/database/schema.sql`. If upgrading the original single-location
   database, import `api/database/migrate_multi_location.sql` once. If that
   migration is already applied, do not run it again.
3. If you already have the multi-location database, import
   `api/database/migrate_employee_portal.sql` once. On a new database, these
   tables are already included in `schema.sql`; do not run the migration there.
4. Keep the existing API `config.php`, and add/update its top-level `base_path`
   to match the URL path that reaches `public/index.php`. For the current setup:

   ```php
   'base_path' => '/new_app/clock_in/api/public',
   ```

   Set `security.allowed_origin` to `https://mysite.com` (origin only, no path).
   `config.example.php` is a template; do not overwrite the real database
   credentials or secrets.
5. Upload the updated API files, including `src/employee.php`, `src/leave.php`,
   the updated `src/admin.php` and `public/index.php`, and
   `database/migrate_employee_portal.sql`.
6. Upload the **entire** `api` folder to a private directory such as
   `/home/CPANEL_USER/clock-api`, so the resulting layout is:

   ```text
   /home/CPANEL_USER/clock-api/
     config.php                 # Private: do not commit or put in public/
     config.example.php
     bin/create_admin.php
     bin/create_employee.php
     database/
       schema.sql
       migrate_multi_location.sql
       migrate_employee_portal.sql
     public/
       .htaccess
       index.php
       router.php
     src/
       admin.php
       bootstrap.php
       clock.php
       employee.php
       leave.php
   ```

   Ideally keep `config.php`, `src/`, `bin/`, and `database/` outside the public
   web root. If the API must remain under the existing site's public folder,
   upload the included `.htaccess` protection files at the API root and in
   `src/`, `bin/`, `database/`, and `tests/`. They deny direct browser access
   to configuration and private files while PHP can still include them.
   Confirm with HostGator that Apache honors these rules; do not expose private
   configuration or source files.
7. To create the first administrator, use HostGator SSH from the API directory.
   Enter the password without echoing or placing it in shell history:

   ```sh
   read -s -p "Admin password (12+ characters): " ADMIN_PASSWORD
   printf '\n'
   printf '%s' "$ADMIN_PASSWORD" | php bin/create_admin.php admin@yourcompany.ca admin
   unset ADMIN_PASSWORD
   ```

   To create a manager later, include the location IDs assigned to that manager:

   ```sh
   read -s -p "Manager password (12+ characters): " MANAGER_PASSWORD
   printf '\n'
   printf '%s' "$MANAGER_PASSWORD" | php bin/create_admin.php manager@yourcompany.ca manager 1,2
   unset MANAGER_PASSWORD
   ```

8. Enable HTTPS and verify
   `https://mysite.com/new_app/clock_in/api/public/health` returns
   `{"status":"ok"}`.
9. Build the admin portal for the current site path and upload the contents of
   `build/web/` to `/new_app/clock_in/admin/`:

   ```powershell
   flutter build web --release `
     --base-href /new_app/clock_in/admin/ `
     --dart-define=APP_MODE=admin `
     --dart-define=API_BASE_URL=https://mysite.com/new_app/clock_in/api/public/
   ```

   A web-server rewrite should serve Flutter's `index.html` for the admin app
   path.
10. Sign into the admin portal. Create locations first, then assign employees to
   their permitted active locations. The API matches device GPS to the nearest
   assigned geofence and requires clock-out at the same location.
11. From **Empleados → Acceso al portal**, set an email for each employee who
    needs self-service access. Share the one-time temporary password securely;
    employees create their personal password at first sign-in. Admins can reset
    access from the same menu.
12. Build the employee portal separately and upload the contents of
    `build/web/` to `/new_app/clock_in/employee/`:

    ```powershell
    flutter build web --release `
      --base-href /new_app/clock_in/employee/ `
      --dart-define=APP_MODE=employee `
      --dart-define=API_BASE_URL=https://mysite.com/new_app/clock_in/api/public/
    ```

    Each web build replaces `build/web/`; upload one build before starting the
    next one.
13. Existing employees from the earlier single-location schema have no location
   assignments. Assign them in the employee panel before they can clock in.
   Existing shifts have a `NULL` location; admins can review and close old open
   shifts using an audited shift correction. If **all** existing shifts belong
   to the same new location, an administrator may backfill the old rows after
   creating that location (replace `1` with its actual ID):

   ```sql
   UPDATE shifts SET location_id = 1 WHERE location_id IS NULL;
   UPDATE clock_events SET location_id = 1 WHERE location_id IS NULL;
   ```

   Do not run this backfill if historical shifts came from different locations.

## API

- `GET /health` — verifies that the API can connect to its database.
- `POST /clock-events` — checks the employee PIN and assigned location geofence,
  then records a clock-in or same-location clock-out.
- `POST /admin/auth/login`, `GET /admin/auth/me`,
  `POST /admin/auth/logout` — administer expiring bearer-token sessions.
- `GET/POST /admin/locations`, `PATCH /admin/locations/{id}` — manage locations
  (creation and editing are admin-only).
- `GET/POST /admin/employees`, `PATCH /admin/employees/{id}`,
  `POST /admin/employees/{id}/pin-reset` — manage employees, assignments, and
  one-time PIN generation.
- `GET /admin/shifts`, `PATCH /admin/shifts/{id}`,
  `GET /admin/shifts/{id}/adjustments` — review shifts and record auditable
  timestamp corrections with a required reason.
- `POST /admin/employees/{id}/portal-account` and
  `POST /admin/employees/{id}/portal-account/password-reset` — provision
  employee portal access and issue a one-time password (admin role only).
- `GET /admin/leave-requests` and
  `PATCH /admin/leave-requests/{id}/decision` — review and decide requests
  within the admin's permitted location scope.
- `POST /employee/auth/login`, `GET /employee/auth/me`,
  `POST /employee/auth/change-password`, `POST /employee/auth/logout` —
  employee portal authentication.
- `GET /employee/shifts`, `GET/POST /employee/leave-requests`, and
  `POST /employee/leave-requests/{id}/cancel` — employee-owned data and
  requests. A pending request may be withdrawn by its owner.

The request body for clock events is:

```json
{
  "pin": "six-digit-code",
  "latitude": 43.6532,
  "longitude": -79.3832,
  "accuracy_m": 12.5
}
```

For admin endpoints, send `Authorization: Bearer <token>` after signing in.
Admin tokens expire after eight hours. Passwords must contain at least 12
characters when creating administrator accounts. Managers are provisioned by
CLI and restricted to their assigned locations; admins can see all locations.

Employee portal accounts use a separate login from the kiosk PIN. Admins
provision accounts from the employee list; the API returns a random temporary
password once, requires it to be changed at first sign-in, and supports admin
password resets that revoke existing employee sessions. Password delivery and
account recovery are manual—no email service is configured. Employee and admin
tokens expire after eight hours and are not persisted by their Flutter clients.

Absence requests are tied to one assigned work location for manager approval.
They support full-day date ranges or a partial-day time range on a single date.
Overlapping pending or approved requests are rejected. The optional note is
limited to 500 characters; employees are told not to include medical details.
Approval, rejection, and employee withdrawal events are stored for audit.

The shift list returns at most 100 records by default. Optional query parameters
include `status=open|closed|all`, `location_id=<id>`, and `limit=1..200`.

Coordinates sent by a client are not cryptographic proof of physical presence;
GPS can be spoofed on a compromised device. For the shared company tablet,
deploy in managed/kiosk mode, keep it under company control, and consider
restricting the API to the company's fixed public network address before
relying on location checks for payroll records. Setting `trusted_network_ips`
to a non-empty list enforces that network restriction. An empty list disables
it. This API does not implement device attestation.

## Validation

```powershell
flutter analyze
flutter test
php api/tests/distance_test.php
php api/tests/location_match_test.php
php api/tests/admin_validation_test.php
php api/tests/leave_validation_test.php
```

Run PHP syntax checks on the API files with:

```powershell
Get-ChildItem api -Recurse -Filter *.php | ForEach-Object { php -l $_.FullName }
```
