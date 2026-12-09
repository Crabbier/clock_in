# Clock In / Clock Out

Flutter attendance kiosk and web-first administration portal backed by a PHP 8
REST API and MySQL/MariaDB.

## What's implemented

- Flutter kiosk for Android, iOS, web, Windows, macOS, and Linux.
- Admin web portal for locations, employees, PIN resets, shift review, and
  reasoned shift corrections with an audit history.
- Email/password admin and manager accounts with role- and location-scoped API
  access. Sessions use expiring bearer tokens held in memory by the app.
- Database foundations for organization-scoped data, a seeded Starter/Team
  plan catalog, developer-managed entitlements for GPS validation, the admin
  schedule calendar, and daily gross estimates, limits for active locations
  and employees, and the per-manager/location permission matrix.
- Multiple work locations with optional GPS geofence enforcement, configurable
  by plan, organization, location, and employee, plus a province-based
  suggested time zone that can be corrected for local exceptions.
- Employees can clock only at assigned locations. When GPS is disabled by the
  effective policy, they select an assigned location; clock events record
  whether a geofence or the assigned-location policy was used.
- English-default trilingual English/French/Spanish kiosk, admin portal, and
  employee portal.
- Employee portal for private shift history and
  vacation, sick-leave, or other time-off requests, including partial days.
- Managers review requests for assigned locations; decisions and employee
  withdrawals are stored in an audit history.
- Employee portal accounts are provisioned by admins with a one-time temporary
  password and a required password change at first sign-in.
- Employees can view a trilingual 90-day calendar with recurring schedules,
  special shifts, actual attendance, approved/pending leave, and jurisdiction
  holidays. Admins can maintain effective-dated gross hourly/annual pay,
  weekly schedules, special shifts, and payroll reference totals.
- Admins can review schedules and attendance in a monthly calendar, assign
  date-specific shifts, apply day-off exceptions to selected employees, and
  record organization-wide or location-specific closures without deleting the
  recurring schedule.
- The kiosk can record break start/end times. Admins review and classify each
  break as paid or unpaid; hourly gross estimates are shown only when the shift
  has complete break tracking and the breaks are classified.
- Organizations may require a consented photo at clock-in globally or override
  that policy at individual locations. Photos are stored outside the public web
  root, visible only to organization admins and managers assigned to that
  location, and automatically deleted after 30 days. The feature is off unless
  the plan includes `clock_in_photos`.
- Admins can configure weekly, biweekly, semimonthly, or monthly pay periods,
  review gross-pay snapshots, acknowledge exceptions, approve and lock periods,
  then download an Excel-compatible CSV. The export is an estimate, not a
  complete payroll ledger.
- Work locations select one of Canada's provinces/territories or federal
  jurisdiction to source statutory holidays. Worked-holiday amounts are
  preliminary estimates with explicit review flags, not payroll-ready
  entitlements.
- MySQL schema, upgrade migration, CLI account setup, PIN hashing, UTC records,
  request validation, and rate limiting.

CRA remittances, tax deductions, overtime calculations, collective agreements,
and special-industry exemptions are not implemented. This is not a complete
payroll system.

## Flutter app

Install Flutter for the target platform, then from the repository root run the
kiosk:

```powershell
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=https://api.example.com/
```

Clock-in photo capture supports Android, iOS, Web, Windows, macOS, and Linux.
Web kiosks must be served from HTTPS in production; camera permission is not
available on an insecure origin. Linux desktop builds require GStreamer
development and runtime packages.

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

The app opens in English by default. Use the `EN`, `FR`, and `ES` language
selector in the kiosk, admin portal, or employee portal to switch languages.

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
   Set `mail.from_address`, `mail.from_name`, and `mail.admin_app_url` to the
   hosting-provider-approved sender and the admin web app URL before sending
   owner invitations.
   The example stores photos under `api/private/clock-in-photos`, outside
   `public/`; ensure the PHP process can create and access this private
   directory. Do not move it under the public web root. Set PHP upload limits
   to allow a 4 MB image (`upload_max_filesize=4M`, `post_max_size=5M`).
   Locations and their geofences are managed in the admin portal, not in this
   configuration file.
