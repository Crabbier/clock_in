<?php

declare(strict_types=1);

function handle_admin_request(string $path, string $method): ?array
{
    if (!str_starts_with($path, '/admin/')) {
        return null;
    }

    if ($path === '/admin/auth/login' && $method === 'POST') {
        return ['status' => 200, 'body' => admin_login(read_json_request())];
    }

    $auth = authenticate_admin();
    $user = $auth['user'];

    if ($path === '/admin/auth/me' && $method === 'GET') {
        return ['status' => 200, 'body' => admin_user_payload($user)];
    }
    if ($path === '/admin/auth/logout' && $method === 'POST') {
        $revoke = database()->prepare(
            'UPDATE admin_sessions
             SET revoked_at_utc = UTC_TIMESTAMP(6)
             WHERE id = :session_id AND revoked_at_utc IS NULL'
        );
        $revoke->execute(['session_id' => $auth['session_id']]);
        return ['status' => 200, 'body' => ['status' => 'signed_out']];
    }

    if ($path === '/admin/locations' && $method === 'GET') {
        return ['status' => 200, 'body' => ['locations' => list_admin_locations($user)]];
    }
    if ($path === '/admin/locations' && $method === 'POST') {
        require_admin_role($user, 'admin');
        return [
            'status' => 201,
            'body' => create_location(read_json_request(), $user),
        ];
    }
    if (preg_match('#^/admin/locations/(\d+)$#', $path, $matches) === 1 && $method === 'PATCH') {
        require_admin_role($user, 'admin');
        return [
            'status' => 200,
            'body' => update_location((int) $matches[1], read_json_request(), $user),
        ];
    }

    if ($path === '/admin/employees' && $method === 'GET') {
        return ['status' => 200, 'body' => ['employees' => list_employees($user)]];
    }
    if ($path === '/admin/employees' && $method === 'POST') {
        return ['status' => 201, 'body' => create_employee(read_json_request(), $user)];
    }
    if (preg_match('#^/admin/employees/(\d+)/portal-account$#', $path, $matches) === 1 && $method === 'POST') {
        require_admin_role($user, 'admin');
        return [
            'status' => 201,
            'body' => create_employee_portal_account((int) $matches[1], read_json_request(), $user),
        ];
    }
    if (preg_match('#^/admin/employees/(\d+)/portal-account/password-reset$#', $path, $matches) === 1 && $method === 'POST') {
        require_admin_role($user, 'admin');
        return [
            'status' => 200,
            'body' => reset_employee_portal_password((int) $matches[1], $user),
        ];
    }
    if (preg_match('#^/admin/employees/(\d+)/pin-reset$#', $path, $matches) === 1 && $method === 'POST') {
        return [
            'status' => 200,
            'body' => reset_employee_pin((int) $matches[1], $user),
        ];
    }
    if (preg_match('#^/admin/employees/(\d+)$#', $path, $matches) === 1 && $method === 'PATCH') {
        return [
            'status' => 200,
            'body' => update_employee((int) $matches[1], read_json_request(), $user),
        ];
    }

    if ($path === '/admin/shifts' && $method === 'GET') {
        return ['status' => 200, 'body' => ['shifts' => list_shifts($user)]];
    }
    if ($path === '/admin/leave-requests' && $method === 'GET') {
        return ['status' => 200, 'body' => ['leave_requests' => list_admin_leave_requests($user)]];
    }
    if (preg_match('#^/admin/leave-requests/(\d+)/decision$#', $path, $matches) === 1 && $method === 'PATCH') {
        return [
            'status' => 200,
            'body' => decide_leave_request((int) $matches[1], read_json_request(), $user),
        ];
    }
    if (preg_match('#^/admin/shifts/(\d+)/adjustments$#', $path, $matches) === 1 && $method === 'GET') {
        return [
            'status' => 200,
            'body' => ['adjustments' => list_shift_adjustments((int) $matches[1], $user)],
        ];
    }
    if (preg_match('#^/admin/shifts/(\d+)$#', $path, $matches) === 1 && $method === 'PATCH') {
        return [
            'status' => 200,
            'body' => adjust_shift((int) $matches[1], read_json_request(), $user),
        ];
    }

    throw new ApiException(404, 'not_found', 'The requested admin endpoint was not found.');
}

function update_employee_locations(
    PDO $pdo,
    int $employeeId,
    array $locationIds,
    array $user
): void {
    if ($user['role'] === 'admin') {
        assign_employee_locations($pdo, $employeeId, $locationIds);
        return;
    }

    $managedLocationIds = manager_location_ids($user);
    if ($managedLocationIds === []) {
        throw new ApiException(403, 'forbidden', 'No work locations are assigned to your account.');
    }
    $placeholders = [];
    $params = ['employee_id' => $employeeId];
    foreach ($managedLocationIds as $index => $locationId) {
        $key = 'managed_location_' . $index;
        $placeholders[] = ':' . $key;
        $params[$key] = $locationId;
    }
    $delete = $pdo->prepare(
        'DELETE FROM employee_locations
         WHERE employee_id = :employee_id
           AND location_id IN (' . implode(',', $placeholders) . ')'
    );
    $delete->execute($params);

    $insert = $pdo->prepare(
        'INSERT INTO employee_locations (employee_id, location_id)
         VALUES (:employee_id, :location_id)'
    );
    foreach ($locationIds as $locationId) {
        $insert->execute(['employee_id' => $employeeId, 'location_id' => $locationId]);
    }
}

function admin_login(array $payload): array
{
    $email = $payload['email'] ?? null;
    $password = $payload['password'] ?? null;
    if (!is_string($email) || !is_string($password) || strlen($password) > 1024) {
        throw new ApiException(400, 'invalid_credentials', 'Enter your email and password.');
    }
    $email = strtolower(trim($email));
    if ($email === '' || strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        throw new ApiException(400, 'invalid_email', 'Enter a valid email address.');
    }

    enforce_admin_login_rate_limit();
    $query = database()->prepare(
        'SELECT id, organization_id, email, password_hash, account_role
         FROM admin_users
         WHERE email = :email AND is_active = 1'
    );
    $query->execute(['email' => $email]);
    $account = $query->fetch();
    if ($account === false || !password_verify($password, $account['password_hash'])) {
        throw new ApiException(401, 'invalid_credentials', 'The email or password is incorrect.');
    }

    $token = rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
    $expiresAt = time() + 8 * 60 * 60;
    $session = database()->prepare(
        'INSERT INTO admin_sessions (admin_user_id, token_hash, expires_at_utc)
         VALUES (:admin_user_id, :token_hash, :expires_at_utc)'
    );
    $session->execute([
        'admin_user_id' => $account['id'],
        'token_hash' => hash('sha256', $token),
        'expires_at_utc' => gmdate('Y-m-d H:i:s', $expiresAt),
    ]);
    database()->exec(
        'DELETE FROM admin_sessions
         WHERE expires_at_utc < UTC_TIMESTAMP() - INTERVAL 30 DAY
            OR revoked_at_utc < UTC_TIMESTAMP() - INTERVAL 30 DAY'
    );

    return [
        'token' => $token,
        'expires_at' => gmdate('Y-m-d\TH:i:s\Z', $expiresAt),
        'user' => admin_user_payload([
            'id' => $account['id'],
            'organization_id' => $account['organization_id'],
            'email' => $account['email'],
            'role' => $account['account_role'],
        ]),
    ];
}

