<?php

declare(strict_types=1);

function handle_employee_request(string $path, string $method): ?array
{
    if (!str_starts_with($path, '/employee/')) {
        return null;
    }

    if ($path === '/employee/auth/login' && $method === 'POST') {
        return ['status' => 200, 'body' => employee_login(read_json_request())];
    }

    $auth = authenticate_employee();
    $account = $auth['account'];

    if ($path === '/employee/auth/me' && $method === 'GET') {
        return [
            'status' => 200,
            'body' => employee_user_payload($account, $auth['must_change_password']),
        ];
    }
    if ($path === '/employee/auth/logout' && $method === 'POST') {
        $revoke = database()->prepare(
            'UPDATE employee_sessions
             SET revoked_at_utc = UTC_TIMESTAMP(6)
             WHERE id = :session_id AND revoked_at_utc IS NULL'
        );
        $revoke->execute(['session_id' => $auth['session_id']]);
        return ['status' => 200, 'body' => ['status' => 'signed_out']];
    }
    if ($path === '/employee/auth/change-password' && $method === 'POST') {
        return [
            'status' => 200,
            'body' => employee_change_password(
                read_json_request(),
                $auth['account'],
                $auth['session_id']
            ),
        ];
    }

    if ($auth['must_change_password']) {
        throw new ApiException(
            403,
            'password_change_required',
            'Change your temporary password before continuing.'
        );
    }

    if ($path === '/employee/shifts' && $method === 'GET') {
        return [
            'status' => 200,
            'body' => ['shifts' => list_employee_shifts((int) $account['employee_id'])],
        ];
    }
    if ($path === '/employee/calendar' && $method === 'GET') {
        return [
            'status' => 200,
            'body' => employee_calendar((int) $account['employee_id']),
        ];
    }
    if ($path === '/employee/leave-requests' && $method === 'GET') {
        return [
            'status' => 200,
            'body' => ['leave_requests' => list_employee_leave_requests((int) $account['employee_id'])],
        ];
    }
    if ($path === '/employee/leave-requests' && $method === 'POST') {
        return [
            'status' => 201,
            'body' => create_employee_leave_request(
                read_json_request(),
                (int) $account['employee_id']
            ),
        ];
    }
    if (preg_match('#^/employee/leave-requests/(\d+)/cancel$#', $path, $matches) === 1 && $method === 'POST') {
        return [
            'status' => 200,
            'body' => cancel_employee_leave_request(
                (int) $matches[1],
                (int) $account['employee_id']
            ),
        ];
    }

    throw new ApiException(404, 'not_found', 'The requested employee endpoint was not found.');
}

function employee_login(array $payload): array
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

    enforce_employee_login_rate_limit();
    $query = database()->prepare(
        'SELECT a.id AS account_id, a.employee_id, a.email, a.password_hash,
                a.must_change_password, e.full_name
         FROM employee_portal_accounts AS a
         INNER JOIN employees AS e ON e.id = a.employee_id
         WHERE a.email = :email AND a.is_active = 1 AND e.is_active = 1'
    );
    $query->execute(['email' => $email]);
    $account = $query->fetch();
    if ($account === false || !password_verify($password, $account['password_hash'])) {
        throw new ApiException(401, 'invalid_credentials', 'The email or password is incorrect.');
    }

    $token = rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
    $expiresAt = time() + 8 * 60 * 60;
    $session = database()->prepare(
        'INSERT INTO employee_sessions (
            employee_portal_account_id, token_hash, expires_at_utc
         ) VALUES (:account_id, :token_hash, :expires_at_utc)'
    );
    $session->execute([
        'account_id' => $account['account_id'],
        'token_hash' => hash('sha256', $token),
        'expires_at_utc' => gmdate('Y-m-d H:i:s', $expiresAt),
    ]);
    database()->exec(
        'DELETE FROM employee_sessions
         WHERE expires_at_utc < UTC_TIMESTAMP() - INTERVAL 30 DAY
            OR revoked_at_utc < UTC_TIMESTAMP() - INTERVAL 30 DAY'
    );

    return [
        'token' => $token,
        'expires_at' => gmdate('Y-m-d\TH:i:s\Z', $expiresAt),
        'user' => employee_user_payload(
            $account,
            (bool) $account['must_change_password']
        ),
    ];
}