3. From the `api` folder, start PHP's local server:

   ```powershell
   php -S 127.0.0.1:8080 -t public public/router.php
   ```

4. The schema creates a default organization. Check its ID with
   `SELECT id, name FROM organizations;`, then create an initial administrator
   from the API directory. The password is read from standard input so it does
   not have to appear in shell history:

   ```powershell
   $securePassword = Read-Host "Admin password (12+ characters)" -AsSecureString
   $plainPassword = [System.Net.NetworkCredential]::new("", $securePassword).Password
   $plainPassword | php bin/create_admin.php admin@example.test admin 1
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
   To run the internal console locally, use the same allowed origin and API
   address with the developer mode:

   ```powershell
   flutter run -d chrome --web-port 5000 `
     --dart-define=APP_MODE=developer `
     --dart-define=API_BASE_URL=http://localhost:8080/api/v1/ `
     --dart-define=ALLOW_HTTP=true
   ```
6. Sign in and create each work location by entering its address. The portal
   looks up the location with OpenStreetMap
   and uses default geofence settings of a 500 m radius and 100 m maximum GPS
   accuracy. Verify the suggested time zone and correct it if the location
   uses a different one; choose the correct
   employment jurisdiction for each location. Then add employees and assign
   them to one or more active locations. Employee PINs are shown once after
   creation.
7. From the employee list, create a portal account for a test employee. The
   generated temporary password is shown once; deliver it securely. On first
   sign-in the employee must set a personal password. The portal does not send
   email or offer self-service password recovery; an admin can issue a new
   temporary password.
8. Use **Editar perfil, pago y horario** in an employee's actions to enter their
   hire date, compensation, and effective-dated weekly schedule. Use
   **Programar turno especial** for one-off shifts, and **Importar historial de
   nómina** to paste historical gross-pay totals for holiday estimates.

The schedule uses the location's time zone and subtracts the configured unpaid
break from weekly paid hours. Keep scheduled start/end times on the same local
day. Date-specific days off and closures are reversible, audited exceptions;
they do not delete the recurring schedule or attendance history.
The annual salary is gross CAD; the equivalent hourly amount used for a
preliminary holiday estimate is annual salary divided by scheduled weekly hours
and 52.

### HostGator deployment

1. In HostGator cPanel, create a MySQL database and user, and grant that user
   access to the database.
2. **Back up the existing database.** For a brand-new database, import
   `api/database/schema.sql`. For an existing installation, apply only the
   migrations that have not already been run, in this order:
   `migrate_multi_location.sql`, `migrate_employee_portal.sql`,
   `migrate_employee_scheduling.sql`, `migrate_multi_tenant.sql`,
   `migrate_developer_console.sql`, `migrate_schedule_calendar.sql`,
   `migrate_break_tracking.sql`, `migrate_payroll_periods.sql`, then
   `migrate_clock_in_photos.sql`.
   Do not rerun an already-applied migration.
   `migrate_multi_tenant.sql` associates all existing records with one default
   organization and assigns it a non-limited legacy plan to preserve current
   usage. If the database contains more than one customer's data, stop and map
   those records to organizations before applying it.
   The developer-console migration adds manual subscription billing fields
   (no card processor or automated payments),
   separate developer accounts/sessions, and owner invitations. Do not rerun
   an already-applied migration.
5. Keep the existing API `config.php`, and add/update its top-level `base_path`
   to match the URL path that reaches `public/index.php`. For the current setup:

   ```php
   'base_path' => '/new_app/clock_in/api/public',
   ```

   Set `security.allowed_origin` to `https://mysite.com` (origin only, no path).
   Configure the `mail` values using a sender address/name approved by the
   hosting provider and the absolute deployed admin web URL:

   ```php
   'mail' => [
       'from_address' => 'no-reply@yourcompany.ca',
       'from_name' => 'Your Company',
       'admin_app_url' => 'https://mysite.com/admin/',
   ],
   ```

   Invitation links append `owner_invite=<one-time-token>` to this URL and
   preserve any existing query string. PHP `mail()` returning true only means
   the host accepted the message for processing; it does not guarantee inbox
   delivery. If sending returns false, the organization and invitation remain
   saved, and a developer can resend (which rotates the invitation token).
   `config.example.php` is a template; do not overwrite the real database
   credentials or secrets.