function authenticate_admin(): array
{
    $authorization = $_SERVER['HTTP_AUTHORIZATION']
        ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
        ?? '';
    if (!is_string($authorization) || preg_match('/^Bearer ([A-Za-z0-9_-]+)$/', $authorization, $matches) !== 1) {
        throw new ApiException(401, 'authentication_required', 'Sign in to continue.');
    }

    $query = database()->prepare(
        'SELECT s.id AS session_id, u.id, u.organization_id, u.email, u.account_role
         FROM admin_sessions AS s
         INNER JOIN admin_users AS u ON u.id = s.admin_user_id
         WHERE s.token_hash = :token_hash
           AND s.revoked_at_utc IS NULL
           AND s.expires_at_utc > UTC_TIMESTAMP(6)
           AND u.is_active = 1'
    );
    $query->execute(['token_hash' => hash('sha256', $matches[1])]);
    $account = $query->fetch();
    if ($account === false) {
        throw new ApiException(401, 'session_expired', 'Your session expired. Sign in again.');
    }

    $touch = database()->prepare(
        'UPDATE admin_sessions
         SET last_used_at_utc = UTC_TIMESTAMP(6)
         WHERE id = :session_id'
    );
    $touch->execute(['session_id' => $account['session_id']]);

    return [
        'session_id' => (int) $account['session_id'],
        'user' => [
            'id' => (int) $account['id'],
            'organization_id' => (int) $account['organization_id'],
            'email' => $account['email'],
            'role' => $account['account_role'],
        ],
    ];
}

function admin_user_payload(array $user): array
{
    $locationsQuery = database()->prepare(
        $user['role'] === 'admin'
            ? 'SELECT id, name FROM locations
               WHERE organization_id = :organization_id ORDER BY name'
            : 'SELECT l.id, l.name
               FROM locations AS l
               INNER JOIN admin_locations AS al ON al.location_id = l.id
               WHERE al.admin_user_id = :admin_user_id
                 AND l.organization_id = :organization_id
               ORDER BY l.name'
    );
    $locationParams = ['organization_id' => $user['organization_id']];
    if ($user['role'] !== 'admin') {
        $locationParams['admin_user_id'] = $user['id'];
    }
    $locationsQuery->execute($locationParams);

    return [
        'id' => (int) $user['id'],
        'email' => $user['email'],
        'role' => $user['role'],
        'locations' => array_map(
            static fn (array $location): array => [
                'id' => (int) $location['id'],
                'name' => $location['name'],
            ],
            $locationsQuery->fetchAll()
        ),
    ];
}

function enforce_admin_login_rate_limit(): void
{
    $rateLimitKey = app_config()['security']['rate_limit_key'] ?? '';
    if (!is_string($rateLimitKey) || strlen($rateLimitKey) < 32) {
        throw new RuntimeException('The API rate-limit secret is not configured securely.');
    }
    $clientIp = $_SERVER['REMOTE_ADDR'] ?? '';
    if (!is_string($clientIp) || $clientIp === '') {
        throw new RuntimeException('The client IP address is unavailable.');
    }

    $ipHash = hash_hmac('sha256', $clientIp, $rateLimitKey);
    $windowStart = gmdate('Y-m-d H:i:s', intdiv(time(), 900) * 900);
    $pdo = database();
    $upsert = $pdo->prepare(
        'INSERT INTO admin_login_attempts (ip_hash, window_start_utc, attempt_count)
         VALUES (:ip_hash, :window_start_utc, 1)
         ON DUPLICATE KEY UPDATE attempt_count = attempt_count + 1'
    );
    $upsert->execute(['ip_hash' => $ipHash, 'window_start_utc' => $windowStart]);

    $countQuery = $pdo->prepare(
        'SELECT attempt_count
         FROM admin_login_attempts
         WHERE ip_hash = :ip_hash AND window_start_utc = :window_start_utc'
    );
    $countQuery->execute(['ip_hash' => $ipHash, 'window_start_utc' => $windowStart]);
    if ((int) $countQuery->fetchColumn() > 10) {
        throw new ApiException(429, 'too_many_attempts', 'Too many sign-in attempts. Try again later.');
    }
    $pdo->exec(
        'DELETE FROM admin_login_attempts
         WHERE window_start_utc < UTC_TIMESTAMP() - INTERVAL 1 DAY'
    );
}

function require_admin_role(array $user, string $requiredRole): void
{
    if ($user['role'] !== $requiredRole) {
        throw new ApiException(403, 'forbidden', 'You do not have permission to perform this action.');
    }
}

function lock_organization(int $organizationId): void
{
    $query = database()->prepare(
        'SELECT id FROM organizations WHERE id = :organization_id FOR UPDATE'
    );
    $query->execute(['organization_id' => $organizationId]);
    if ($query->fetchColumn() === false) {
        throw new RuntimeException('The organization does not exist.');
    }
}