function authenticate_employee(): array
{
    $authorization = $_SERVER['HTTP_AUTHORIZATION']
        ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
        ?? '';
    if (
        !is_string($authorization) ||
        preg_match('/^Bearer ([A-Za-z0-9_-]+)$/', $authorization, $matches) !== 1
    ) {
        throw new ApiException(401, 'authentication_required', 'Sign in to continue.');
    }

    $query = database()->prepare(
        'SELECT s.id AS session_id, a.id AS account_id, a.employee_id,
                a.email, a.password_hash, a.must_change_password, e.full_name
         FROM employee_sessions AS s
         INNER JOIN employee_portal_accounts AS a
             ON a.id = s.employee_portal_account_id
         INNER JOIN employees AS e ON e.id = a.employee_id
         WHERE s.token_hash = :token_hash
           AND s.revoked_at_utc IS NULL
           AND s.expires_at_utc > UTC_TIMESTAMP(6)
           AND a.is_active = 1 AND e.is_active = 1'
    );
    $query->execute(['token_hash' => hash('sha256', $matches[1])]);
    $account = $query->fetch();
    if ($account === false) {
        throw new ApiException(401, 'session_expired', 'Your session expired. Sign in again.');
    }

    $touch = database()->prepare(
        'UPDATE employee_sessions
         SET last_used_at_utc = UTC_TIMESTAMP(6)
         WHERE id = :session_id'
    );
    $touch->execute(['session_id' => $account['session_id']]);

    return [
        'session_id' => (int) $account['session_id'],
        'account' => $account,
        'must_change_password' => (bool) $account['must_change_password'],
    ];
}

function employee_user_payload(array $account, bool $mustChangePassword): array
{
    $query = database()->prepare(
        'SELECT l.id, l.name, l.address, l.timezone, l.jurisdiction
         FROM employee_locations AS el
         INNER JOIN locations AS l ON l.id = el.location_id
        INNER JOIN employees AS e
          ON e.id = el.employee_id AND e.organization_id = l.organization_id
         WHERE el.employee_id = :employee_id AND l.is_active = 1
         ORDER BY l.name'
    );
    $query->execute(['employee_id' => $account['employee_id']]);
    $currentDate = (new DateTimeImmutable(
        'now',
        new DateTimeZone('America/Toronto')
    ))->format('Y-m-d');
    $compensation = active_employee_compensation(
        (int) $account['employee_id'],
        $currentDate
    );

    return [
        'id' => (int) $account['employee_id'],
        'full_name' => $account['full_name'],
        'email' => $account['email'],
        'must_change_password' => $mustChangePassword,
        'locations' => array_map(
            static fn (array $location): array => [
                'id' => (int) $location['id'],
                'name' => $location['name'],
                'address' => $location['address'],
                'timezone' => $location['timezone'],
                'jurisdiction' => $location['jurisdiction'],
            ],
            $query->fetchAll()
        ),
        'compensation' => $compensation === null
            ? null
            : [
                'compensation_type' => $compensation['compensation_type'],
                'gross_amount' => $compensation['gross_amount'],
                'hourly_equivalent' => $compensation['hourly_equivalent'],
                'standard_weekly_hours' => $compensation['standard_weekly_hours'],
                'currency' => 'CAD',
            ],
    ];
}