6. Upload the updated API files, including `src/bootstrap.php`, `src/clock.php`,
   `src/holidays.php`, `src/scheduling.php`, `src/schedule_admin.php`,
   `src/admin.php`, `src/employee.php`, `public/index.php`,
   `bin/check_schema.php`, `database/migrate_employee_scheduling.sql`,
   `database/migrate_multi_tenant.sql`, `database/migrate_developer_console.sql`,
   `database/migrate_schedule_calendar.sql`,
   `database/migrate_break_tracking.sql`,
   `database/migrate_payroll_periods.sql`, `src/payroll.php`,
   `database/migrate_clock_in_photos.sql`, `bin/purge_clock_in_photos.php`,
   `database/schema.sql`, `src/developer.php`, and
   `bin/create_developer.php`.
7. Upload the **entire** `api` folder to a private directory such as
   `/home/CPANEL_USER/clock-api`, so the resulting layout is:

   ```text
   /home/CPANEL_USER/clock-api/
     config.php                 # Private: do not commit or put in public/
     config.example.php
     bin/create_admin.php
     bin/create_employee.php
     bin/create_developer.php
     database/
       schema.sql
       migrate_multi_location.sql
       migrate_employee_portal.sql
       migrate_employee_scheduling.sql
       migrate_multi_tenant.sql
       migrate_developer_console.sql
       migrate_schedule_calendar.sql
       migrate_break_tracking.sql
       migrate_payroll_periods.sql
       migrate_clock_in_photos.sql
     private/
       .htaccess
       clock-in-photos/          # Private: created by the API, never commit photos
     public/
       .htaccess
       index.php
       router.php
     src/
       admin.php
       developer.php
       payroll.php
       schedule_admin.php
       bootstrap.php
       clock.php
       employee.php
       holidays.php
       leave.php
       scheduling.php
   ```

   Ideally keep `config.php`, `src/`, `bin/`, and `database/` outside the public
   web root. If the API must remain under the existing site's public folder,
   upload the included `.htaccess` protection files at the API root and in
   `src/`, `bin/`, `database/`, `tests/`, and `private/`. They deny direct
   browser access to configuration, private files, and photo storage while
   PHP can still include them.
   Confirm with HostGator that Apache honors these rules; do not expose private
   configuration or source files.
   The `clock_in_photos` plan feature is disabled by default. Enable it for the
   desired plan in the Developer console, then an organization admin can set
   the organization default and location overrides. Confirm the configured
   `storage.clock_in_photos_path` is writable by PHP and remains outside
   `public/`.
   Add a daily cPanel cron job to enforce the 30-day retention period:

   ```sh
   php /home/CPANEL_USER/clock-api/bin/purge_clock_in_photos.php
   ```

   Coordinate hosting backups with the retention policy; old photos in backups
   are not removed by this command.
8. To create the first administrator, use HostGator SSH from the API directory.
   Enter the password without echoing or placing it in shell history:

   ```sh
   read -s -p "Admin password (12+ characters): " ADMIN_PASSWORD
   printf '\n'
   printf '%s' "$ADMIN_PASSWORD" | php bin/create_admin.php admin@yourcompany.ca admin 1
   unset ADMIN_PASSWORD
   ```

   To create a manager later, include the organization ID followed by the
   location IDs assigned to that manager:

   ```sh
   read -s -p "Manager password (12+ characters): " MANAGER_PASSWORD
   printf '\n'
   printf '%s' "$MANAGER_PASSWORD" | php bin/create_admin.php manager@yourcompany.ca manager 1 1,2
   unset MANAGER_PASSWORD
   ```