function assert_plan_capacity(int $organizationId, string $resource): void
{
    if (!database()->inTransaction()) {
        throw new LogicException('Plan capacity checks must run inside a transaction.');
    }
    lock_organization($organizationId);
    $limitColumn = match ($resource) {
        'locations' => 'max_locations',
        'employees' => 'max_active_employees',
        default => throw new InvalidArgumentException('Unknown subscription limit.'),
    };
    $subscription = database()->prepare(
        'SELECT p.' . $limitColumn . '
         FROM organization_subscriptions AS s
         INNER JOIN plan_catalog AS p ON p.id = s.plan_id
         WHERE s.organization_id = :organization_id
           AND s.status IN (\'trialing\', \'active\')
           AND s.starts_at_utc <= UTC_TIMESTAMP(6)
           AND (s.ends_at_utc IS NULL OR s.ends_at_utc > UTC_TIMESTAMP(6))
           AND p.is_active = 1
         ORDER BY s.starts_at_utc DESC, s.id DESC
         LIMIT 1'
    );
    $subscription->execute(['organization_id' => $organizationId]);
    $limit = $subscription->fetchColumn();
    if ($limit === false) {
        throw new ApiException(
            403,
            'subscription_inactive',
            'An active subscription is required to add this resource.'
        );
    }
    if ($limit === null) {
        return;
    }

    $table = $resource === 'locations' ? 'locations' : 'employees';
    $count = database()->prepare(
        'SELECT COUNT(*) FROM ' . $table . '
         WHERE organization_id = :organization_id AND is_active = 1'
    );
    $count->execute(['organization_id' => $organizationId]);
    if ((int) $count->fetchColumn() >= (int) $limit) {
        throw new ApiException(
            403,
            'plan_limit_reached',
            'Your subscription plan limit has been reached. Upgrade your plan to continue.'
        );
    }
}

function manager_location_ids(array $user): array
{
    if ($user['role'] === 'admin') {
        return [];
    }

    $query = database()->prepare(
        'SELECT al.location_id
         FROM admin_locations AS al
         INNER JOIN locations AS l ON l.id = al.location_id
         WHERE al.admin_user_id = :admin_user_id
           AND l.organization_id = :organization_id'
    );
    $query->execute([
        'admin_user_id' => $user['id'],
        'organization_id' => $user['organization_id'],
    ]);
    return array_map('intval', $query->fetchAll(PDO::FETCH_COLUMN));
}

function assert_location_access(array $user, int $locationId): void
{
    $query = database()->prepare(
        'SELECT 1
         FROM locations AS l
         LEFT JOIN admin_locations AS al
           ON al.location_id = l.id AND al.admin_user_id = :admin_user_id
         WHERE l.id = :location_id
           AND l.organization_id = :organization_id
           AND (:is_owner = 1 OR al.location_id IS NOT NULL)'
    );
    $query->execute([
        'admin_user_id' => $user['id'],
        'location_id' => $locationId,
        'organization_id' => $user['organization_id'],
        'is_owner' => $user['role'] === 'admin' ? 1 : 0,
    ]);
    if ($query->fetchColumn() === false) {
        throw new ApiException(404, 'location_not_found', 'The work location was not found.');
    }
}

function assert_employee_access(array $user, int $employeeId): void
{
    $query = database()->prepare(
        'SELECT 1
         FROM employees AS e
         WHERE e.id = :employee_id
           AND e.organization_id = :organization_id
           AND (
               :is_owner = 1
               OR EXISTS (
                   SELECT 1
                   FROM employee_locations AS el
                   INNER JOIN admin_locations AS al ON al.location_id = el.location_id
                   WHERE el.employee_id = e.id
                     AND al.admin_user_id = :admin_user_id
               )
           )
         LIMIT 1'
    );
    $query->execute([
        'employee_id' => $employeeId,
        'admin_user_id' => $user['id'],
        'organization_id' => $user['organization_id'],
        'is_owner' => $user['role'] === 'admin' ? 1 : 0,
    ]);
    if ($query->fetchColumn() === false) {
        throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
    }
}

function list_admin_locations(array $user): array
{
    $sql = 'SELECT l.id, l.name, l.address, l.latitude, l.longitude,
                   l.radius_meters, l.max_accuracy_meters, l.timezone,
                   l.location_verification_required,
                   l.clock_in_photo_required,
                   l.jurisdiction, l.quebec_easter_holiday, l.is_active
            FROM locations AS l';
    $params = [];
    $sql .= ' WHERE l.organization_id = :organization_id';
    $params['organization_id'] = $user['organization_id'];
    if ($user['role'] !== 'admin') {
        $sql .= ' AND EXISTS (
                    SELECT 1 FROM admin_locations AS al
                    WHERE al.location_id = l.id
                      AND al.admin_user_id = :admin_user_id
                  )';
        $params['admin_user_id'] = $user['id'];
    }
    $sql .= ' ORDER BY l.name';
    $query = database()->prepare($sql);
    $query->execute($params);
    return array_map('normalize_location', $query->fetchAll());
}

function normalize_location(array $location): array
{
    return [
        'id' => (int) $location['id'],
        'name' => $location['name'],
        'address' => $location['address'],
        'latitude' => (float) $location['latitude'],
        'longitude' => (float) $location['longitude'],
        'radius_meters' => (float) $location['radius_meters'],
        'max_accuracy_meters' => (float) $location['max_accuracy_meters'],
        'location_verification_required' => $location['location_verification_required'] === null
            ? null
            : (bool) $location['location_verification_required'],
        'clock_in_photo_required' => $location['clock_in_photo_required'] === null
            ? null
            : (bool) $location['clock_in_photo_required'],
        'timezone' => $location['timezone'],
        'jurisdiction' => $location['jurisdiction'],
        'quebec_easter_holiday' => $location['quebec_easter_holiday'],
        'is_active' => (bool) $location['is_active'],
    ];
}