function employee_change_password(
    array $payload,
    array $account,
    int $sessionId
): array {
    $currentPassword = $payload['current_password'] ?? null;
    $newPassword = $payload['new_password'] ?? null;
    if (!is_string($currentPassword) || !is_string($newPassword)) {
        throw new ApiException(400, 'invalid_password', 'Enter your current and new password.');
    }
    if (strlen($newPassword) < 12 || strlen($newPassword) > 1024) {
        throw new ApiException(
            400,
            'invalid_password',
            'Your new password must be at least 12 characters.'
        );
    }
    if (hash_equals($currentPassword, $newPassword)) {
        throw new ApiException(
            400,
            'password_unchanged',
            'Choose a new password different from your current password.'
        );
    }
    if (!password_verify($currentPassword, $account['password_hash'])) {
        throw new ApiException(401, 'invalid_password', 'Your current password is incorrect.');
    }

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $update = $pdo->prepare(
            'UPDATE employee_portal_accounts
             SET password_hash = :password_hash, must_change_password = 0
             WHERE id = :account_id AND is_active = 1'
        );
        $update->execute([
            'password_hash' => password_hash($newPassword, PASSWORD_DEFAULT),
            'account_id' => $account['account_id'],
        ]);
        if ($update->rowCount() !== 1) {
            throw new ApiException(
                401,
                'session_expired',
                'Your session expired. Sign in again.'
            );
        }
        $revokeOtherSessions = $pdo->prepare(
            'UPDATE employee_sessions
             SET revoked_at_utc = UTC_TIMESTAMP(6)
             WHERE employee_portal_account_id = :account_id
               AND id <> :session_id AND revoked_at_utc IS NULL'
        );
        $revokeOtherSessions->execute([
            'account_id' => $account['account_id'],
            'session_id' => $sessionId,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => 'password_changed'];
}

function enforce_employee_login_rate_limit(): void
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
        'INSERT INTO employee_login_attempts (ip_hash, window_start_utc, attempt_count)
         VALUES (:ip_hash, :window_start_utc, 1)
         ON DUPLICATE KEY UPDATE attempt_count = attempt_count + 1'
    );
    $upsert->execute(['ip_hash' => $ipHash, 'window_start_utc' => $windowStart]);
    $countQuery = $pdo->prepare(
        'SELECT attempt_count
         FROM employee_login_attempts
         WHERE ip_hash = :ip_hash AND window_start_utc = :window_start_utc'
    );
    $countQuery->execute(['ip_hash' => $ipHash, 'window_start_utc' => $windowStart]);
    if ((int) $countQuery->fetchColumn() > 10) {
        throw new ApiException(429, 'too_many_attempts', 'Too many sign-in attempts. Try again later.');
    }
    $pdo->exec(
        'DELETE FROM employee_login_attempts
         WHERE window_start_utc < UTC_TIMESTAMP() - INTERVAL 1 DAY'
    );
}

function generate_employee_portal_password(): string
{
    return rtrim(strtr(base64_encode(random_bytes(24)), '+/', '-_'), '=');
}

function create_employee_portal_account(
    int $employeeId,
    array $payload,
    array $admin
): array {
    assert_employee_access($admin, $employeeId);
    $email = $payload['email'] ?? null;
    if (!is_string($email) || strlen($email) > 254) {
        throw new ApiException(400, 'invalid_email', 'Enter a valid employee email address.');
    }
    $email = strtolower(trim($email));
    if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        throw new ApiException(400, 'invalid_email', 'Enter a valid employee email address.');
    }

    $pdo = database();
    $employeeQuery = $pdo->prepare(
        'SELECT id, is_active FROM employees WHERE id = :employee_id'
    );
    $employeeQuery->execute(['employee_id' => $employeeId]);
    $employee = $employeeQuery->fetch();
    if ($employee === false || !(bool) $employee['is_active']) {
        throw new ApiException(404, 'employee_not_found', 'The active employee was not found.');
    }

    $existingAccount = $pdo->prepare(
        'SELECT 1 FROM employee_portal_accounts
         WHERE employee_id = :employee_id'
    );
    $existingAccount->execute(['employee_id' => $employeeId]);
    if ($existingAccount->fetchColumn() !== false) {
        throw new ApiException(409, 'portal_account_exists', 'This employee already has portal access.');
    }
    $existingEmail = $pdo->prepare(
        'SELECT 1 FROM employee_portal_accounts WHERE email = :email'
    );
    $existingEmail->execute(['email' => $email]);
    if ($existingEmail->fetchColumn() !== false) {
        throw new ApiException(409, 'email_in_use', 'That email is already used by another employee account.');
    }

    $temporaryPassword = generate_employee_portal_password();
    try {
        $insert = $pdo->prepare(
            'INSERT INTO employee_portal_accounts (
                employee_id, email, password_hash, must_change_password
             ) VALUES (
                :employee_id, :email, :password_hash, 1
             )'
        );
        $insert->execute([
            'employee_id' => $employeeId,
            'email' => $email,
            'password_hash' => password_hash($temporaryPassword, PASSWORD_DEFAULT),
        ]);
    } catch (PDOException $error) {
        if ($error->getCode() === '23000') {
            throw new ApiException(409, 'email_in_use', 'That email or employee already has a portal account.');
        }
        throw $error;
    }

    return [
        'email' => $email,
        'temporary_password' => $temporaryPassword,
        'must_change_password' => true,
    ];
}