9. Create internal developer-console accounts separately, using SSH from the
   API directory. This is the only supported developer-account creation path;
   there is no public signup. Enter its password through standard input:

   ```sh
   read -s -p "Developer password (12+ characters): " DEVELOPER_PASSWORD
   printf '\n'
   printf '%s' "$DEVELOPER_PASSWORD" | php bin/create_developer.php dev@yourcompany.ca
   unset DEVELOPER_PASSWORD
   ```

   The console uses `APP_MODE=developer` and the normal `API_BASE_URL` pointing
   to the API's `/api/v1/` base. Its `/developer` bearer sessions are separate
   from customer admin users and sessions. The route contract is:

   ```text
   POST  /developer/auth/login
   GET   /developer/auth/me
   POST  /developer/auth/logout
   GET   /developer/plans
   POST  /developer/plans
   PATCH /developer/plans/{id}
   GET   /developer/organizations
   POST  /developer/organizations
   PATCH /developer/organizations/{id}/subscription
   POST  /developer/organizations/{id}/owner-invitation/resend
   POST  /developer/invitations/accept          # public
   ```

   Plans return `id`, `code`, `name`, nullable location/employee caps,
   `monthly_price_cents`, `currency_code`, and `is_active`. Organization items
   include the owner email, active location/employee counts, and subscription
   details including plan, status, and UTC billing dates. Create returns
   `{organization, invitation_email_sent}`; resend returns
   `{invitation_email_sent}`. Billing dates are nullable UTC ISO-8601 strings.
   Organization creation accepts `{name, slug, owner_email, plan_id, status,
   next_payment_due_at_utc}` (status defaults to `trialing`). Subscription
   PATCH accepts `{plan_id, status, starts_at_utc, next_payment_due_at_utc,
   last_paid_at_utc, ends_at_utc}` and returns `{subscription: ...}`.
   `GET /developer/plans` returns `{plans: [...]}` and
   `GET /developer/organizations` returns `{organizations: [...]}`.
   `POST /developer/invitations/accept` is public and accepts `{token,
   password}`; the admin web app reads the `owner_invite` query parameter and
   submits it with the owner's chosen password (minimum 12 characters).
10. Enable HTTPS and verify
   `https://mysite.com/new_app/clock_in/api/public/health` returns
   `{"status":"ok"}`.
11. Build the admin portal for the current site path and upload the contents of
   `build/web/` to `/new_app/clock_in/admin/`:

   ```powershell
   flutter build web --release `
     --base-href /new_app/clock_in/admin/ `
     --dart-define=APP_MODE=admin `
     --dart-define=API_BASE_URL=https://mysite.com/new_app/clock_in/api/public/
   ```

   A web-server rewrite should serve Flutter's `index.html` for the admin app
   path.
12. Build the developer console separately and upload `build/web/` to a
    protected internal path such as `/new_app/clock_in/developer/`. Restrict
    this path with the hosting provider's IP allowlist or HTTP authentication
    where available; developer accounts are still required by the API.

    ```powershell
    flutter build web --release `
      --base-href /new_app/clock_in/developer/ `
      --dart-define=APP_MODE=developer `
      --dart-define=API_BASE_URL=https://mysite.com/new_app/clock_in/api/public/
    ```

    The web server should rewrite the developer app path to Flutter's
    `index.html`. Use the separate SSH-only `create_developer.php` command to
    create developer accounts; there is no public developer registration.
13. Sign into the admin portal. Create locations first, choose the correct
   employment jurisdiction for each location, then assign employees to
   their permitted active locations. The API matches device GPS to the nearest
   assigned geofence and requires clock-out at the same location.