function validate_location_data(array $payload): array
{
    $name = trim(is_string($payload['name'] ?? null) ? $payload['name'] : '');
    $address = trim(is_string($payload['address'] ?? null) ? $payload['address'] : '');
    foreach (['latitude', 'longitude', 'radius_meters', 'max_accuracy_meters'] as $field) {
        if (!isset($payload[$field]) || !is_numeric($payload[$field])) {
            throw new ApiException(400, 'invalid_location', 'Complete all location and geofence fields.');
        }
    }

    $latitude = (float) $payload['latitude'];
    $longitude = (float) $payload['longitude'];
    $radius = (float) $payload['radius_meters'];
    $maxAccuracy = (float) $payload['max_accuracy_meters'];
    $locationVerificationRequired = $payload['location_verification_required'] ?? null;
    $clockInPhotoRequired = $payload['clock_in_photo_required'] ?? null;
    $timezone = $payload['timezone'] ?? 'America/Toronto';
    $jurisdiction = $payload['jurisdiction'] ?? 'ON';
    $quebecEasterHoliday = $payload['quebec_easter_holiday'] ?? 'good_friday';
    $validJurisdictions = [
        'ON', 'QC', 'BC', 'AB', 'MB', 'SK', 'NS', 'NB', 'PE', 'NL',
        'NT', 'NU', 'YT', 'FE',
    ];
    if (!is_string($timezone) || $name === '' || strlen($name) > 120 || $address === '' || strlen($address) > 255) {
        throw new ApiException(400, 'invalid_location', 'Enter a valid location name and address.');
    }
    if ($locationVerificationRequired !== null && !is_bool($locationVerificationRequired)) {
        throw new ApiException(
            400,
            'invalid_location_policy',
            'Location validation must be required, not required, or inherited.'
        );
    }
    if ($clockInPhotoRequired !== null && !is_bool($clockInPhotoRequired)) {
        throw new ApiException(
            400,
            'invalid_photo_policy',
            'Clock-in photo capture must be required, not required, or inherited.'
        );
    }
    if (!is_string($jurisdiction) || !in_array($jurisdiction, $validJurisdictions, true)) {
        throw new ApiException(400, 'invalid_jurisdiction', 'Choose a supported Canadian employment jurisdiction.');
    }
    if (
        !is_string($quebecEasterHoliday) ||
        !in_array($quebecEasterHoliday, ['good_friday', 'easter_monday'], true)
    ) {
        throw new ApiException(400, 'invalid_jurisdiction', 'Choose Good Friday or Easter Monday for Quebec.');
    }
    if (
        !is_finite($latitude) ||
        !is_finite($longitude) ||
        $latitude < -90 ||
        $latitude > 90 ||
        $longitude < -180 ||
        $longitude > 180 ||
        !is_finite($radius) ||
        $radius <= 0 ||
        $radius > 10000 ||
        !is_finite($maxAccuracy) ||
        $maxAccuracy <= 0 ||
        $maxAccuracy > 1000
    ) {
        throw new ApiException(400, 'invalid_location', 'The coordinates or geofence limits are invalid.');
    }
    try {
        new DateTimeZone($timezone);
    } catch (Throwable) {
        throw new ApiException(400, 'invalid_timezone', 'Enter a valid time-zone identifier.');
    }

    return [
        'name' => $name,
        'address' => $address,
        'latitude' => $latitude,
        'longitude' => $longitude,
        'radius_meters' => $radius,
        'max_accuracy_meters' => $maxAccuracy,
        'location_verification_required' => $locationVerificationRequired === null
            ? null
            : ($locationVerificationRequired ? 1 : 0),
        'clock_in_photo_required' => $clockInPhotoRequired === null
            ? null
            : ($clockInPhotoRequired ? 1 : 0),
        'timezone' => $timezone,
        'jurisdiction' => $jurisdiction,
        'quebec_easter_holiday' => $quebecEasterHoliday,
    ];
}

function create_location(array $payload, array $user): array
{
    $location = validate_location_data($payload);
    if (
        $location['location_verification_required'] === 1 &&
        !organization_has_plan_feature(
            (int) $user['organization_id'],
            'location_verification'
        )
    ) {
        throw new ApiException(
            403,
            'feature_not_available',
            'GPS location verification is not available on the current plan.'
        );
    }
    if (
        $location['clock_in_photo_required'] === 1 &&
        !organization_has_plan_feature(
            (int) $user['organization_id'],
            'clock_in_photos'
        )
    ) {
        throw new ApiException(
            403,
            'feature_not_available',
            'Clock-in photo capture is not available on the current plan.'
        );
    }
    $pdo = database();
    $pdo->beginTransaction();
    try {
        assert_plan_capacity((int) $user['organization_id'], 'locations');
        $location['organization_id'] = $user['organization_id'];
        $insert = $pdo->prepare(
            'INSERT INTO locations (
                organization_id, name, address, latitude, longitude, radius_meters,
                max_accuracy_meters, location_verification_required,
                clock_in_photo_required, timezone,
                jurisdiction, quebec_easter_holiday
             ) VALUES (
                :organization_id, :name, :address, :latitude, :longitude, :radius_meters,
                :max_accuracy_meters, :location_verification_required,
                :clock_in_photo_required,
                :timezone, :jurisdiction, :quebec_easter_holiday
             )'
        );
        $insert->execute($location);
        $location['id'] = (int) $pdo->lastInsertId();
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    $location['is_active'] = true;
    return ['location' => $location];
}