function reset_employee_portal_password(int $employeeId, array $admin): array
{
    assert_employee_access($admin, $employeeId);
    $pdo = database();
    $query = $pdo->prepare(
        'SELECT a.id
         FROM employee_portal_accounts AS a
         INNER JOIN employees AS e ON e.id = a.employee_id
         WHERE a.employee_id = :employee_id AND a.is_active = 1'
    );
    $query->execute(['employee_id' => $employeeId]);
    $accountId = $query->fetchColumn();
    if ($accountId === false) {
        throw new ApiException(404, 'portal_account_not_found', 'This employee does not have an active portal account.');
    }

    $temporaryPassword = generate_employee_portal_password();
    $pdo->beginTransaction();
    try {
        $update = $pdo->prepare(
            'UPDATE employee_portal_accounts
             SET password_hash = :password_hash, must_change_password = 1
             WHERE id = :account_id'
        );
        $update->execute([
            'password_hash' => password_hash($temporaryPassword, PASSWORD_DEFAULT),
            'account_id' => $accountId,
        ]);
        $revoke = $pdo->prepare(
            'UPDATE employee_sessions
             SET revoked_at_utc = UTC_TIMESTAMP(6)
             WHERE employee_portal_account_id = :account_id
               AND revoked_at_utc IS NULL'
        );
        $revoke->execute(['account_id' => $accountId]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return [
        'temporary_password' => $temporaryPassword,
        'must_change_password' => true,
    ];
}

function list_employee_shifts(int $employeeId): array
{
    $limit = 100;
    if (isset($_GET['limit']) && ctype_digit((string) $_GET['limit'])) {
        $limit = max(1, min(200, (int) $_GET['limit']));
    }
    $query = database()->prepare(
        'SELECT s.id, s.clocked_in_at_utc, s.clocked_out_at_utc,
                s.location_id, l.name AS location_name,
                COALESCE(l.timezone, \'America/Toronto\') AS timezone
         FROM shifts AS s
         LEFT JOIN locations AS l ON l.id = s.location_id
         WHERE s.employee_id = :employee_id
         ORDER BY s.clocked_in_at_utc DESC
         LIMIT ' . $limit
    );
    $query->execute(['employee_id' => $employeeId]);
    $now = new DateTimeImmutable('now', new DateTimeZone('UTC'));

    return array_map(
        static function (array $shift) use ($now): array {
            $timezone = new DateTimeZone($shift['timezone']);
            $clockIn = new DateTimeImmutable(
                $shift['clocked_in_at_utc'],
                new DateTimeZone('UTC')
            );
            $clockOut = $shift['clocked_out_at_utc'] === null
                ? null
                : new DateTimeImmutable(
                    $shift['clocked_out_at_utc'],
                    new DateTimeZone('UTC')
                );
            $end = $clockOut ?? $now;
            return [
                'id' => (int) $shift['id'],
                'location_name' => $shift['location_name'] ?? 'Historical shift',
                'timezone' => $shift['timezone'],
                'clocked_in_at_utc' => $clockIn->format('Y-m-d\TH:i:s\Z'),
                'clocked_out_at_utc' => $clockOut?->format('Y-m-d\TH:i:s\Z'),
                'clocked_in_at_local' => $clockIn->setTimezone($timezone)->format('Y-m-d H:i T'),
                'clocked_out_at_local' => $clockOut?->setTimezone($timezone)->format('Y-m-d H:i T'),
                'hours_worked' => round(
                    max(0, $end->getTimestamp() - $clockIn->getTimestamp()) / 3600,
                    2
                ),
            ];
        },
        $query->fetchAll()
    );
}