14. From **Empleados → Acceso al portal**, set an email for each employee who
    needs self-service access. Share the one-time temporary password securely;
    employees create their personal password at first sign-in. Admins can reset
    access from the same menu.
15. Build the employee portal separately and upload the contents of
    `build/web/` to `/new_app/clock_in/employee/`:

    ```powershell
    flutter build web --release `
      --base-href /new_app/clock_in/employee/ `
      --dart-define=APP_MODE=employee `
      --dart-define=API_BASE_URL=https://mysite.com/new_app/clock_in/api/public/
    ```

    Each web build replaces `build/web/`; upload one build before starting the
    next one.
16. Existing employees from the earlier single-location schema have no location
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
15. In **Editar perfil, pago y horario**, enter a real hire date, pay type and
   gross amount, weekly hours, vacation-pay percentage, and the date the pay
   and recurring schedule take effect. For each scheduled weekday, select its
   branch and set start, end, and unpaid break. Weekly paid hours must match the
   selected schedule. Schedule history is retained when a new effective date
   is saved.
16. Use **Programar turno especial** for a dated one-off shift. A special shift
   replaces the recurring shift at the same branch and on the same date.
   Approved leave remains visible alongside a conflicting shift so it can be
   reviewed.
17. For holiday calculations, use **Importar historial de nómina** and paste
   one row per non-overlapping payroll period in this CSV format:

   ```csv
   period_start,period_end,regular_wages,vacation_pay,paid_days
   2026-10-05,2026-10-18,1600.00,64.00,10
   ```

   Wages should be in CAD, exclude overtime and commissions, and include only
   the period's regular gross wages. Incomplete history or unresolved eligibility
   conditions are flagged for review in the employee calendar.

If Flutter reports permission errors while building from a OneDrive-synced
directory, copy/clone the project to a normal local directory such as
`C:\src\Clock-In-Clock-Out`, then run `flutter pub get` and build from there.
For visual verification, run `flutter analyze` and `flutter test` before
uploading each web artifact.

## API

- `GET /health` — verifies that the API can connect to its database.
- `POST /clock-context` — validates the employee PIN and returns assigned
  locations with their effective GPS validation requirement.
- `POST /clock-events` — validates the employee PIN, enforces the effective
  location policy for clock-in/out, then records clock-in/out or a break start
  and end. Break actions do not request GPS coordinates. Where clock-in photos
  are required, this endpoint accepts a multipart JPEG only with
  `photo_consent=true`; without an accepted photo it will not open the shift.
- `POST /admin/auth/login`, `GET /admin/auth/me`,
  `POST /admin/auth/logout` — administer expiring bearer-token sessions.
- `GET/POST /admin/locations`, `PATCH /admin/locations/{id}` — manage locations
  and optional location-level GPS and clock-in photo policy overrides (creation
  and editing are admin-only). `null` inherits the organization setting.
- `GET/PATCH /admin/location-validation-policy` — view or update the
  organization-level GPS requirement.
- `PATCH /admin/clock-in-photo-policy` — enable or disable the organization's
  default clock-in photo requirement when the plan includes `clock_in_photos`.
- `GET/PATCH /admin/employees/{id}/location-validation-policy` — view or update
  the employee-level GPS override. `null` inherits the location or organization
  setting.
- `GET/POST /admin/employees`, `PATCH /admin/employees/{id}`,
  `POST /admin/employees/{id}/pin-reset` — manage employees, assignments, and
  one-time PIN generation.
- `GET /admin/shifts`, `PATCH /admin/shifts/{id}`,
  `GET /admin/shifts/{id}/adjustments` — review shifts and record auditable
  timestamp corrections with a required reason.
- `GET /admin/shifts/{id}/summary` — return local-day attendance, break
  classification, payable hours, GPS validation details, and (when authorized
  and enabled by plan) gross-pay estimates with statutory holiday estimates
  shown separately.
- `GET /admin/shifts/{id}/photo` — view the private clock-in photo for an
  authorized organization admin or manager assigned to that location. Every
  access is audited; expired photos are unavailable.
- `GET/POST /admin/shifts/{id}/breaks`,
  `PATCH /admin/shifts/{id}/breaks/{breakId}` — review, add, classify, or
  correct break intervals. Admin changes require a reason and are audited.
- `PATCH /admin/shifts/{id}/break-tracking` — confirm whether a closed shift's
  break record is complete; the confirmation is audited.
- `GET /admin/schedule/calendar?from=YYYY-MM-DD&to=YYYY-MM-DD[&location_id=id]`
  — return scheduled shifts, closures, individual days off, leave, holidays,
  and actual attendance for up to 62 days.
- `GET/PUT /admin/pay-schedule` — read or configure weekly, biweekly,
  semimonthly, or monthly periods and the payday offset. Changes require an
  audit reason.
- `GET /admin/payroll/period?on_date=YYYY-MM-DD` — return the selected period
  and adjacent periods.
- `GET/POST /admin/payroll/runs` — list a period's run or create its draft;
  run creation snapshots attendance, break, location, and compensation data.
- `GET /admin/payroll/runs/{id}` and
  `PATCH /admin/payroll/runs/{id}/refresh` — view or refresh a draft snapshot.
- `PATCH /admin/payroll/runs/{id}/approve` and
  `PATCH /admin/payroll/runs/{id}/lock` — acknowledge review flags, approve,
  then freeze the run before export.
- `GET /admin/payroll/runs/{id}/export.csv` — download an Excel-compatible
  CSV from a locked run. The Developer plan entitlement `payroll_export` and
  `daily_gross_estimates` must both be enabled.
- `POST /admin/schedule/shifts` — assign a date-specific shift to selected
  employees.
- `POST /admin/schedule/day-offs` and
  `PATCH /admin/schedule/day-offs/{id}` — apply or cancel date-specific
  employee day-off exceptions.
- `POST /admin/schedule/closures` and
  `PATCH /admin/schedule/closures/{id}` — add or cancel organization-wide or
  location-specific closure dates.
- `GET /admin/employees/{id}/employment`,
  `PUT /admin/employees/{id}/employment` — edit the employee profile, portal
  email, location assignments, effective-dated compensation, and weekly schedule
  (admin role only).
- `GET/POST /admin/employees/{id}/pay-history` — review or add historical payroll
  period totals for preliminary statutory-holiday estimates (admin role only).
- `POST /admin/employees/{id}/special-shifts`,
  `PATCH /admin/employees/{id}/special-shifts/{shiftId}` — schedule or cancel a
  one-off shift. Managers are limited to employees and locations they manage.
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
- `GET /employee/calendar?from=YYYY-MM-DD&to=YYYY-MM-DD` — returns recurring
  schedule instances, special shifts, actual attendance, leave, jurisdiction
  holidays, employee gross compensation, and holiday-pay estimates for up to
  121 calendar days.

The request body for clock events is:

```json
{
  "pin": "six-digit-code",
  "action": "clock_in",
  "location_id": 12,
  "latitude": 43.6532,
  "longitude": -79.3832,
  "accuracy_m": 12.5
}
```

For the new kiosk, `action` is `clock_in`, `clock_out`, `break_start`, or
`break_end`. Send `location_id` when the employee selects an assigned location;
send coordinates only when the effective location policy requires GPS.
Break actions never collect or send coordinates. A new kiosk asks employees to
confirm whether all breaks were recorded when they clock out; an unconfirmed
record blocks the gross estimate until an administrator reviews it. Older kiosk
clients may omit `action` and retain the prior clock-in/clock-out toggle, but
do not support breaks and their break records require review.
Explicit `clock_out` actions include a boolean `breaks_complete` confirmation.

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

## Scheduling and holiday-pay estimates

The admin employee editor keeps gross compensation and weekly schedule versions
with effective dates. Hourly rates and annual salary are stored in CAD; salary
is shown in the employee portal as gross only. Weekly recurring shifts are
location-specific, and schedules cannot cross midnight in this release.
Special shifts can be added for one date and can replace a recurring shift at
the same branch/date. The employee calendar shows 30 days of recent history
plus the next 90 days, including holidays and pending/approved absences.

Each location carries an employment jurisdiction. The calendar uses government
holiday calendars/rules for the selected province/territory or federal
jurisdiction. Quebec locations must also select Good Friday or Easter Monday.
Holiday estimates use stored regular wages, vacation pay, paid days, work hours,
and configured compensation. Missing lookback data, eligibility conditions,
holiday-choice agreements, and less common territorial rules are explicitly
flagged as **Requires review**. Each new shift asks the employee to confirm at
clock-out that all breaks were recorded. Historical shifts and shifts that need
manager review remain unconfirmed until an administrator updates their break
record.

Actual shift hours are split by local calendar date. Hourly gross estimates
subtract only breaks explicitly classified as unpaid. An incomplete break
record, an unclassified break, or missing effective compensation blocks the
estimate and requires review. Annual salary is represented only as an
hourly-equivalent labor-cost estimate, not the employee's daily paycheck.

These are preliminary base-wage estimates, not an approved payroll
calculation. They exclude overtime, holiday premiums, vacation-pay treatment,
taxes, deductions, commissions, union agreements, industry/job exemptions,
and final payroll-period approvals. The current app does not import a complete
payroll ledger or calculate net pay. Check estimates against the linked
official rule and have an Ontario/Canadian payroll professional validate them
before using them for payment or remittance.

The holiday rule references currently used include the official guidance from
[Ontario](https://www.ontario.ca/document/your-guide-employment-standards-act-0/public-holidays),
[Quebec](https://www.cnesst.gouv.qc.ca/en/working-conditions/leave/statutory-holidays),
[British Columbia](https://www.gov.bc.ca/gov/content/employment-business/employment-standards-advice/employment-standards/statutory-holidays),
[Alberta](https://www.alberta.ca/alberta-general-holidays),
[Manitoba](https://www.gov.mb.ca/labour/standards/print,doc,gen-holidays-after-april-30-07,factsheet.html),
[Saskatchewan](https://www.saskatchewan.ca/business/employment-standards/public-statutory-holidays/paying-employees-for-public-holidays),
[Nova Scotia](https://novascotia.ca/lae/employmentrights/holidaypay.asp),
[New Brunswick](https://www.gnb.ca/en/topic/jobs-workplaces/labour-market-workforce/employment-standards/holiday-vacation.html),
[Prince Edward Island](https://www.princeedwardisland.ca/en/information/workforce-and-advanced-learning/paid-holidays),
[Newfoundland and Labrador](https://www.gov.nl.ca/gs/files/Your-Rights-At-Work.pdf),
[Northwest Territories](https://www.ece.gov.nt.ca/sites/ece/files/resources/2025-09_-employment_standards_fact_sheet.pdf),
[Nunavut](https://www.gov.nu.ca/sites/default/files/policies-legislations/2025-11/Labour_Standards_Act__2022_.pdf),
[Yukon](https://yukon.ca/en/doing-business/employer-responsibilities/find-yukon-statutory-holiday),
and [federally regulated workplaces](https://www.canada.ca/en/services/jobs/workplace/federal-labour-standards/vacations-holidays.html).
The UI flags Newfoundland and Labrador and the territories for manual review
because their holiday rules, eligible dates, or official guidance require
additional jurisdiction-specific verification before payroll use.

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
php api/tests/developer_validation_test.php
php api/tests/leave_validation_test.php
php api/tests/holidays_test.php
php api/tests/scheduling_validation_test.php
```

Run PHP syntax checks on the API files with:

```powershell
Get-ChildItem api -Recurse -Filter *.php | ForEach-Object { php -l $_.FullName }
```

After uploading migrations, verify the deployed database from the private API
directory with:

```sh
php bin/check_schema.php
```