function update_location(int $locationId, array $payload, array $user): array
{
    assert_location_access($user, $locationId);
    $location = validate_location_data($payload);
    $isActive = $payload['is_active'] ?? null;
    if (!is_bool($isActive)) {
        throw new ApiException(400, 'invalid_location', 'The active status must be true or false.');
    }
    $location['is_active'] = $isActive;
    $location['id'] = $locationId;
    $location['organization_id'] = $user['organization_id'];
    $pdo = database();
    $pdo->beginTransaction();
    try {
        if ($isActive) {
            lock_organization((int) $user['organization_id']);
        }
        $current = $pdo->prepare(
            'SELECT is_active, location_verification_required,
                    clock_in_photo_required
             FROM locations
             WHERE id = :id AND organization_id = :organization_id
             FOR UPDATE'
        );
        $current->execute([
            'id' => $locationId,
            'organization_id' => $user['organization_id'],
        ]);
        $currentLocation = $current->fetch();
        if ($currentLocation === false) {
            throw new ApiException(404, 'location_not_found', 'The work location was not found.');
        }
        if (!array_key_exists('clock_in_photo_required', $payload)) {
            $location['clock_in_photo_required'] =
                $currentLocation['clock_in_photo_required'] === null
                    ? null
                    : (int) $currentLocation['clock_in_photo_required'];
        }
        $preservesExistingGpsOverride =
            $location['location_verification_required'] === 1 &&
            (int) $currentLocation['location_verification_required'] === 1;
        if (
            $location['location_verification_required'] === 1 &&
            !$preservesExistingGpsOverride &&
            !organization_has_plan_feature(
                (int) $user['organization_id'],
                'location_verification'
            )
        ) {
            throw new ApiException(
                403,
                'feature_not_available',
                'GPS location verification is not available on the current plan.'
            );
        }
        $preservesExistingPhotoOverride =
            $location['clock_in_photo_required'] === 1 &&
            (int) $currentLocation['clock_in_photo_required'] === 1;
        if (
            $location['clock_in_photo_required'] === 1 &&
            !$preservesExistingPhotoOverride &&
            !organization_has_plan_feature(
                (int) $user['organization_id'],
                'clock_in_photos'
            )
        ) {
            throw new ApiException(
                403,
                'feature_not_available',
                'Clock-in photo capture is not available on the current plan.'
            );
        }
        if ($isActive && !(bool) $currentLocation['is_active']) {
            assert_plan_capacity((int) $user['organization_id'], 'locations');
        }
        if (!$isActive) {
            $openShifts = $pdo->prepare(
                'SELECT 1 FROM shifts
                 WHERE location_id = :location_id AND clocked_out_at_utc IS NULL
                 LIMIT 1'
            );
            $openShifts->execute(['location_id' => $locationId]);
            if ($openShifts->fetchColumn() !== false) {
                throw new ApiException(
                    409,
                    'location_has_open_shifts',
                    'Clock out employees at this location before deactivating it.'
                );
            }
        }
        $update = $pdo->prepare(
            'UPDATE locations
             SET name = :name, address = :address, latitude = :latitude,
                 longitude = :longitude, radius_meters = :radius_meters,
                 max_accuracy_meters = :max_accuracy_meters,
                 timezone = :timezone, jurisdiction = :jurisdiction,
                 quebec_easter_holiday = :quebec_easter_holiday,
                 location_verification_required = :location_verification_required,
                 clock_in_photo_required = :clock_in_photo_required,
                 is_active = :is_active
             WHERE id = :id AND organization_id = :organization_id'
        );
        $update->execute($location);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['location' => $location];
}

function list_employees(array $user): array
{
    $compensationColumns = $user['role'] === 'admin'
        ? ",
                   (SELECT c.compensation_type
                    FROM employee_compensation c
                    WHERE c.employee_id = e.id
                      AND c.effective_from <= CURDATE()
                      AND (c.effective_to IS NULL OR c.effective_to >= CURDATE())
                      AND c.superseded_at_utc IS NULL
                    ORDER BY c.effective_from DESC LIMIT 1) AS compensation_type,
                   (SELECT c.gross_amount
                    FROM employee_compensation c
                    WHERE c.employee_id = e.id
                      AND c.effective_from <= CURDATE()
                      AND (c.effective_to IS NULL OR c.effective_to >= CURDATE())
                      AND c.superseded_at_utc IS NULL
                    ORDER BY c.effective_from DESC LIMIT 1) AS gross_amount"
        : ", NULL AS compensation_type, NULL AS gross_amount";
    $sql = 'SELECT e.id, e.full_name, e.hired_on, e.is_active, e.created_at_utc,
                   p.email AS portal_email,
                   (p.employee_id IS NOT NULL) AS has_portal_account,
                   EXISTS (
                       SELECT 1 FROM shifts s
                       WHERE s.employee_id = e.id AND s.clocked_out_at_utc IS NULL
                   ) AS has_open_shift'
            . $compensationColumns . '
            FROM employees AS e
            LEFT JOIN employee_portal_accounts AS p ON p.employee_id = e.id';
    $sql .= ' WHERE e.organization_id = :organization_id';
    $params = ['organization_id' => $user['organization_id']];
    if ($user['role'] !== 'admin') {
        $sql .= ' AND EXISTS (
                    SELECT 1 FROM employee_locations el
                    INNER JOIN admin_locations al ON al.location_id = el.location_id
                    WHERE el.employee_id = e.id AND al.admin_user_id = :admin_user_id
                  )';
        $params['admin_user_id'] = $user['id'];
    }
    $sql .= ' ORDER BY e.full_name LIMIT 500';
    $query = database()->prepare($sql);
    $query->execute($params);
    $employees = $query->fetchAll();
    if ($employees === []) {
        return [];
    }

    $ids = array_map(static fn (array $employee): int => (int) $employee['id'], $employees);
    $placeholders = [];
    $assignmentParams = [];
    foreach ($ids as $index => $id) {
        $key = 'employee_' . $index;
        $placeholders[] = ':' . $key;
        $assignmentParams[$key] = $id;
    }
    $assignmentSql =
        'SELECT el.employee_id, l.id AS location_id, l.name AS location_name
         FROM employee_locations el
         INNER JOIN locations l ON l.id = el.location_id
         WHERE el.employee_id IN (' . implode(',', $placeholders) . ')
           AND l.organization_id = :organization_id';
    $assignmentParams['organization_id'] = $user['organization_id'];
    if ($user['role'] !== 'admin') {
        $assignmentSql .=
            ' AND EXISTS (
                SELECT 1 FROM admin_locations al
                WHERE al.location_id = el.location_id
                  AND al.admin_user_id = :scope_admin_id
            )';
        $assignmentParams['scope_admin_id'] = $user['id'];
    }
    $assignmentSql .= ' ORDER BY l.name';
    $assignmentQuery = database()->prepare($assignmentSql);
    $assignmentQuery->execute($assignmentParams);
    $locationsByEmployee = [];
    foreach ($assignmentQuery->fetchAll() as $assignment) {
        $employeeId = (int) $assignment['employee_id'];
        $locationsByEmployee[$employeeId][] = [
            'id' => (int) $assignment['location_id'],
            'name' => $assignment['location_name'],
        ];
    }

    return array_map(
        static fn (array $employee): array => [
            'id' => (int) $employee['id'],
            'full_name' => $employee['full_name'],
            'hired_on' => $employee['hired_on'],
            'is_active' => (bool) $employee['is_active'],
            'has_open_shift' => (bool) $employee['has_open_shift'],
            'portal_email' => $employee['portal_email'],
            'has_portal_account' => (bool) $employee['has_portal_account'],
            'compensation_type' => $employee['compensation_type'],
            'gross_amount' => $employee['gross_amount'] === null
                ? null
                : (float) $employee['gross_amount'],
            'created_at_utc' => $employee['created_at_utc'],
            'locations' => $locationsByEmployee[(int) $employee['id']] ?? [],
        ],
        $employees
    );
}

function normalize_location_ids(mixed $value): array
{
    if (!is_array($value) || $value === []) {
        throw new ApiException(400, 'invalid_locations', 'Assign the employee to at least one location.');
    }
    $ids = [];
    foreach ($value as $id) {
        if (!is_int($id) && !(is_string($id) && ctype_digit($id))) {
            throw new ApiException(400, 'invalid_locations', 'The assigned location IDs are invalid.');
        }
        $id = (int) $id;
        if ($id < 1) {
            throw new ApiException(400, 'invalid_locations', 'The assigned location IDs are invalid.');
        }
        $ids[$id] = $id;
    }
    return array_values($ids);
}

function validate_employee_locations(array $locationIds, array $user): void
{
    $allowed = manager_location_ids($user);
    $placeholders = [];
    $params = [];
    foreach ($locationIds as $index => $id) {
        $key = 'location_' . $index;
        $placeholders[] = ':' . $key;
        $params[$key] = $id;
        if ($user['role'] !== 'admin' && !in_array($id, $allowed, true)) {
            throw new ApiException(403, 'forbidden', 'You cannot assign employees to that location.');
        }
    }

    $query = database()->prepare(
        'SELECT id FROM locations
         WHERE organization_id = :organization_id
           AND is_active = 1 AND id IN (' . implode(',', $placeholders) . ')'
    );
    $params['organization_id'] = $user['organization_id'];
    $query->execute($params);
    if (count($query->fetchAll(PDO::FETCH_COLUMN)) !== count($locationIds)) {
        throw new ApiException(400, 'invalid_locations', 'One or more assigned locations are inactive or missing.');
    }
}

function generate_employee_pin(PDO $pdo): array
{
    $pinPepper = app_config()['security']['pin_pepper'] ?? '';
    if (!is_string($pinPepper) || strlen($pinPepper) < 32) {
        throw new RuntimeException('The PIN hashing secret is not configured securely.');
    }

    do {
        $pin = (string) random_int(100000, 999999);
        $lookupHash = hash_hmac('sha256', $pin, $pinPepper);
        $check = $pdo->prepare(
            'SELECT 1 FROM employees WHERE pin_lookup_hash = :pin_lookup_hash'
        );
        $check->execute(['pin_lookup_hash' => $lookupHash]);
    } while ($check->fetchColumn() !== false);

    return [
        'pin' => $pin,
        'lookup_hash' => $lookupHash,
        'pin_hash' => password_hash($pin, PASSWORD_DEFAULT),
    ];
}

function create_employee(array $payload, array $user): array
{
    $name = trim(is_string($payload['full_name'] ?? null) ? $payload['full_name'] : '');
    if ($name === '' || strlen($name) > 160) {
        throw new ApiException(400, 'invalid_employee', 'Enter an employee name (up to 160 characters).');
    }
    $locationIds = normalize_location_ids($payload['location_ids'] ?? null);
    validate_employee_locations($locationIds, $user);
    $pdo = database();
    $generated = generate_employee_pin($pdo);
    $pdo->beginTransaction();
    try {
        assert_plan_capacity((int) $user['organization_id'], 'employees');
        $insert = $pdo->prepare(
            'INSERT INTO employees (
                organization_id, full_name, pin_lookup_hash, pin_hash
             ) VALUES (
                :organization_id, :full_name, :pin_lookup_hash, :pin_hash
             )'
        );
        $insert->execute([
            'organization_id' => $user['organization_id'],
            'full_name' => $name,
            'pin_lookup_hash' => $generated['lookup_hash'],
            'pin_hash' => $generated['pin_hash'],
        ]);
        $employeeId = (int) $pdo->lastInsertId();
        assign_employee_locations($pdo, $employeeId, $locationIds);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return [
        'employee' => [
            'id' => $employeeId,
            'full_name' => $name,
            'is_active' => true,
            'location_ids' => $locationIds,
        ],
        'temporary_pin' => $generated['pin'],
    ];
}

function assign_employee_locations(PDO $pdo, int $employeeId, array $locationIds): void
{
    $delete = $pdo->prepare('DELETE FROM employee_locations WHERE employee_id = :employee_id');
    $delete->execute(['employee_id' => $employeeId]);
    $insert = $pdo->prepare(
        'INSERT INTO employee_locations (employee_id, location_id)
         VALUES (:employee_id, :location_id)'
    );
    foreach ($locationIds as $locationId) {
        $insert->execute(['employee_id' => $employeeId, 'location_id' => $locationId]);
    }
}

function ensure_no_open_shift_at_removed_location(
    int $employeeId,
    array $newLocationIds,
    array $user
): void {
    $params = ['employee_id' => $employeeId];
    $sql = 'SELECT 1 FROM shifts
            WHERE employee_id = :employee_id AND clocked_out_at_utc IS NULL';
    if ($user['role'] !== 'admin') {
        $sql .= ' AND location_id IN (
                    SELECT location_id FROM admin_locations
                    WHERE admin_user_id = :admin_user_id
                  )';
        $params['admin_user_id'] = $user['id'];
    }
    if ($newLocationIds !== []) {
        $placeholders = [];
        foreach ($newLocationIds as $index => $locationId) {
            $key = 'new_location_' . $index;
            $placeholders[] = ':' . $key;
            $params[$key] = $locationId;
        }
        $sql .= ' AND location_id NOT IN (' . implode(',', $placeholders) . ')';
    }
    $sql .= ' LIMIT 1';
    $query = database()->prepare($sql);
    $query->execute($params);
    if ($query->fetchColumn() !== false) {
        throw new ApiException(
            409,
            'employee_has_open_shift',
            'An employee cannot be unassigned from a location with an open shift.'
        );
    }
}

function update_employee(int $employeeId, array $payload, array $user): array
{
    assert_employee_access($user, $employeeId);
    if (
        $user['role'] !== 'admin' &&
        (array_key_exists('full_name', $payload) || array_key_exists('is_active', $payload))
    ) {
        throw new ApiException(
            403,
            'forbidden',
            'Only admins can change an employee name or active status.'
        );
    }
    $sets = [];
    $params = ['id' => $employeeId];
    if (array_key_exists('full_name', $payload)) {
        $name = trim(is_string($payload['full_name']) ? $payload['full_name'] : '');
        if ($name === '' || strlen($name) > 160) {
            throw new ApiException(400, 'invalid_employee', 'Enter an employee name (up to 160 characters).');
        }
        $sets[] = 'full_name = :full_name';
        $params['full_name'] = $name;
    }
    if (array_key_exists('is_active', $payload)) {
        if (!is_bool($payload['is_active'])) {
            throw new ApiException(400, 'invalid_employee', 'The active status must be true or false.');
        }
        if (!$payload['is_active']) {
            $openShift = database()->prepare(
                'SELECT 1 FROM shifts
                 WHERE employee_id = :employee_id AND clocked_out_at_utc IS NULL
                 LIMIT 1'
            );
            $openShift->execute(['employee_id' => $employeeId]);
            if ($openShift->fetchColumn() !== false) {
                throw new ApiException(409, 'employee_has_open_shift', 'Clock out the employee before deactivating them.');
            }
        }
        $sets[] = 'is_active = :is_active';
        $params['is_active'] = $payload['is_active'] ? 1 : 0;
    }

    $locationIds = null;
    if (array_key_exists('location_ids', $payload)) {
        $locationIds = normalize_location_ids($payload['location_ids']);
        validate_employee_locations($locationIds, $user);
        ensure_no_open_shift_at_removed_location($employeeId, $locationIds, $user);
    }
    if ($sets === [] && $locationIds === null) {
        throw new ApiException(400, 'empty_update', 'Provide at least one employee field to update.');
    }

    $pdo = database();
    $pdo->beginTransaction();
    try {
        if (($payload['is_active'] ?? false) === true) {
            lock_organization((int) $user['organization_id']);
            $currentState = $pdo->prepare(
                'SELECT is_active FROM employees
                 WHERE id = :employee_id AND organization_id = :organization_id
                 FOR UPDATE'
            );
            $currentState->execute([
                'employee_id' => $employeeId,
                'organization_id' => $user['organization_id'],
            ]);
            $active = $currentState->fetchColumn();
            if ($active === false) {
                throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
            }
            if ((int) $active === 0) {
                assert_plan_capacity((int) $user['organization_id'], 'employees');
            }
        }
        if ($sets !== []) {
            $update = $pdo->prepare(
                'UPDATE employees SET ' . implode(', ', $sets)
                . ' WHERE id = :id AND organization_id = :organization_id'
            );
            $params['organization_id'] = $user['organization_id'];
            $update->execute($params);
        }
        if ($locationIds !== null) {
            update_employee_locations($pdo, $employeeId, $locationIds, $user);
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => 'updated'];
}

function reset_employee_pin(int $employeeId, array $user): array
{
    assert_employee_access($user, $employeeId);
    $pdo = database();
    $employee = $pdo->prepare(
        'SELECT id FROM employees WHERE id = :id AND organization_id = :organization_id'
    );
    $employee->execute([
        'id' => $employeeId,
        'organization_id' => $user['organization_id'],
    ]);
    if ($employee->fetchColumn() === false) {
        throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
    }
    $generated = generate_employee_pin($pdo);
    $update = $pdo->prepare(
        'UPDATE employees
         SET pin_lookup_hash = :pin_lookup_hash, pin_hash = :pin_hash
         WHERE id = :id AND organization_id = :organization_id'
    );
    $update->execute([
        'pin_lookup_hash' => $generated['lookup_hash'],
        'pin_hash' => $generated['pin_hash'],
        'id' => $employeeId,
        'organization_id' => $user['organization_id'],
    ]);
    return ['temporary_pin' => $generated['pin']];
}

function list_shifts(array $user): array
{
    $limit = 100;
    if (isset($_GET['limit']) && ctype_digit((string) $_GET['limit'])) {
        $limit = max(1, min(200, (int) $_GET['limit']));
    }
    $sql = 'SELECT s.id, s.employee_id, e.full_name AS employee_name,
                   s.location_id, l.name AS location_name,
                   l.timezone AS location_timezone,
                   s.clocked_in_at_utc, s.clocked_out_at_utc,
                   s.clock_in_accuracy_meters, s.clock_in_distance_meters,
                   s.clock_out_accuracy_meters, s.clock_out_distance_meters,
                   (SELECT e.validation_method FROM clock_events AS e
                    WHERE e.shift_id = s.id AND e.event_type = \'clocked_in\'
                    ORDER BY e.id LIMIT 1) AS clock_in_validation_method,
                   (SELECT e.validation_method FROM clock_events AS e
                    WHERE e.shift_id = s.id AND e.event_type = \'clocked_out\'
                    ORDER BY e.id DESC LIMIT 1) AS clock_out_validation_method
            FROM shifts AS s
            INNER JOIN employees AS e ON e.id = s.employee_id
            LEFT JOIN locations AS l ON l.id = s.location_id
            WHERE e.organization_id = :organization_id';
    $params = ['organization_id' => $user['organization_id']];
    if ($user['role'] !== 'admin') {
        $sql .= ' AND s.location_id IN (
                    SELECT location_id FROM admin_locations
                    WHERE admin_user_id = :admin_user_id
                  )';
        $params['admin_user_id'] = $user['id'];
    }
    if (isset($_GET['location_id'])) {
        if (!ctype_digit((string) $_GET['location_id']) || (int) $_GET['location_id'] < 1) {
            throw new ApiException(400, 'invalid_location', 'The location filter is invalid.');
        }
        $locationId = (int) $_GET['location_id'];
        assert_location_access($user, $locationId);
        $sql .= ' AND s.location_id = :location_id';
        $params['location_id'] = $locationId;
    }
    if (($_GET['status'] ?? '') === 'open') {
        $sql .= ' AND s.clocked_out_at_utc IS NULL';
    } elseif (($_GET['status'] ?? '') === 'closed') {
        $sql .= ' AND s.clocked_out_at_utc IS NOT NULL';
    } elseif (isset($_GET['status']) && $_GET['status'] !== 'all') {
        throw new ApiException(400, 'invalid_status', 'The shift status filter is invalid.');
    }
    $sql .= ' ORDER BY s.clocked_in_at_utc DESC LIMIT ' . $limit;
    $query = database()->prepare($sql);
    $query->execute($params);

    $now = new DateTimeImmutable('now', new DateTimeZone('UTC'));
    return array_map(
        static function (array $shift) use ($now): array {
            $clockIn = new DateTimeImmutable($shift['clocked_in_at_utc'], new DateTimeZone('UTC'));
            $clockOut = $shift['clocked_out_at_utc'] === null
                ? null
                : new DateTimeImmutable($shift['clocked_out_at_utc'], new DateTimeZone('UTC'));
            $end = $clockOut ?? $now;
            $timezone = new DateTimeZone($shift['location_timezone'] ?? 'UTC');
            $clockInLocal = $clockIn->setTimezone($timezone);
            $clockOutLocal = $clockOut?->setTimezone($timezone);
            return [
                'id' => (int) $shift['id'],
                'employee_id' => (int) $shift['employee_id'],
                'employee_name' => $shift['employee_name'],
                'location_id' => $shift['location_id'] === null ? null : (int) $shift['location_id'],
                'location_name' => $shift['location_name'] ?? 'Unassigned / legacy',
                'timezone' => $shift['location_timezone'] ?? 'UTC',
                'clocked_in_at_utc' => $clockIn->format('Y-m-d\TH:i:s\Z'),
                'clocked_out_at_utc' => $clockOut?->format('Y-m-d\TH:i:s\Z'),
                'clocked_in_at_local' => $clockInLocal->format('Y-m-d H:i T'),
                'clocked_out_at_local' => $clockOutLocal?->format('Y-m-d H:i T'),
                'clocked_in_at_edit' => $clockInLocal->format(DateTimeInterface::ATOM),
                'clocked_out_at_edit' => $clockOutLocal?->format(DateTimeInterface::ATOM),
                'hours_worked' => round(max(0, $end->getTimestamp() - $clockIn->getTimestamp()) / 3600, 2),
                'clock_in_accuracy_meters' => $shift['clock_in_accuracy_meters'] === null
                    ? null
                    : (float) $shift['clock_in_accuracy_meters'],
                'clock_in_distance_meters' => $shift['clock_in_distance_meters'] === null
                    ? null
                    : (float) $shift['clock_in_distance_meters'],
                'clock_out_accuracy_meters' => $shift['clock_out_accuracy_meters'] === null
                    ? null
                    : (float) $shift['clock_out_accuracy_meters'],
                'clock_out_distance_meters' => $shift['clock_out_distance_meters'] === null
                    ? null
                    : (float) $shift['clock_out_distance_meters'],
                'clock_in_validation_method' => $shift['clock_in_validation_method'] ?? 'geofence',
                'clock_out_validation_method' => $shift['clock_out_validation_method'] ?? null,
            ];
        },
        $query->fetchAll()
    );
}

function parse_admin_datetime(
    mixed $value,
    string $field,
    ?string $timezone = null
): ?string
{
    if ($value === null) {
        return null;
    }
    if (!is_string($value)) {
        throw new ApiException(
            400,
            'invalid_datetime',
            "The {$field} time is invalid."
        );
    }
    try {
        $hasOffset = preg_match('/(?:Z|[+-]\d{2}:\d{2})$/i', $value) === 1;
        if ($hasOffset) {
            $datetime = new DateTimeImmutable($value);
        } elseif (
            $timezone !== null &&
            preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/', $value) === 1
        ) {
            $datetime = new DateTimeImmutable($value, new DateTimeZone($timezone));
        } else {
            throw new RuntimeException('A timezone is required.');
        }
        $parseErrors = DateTimeImmutable::getLastErrors();
        if (
            $parseErrors !== false &&
            ($parseErrors['warning_count'] > 0 || $parseErrors['error_count'] > 0)
        ) {
            throw new RuntimeException('Invalid date-time value.');
        }
        return $datetime->setTimezone(new DateTimeZone('UTC'))
            ->format('Y-m-d H:i:s');
    } catch (Throwable) {
        throw new ApiException(400, 'invalid_datetime', "The {$field} time is invalid.");
    }
}

function assert_shift_access(array $user, int $shiftId, bool $forUpdate = false): array
{
    $sql =
        'SELECT s.id, s.location_id, s.employee_id, s.clocked_in_at_utc,
                s.clocked_out_at_utc, s.break_tracking_complete,
                l.timezone AS location_timezone
         FROM shifts AS s
         INNER JOIN employees AS e ON e.id = s.employee_id
         LEFT JOIN locations AS l ON l.id = s.location_id
         WHERE s.id = :id AND e.organization_id = :organization_id';
    if ($forUpdate) {
        $sql .= ' FOR UPDATE';
    }
    $query = database()->prepare($sql);
    $query->execute([
        'id' => $shiftId,
        'organization_id' => $user['organization_id'],
    ]);
    $shift = $query->fetch();
    if ($shift === false) {
        throw new ApiException(404, 'shift_not_found', 'The shift was not found.');
    }
    if ($user['role'] !== 'admin' && $shift['location_id'] === null) {
        throw new ApiException(403, 'forbidden', 'You do not have access to this legacy shift.');
    }
    if ($shift['location_id'] !== null) {
        assert_location_access($user, (int) $shift['location_id']);
    }
    return $shift;
}

function adjust_shift(int $shiftId, array $payload, array $user): array
{
    $reason = trim(is_string($payload['reason'] ?? null) ? $payload['reason'] : '');
    if (strlen($reason) < 5 || strlen($reason) > 500) {
        throw new ApiException(400, 'invalid_reason', 'Provide a correction reason between 5 and 500 characters.');
    }
    if (!array_key_exists('clocked_out_at', $payload)) {
        throw new ApiException(400, 'invalid_datetime', 'Clock-out must be provided as a time or null.');
    }
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $shift = assert_shift_access($user, $shiftId, forUpdate: true);
        $timezone = is_string($shift['location_timezone'] ?? null)
            ? $shift['location_timezone']
            : 'UTC';
        $newClockIn = parse_admin_datetime(
            $payload['clocked_in_at'] ?? null,
            'clock-in',
            $timezone
        );
        $newClockOut = parse_admin_datetime(
            $payload['clocked_out_at'],
            'clock-out',
            $timezone
        );
        if ($newClockIn === null) {
            throw new ApiException(400, 'invalid_datetime', 'Clock-in time is required.');
        }
        if ($newClockOut !== null && $newClockOut <= $newClockIn) {
            throw new ApiException(400, 'invalid_datetime', 'Clock-out must be later than clock-in.');
        }
        $breakConflict = $pdo->prepare(
            'SELECT 1 FROM shift_breaks
             WHERE shift_id = :shift_id
               AND (
                   started_at_utc < :new_clock_in
                   OR (
                       :clock_out_is_set = 1
                       AND (
                           ended_at_utc IS NULL
                           OR ended_at_utc > :new_clock_out
                       )
                   )
               )
             LIMIT 1'
        );
        $breakConflict->execute([
            'shift_id' => $shiftId,
            'new_clock_in' => $newClockIn,
            'clock_out_is_set' => $newClockOut === null ? 0 : 1,
            'new_clock_out' => $newClockOut ?? '9999-12-31 23:59:59',
        ]);
        if ($breakConflict->fetchColumn() !== false) {
            throw new ApiException(
                409,
                'shift_break_outside_shift',
                'Adjust break times before moving the shift boundaries.'
            );
        }

        $audit = $pdo->prepare(
            'INSERT INTO shift_adjustments (
                shift_id, admin_user_id, reason, old_clocked_in_at_utc,
                old_clocked_out_at_utc, new_clocked_in_at_utc, new_clocked_out_at_utc
             ) VALUES (
                :shift_id, :admin_user_id, :reason, :old_clock_in,
                :old_clock_out, :new_clock_in, :new_clock_out
             )'
        );
        $audit->execute([
            'shift_id' => $shiftId,
            'admin_user_id' => $user['id'],
            'reason' => $reason,
            'old_clock_in' => $shift['clocked_in_at_utc'],
            'old_clock_out' => $shift['clocked_out_at_utc'],
            'new_clock_in' => $newClockIn,
            'new_clock_out' => $newClockOut,
        ]);
        $update = $pdo->prepare(
            'UPDATE shifts
             SET clocked_in_at_utc = :clocked_in_at_utc,
                 clocked_out_at_utc = :clocked_out_at_utc
             WHERE id = :id'
        );
        $update->execute([
            'clocked_in_at_utc' => $newClockIn,
            'clocked_out_at_utc' => $newClockOut,
            'id' => $shiftId,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => 'adjusted'];
}

function list_shift_adjustments(int $shiftId, array $user): array
{
    assert_shift_access($user, $shiftId);
    $query = database()->prepare(
        'SELECT sa.id, sa.reason, sa.old_clocked_in_at_utc,
                sa.old_clocked_out_at_utc, sa.new_clocked_in_at_utc,
                sa.new_clocked_out_at_utc, sa.created_at_utc,
                u.email AS changed_by
         FROM shift_adjustments AS sa
         INNER JOIN admin_users AS u ON u.id = sa.admin_user_id
         WHERE sa.shift_id = :shift_id
         ORDER BY sa.created_at_utc DESC'
    );
    $query->execute(['shift_id' => $shiftId]);
    return $query->fetchAll();
}
