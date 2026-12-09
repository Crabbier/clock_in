<?php

declare(strict_types=1);

function handle_developer_request(string $path, string $method): ?array
{
    if (!str_starts_with($path, '/developer/')) {
        return null;
    }

    if ($path === '/developer/auth/login' && $method === 'POST') {
        return ['status' => 200, 'body' => developer_login(read_json_request())];
    }
    if ($path === '/developer/invitations/accept' && $method === 'POST') {
        return ['status' => 200, 'body' => accept_organization_invitation(read_json_request())];
    }

    $auth = authenticate_developer();
    if ($path === '/developer/auth/me' && $method === 'GET') {
        return ['status' => 200, 'body' => ['user' => $auth['user']]];
    }
    if ($path === '/developer/auth/logout' && $method === 'POST') {
        $revoke = database()->prepare(
            'UPDATE developer_sessions
             SET revoked_at_utc = UTC_TIMESTAMP(6)
             WHERE id = :session_id AND revoked_at_utc IS NULL'
        );
        $revoke->execute(['session_id' => $auth['session_id']]);
        return ['status' => 200, 'body' => ['status' => 'signed_out']];
    }
    if ($path === '/developer/plans' && $method === 'GET') {
        return ['status' => 200, 'body' => ['plans' => developer_list_plans()]];
    }
    if ($path === '/developer/plans' && $method === 'POST') {
        return ['status' => 201, 'body' => ['plan' => developer_create_plan(read_json_request())]];
    }
    if (preg_match('#^/developer/plans/(\d+)$#', $path, $matches) === 1 && $method === 'PATCH') {
        return [
            'status' => 200,
            'body' => ['plan' => developer_update_plan((int) $matches[1], read_json_request())],
        ];
    }
    if ($path === '/developer/organizations' && $method === 'GET') {
        return ['status' => 200, 'body' => ['organizations' => developer_list_organizations()]];
    }
    if ($path === '/developer/organizations' && $method === 'POST') {
        $result = developer_create_organization(read_json_request());
        return [
            'status' => 201,
            'body' => [
                'organization' => $result['organization'],
                'invitation_email_sent' => $result['invitation_email_sent'],
            ],
        ];
    }
    if (
        preg_match(
            '#^/developer/organizations/(\d+)/subscription$#',
            $path,
            $matches
        ) === 1 && $method === 'PATCH'
    ) {
        return [
            'status' => 200,
            'body' => [
                'subscription' => developer_update_subscription(
                    (int) $matches[1],
                    read_json_request()
                ),
            ],
        ];
    }
    if (
        preg_match(
            '#^/developer/organizations/(\d+)/owner-invitation/resend$#',
            $path,
            $matches
        ) === 1 && $method === 'POST'
    ) {
        return [
            'status' => 200,
            'body' => [
                'invitation_email_sent' => resend_owner_invitation((int) $matches[1]),
            ],
        ];
    }

    throw new ApiException(404, 'not_found', 'The requested developer endpoint was not found.');
}

function developer_login(array $payload): array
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

    enforce_developer_login_rate_limit();
    $query = database()->prepare(
        'SELECT id, email, password_hash
         FROM developer_users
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
        'INSERT INTO developer_sessions (developer_user_id, token_hash, expires_at_utc)
         VALUES (:developer_user_id, :token_hash, :expires_at_utc)'
    );
    $session->execute([
        'developer_user_id' => $account['id'],
        'token_hash' => hash('sha256', $token),
        'expires_at_utc' => gmdate('Y-m-d H:i:s', $expiresAt),
    ]);

    return [
        'token' => $token,
        'expires_at' => gmdate('Y-m-d\TH:i:s\Z', $expiresAt),
        'user' => ['id' => (int) $account['id'], 'email' => $account['email']],
    ];
}

function authenticate_developer(): array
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
        'SELECT s.id AS session_id, u.id, u.email
         FROM developer_sessions AS s
         INNER JOIN developer_users AS u ON u.id = s.developer_user_id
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
        'UPDATE developer_sessions SET last_used_at_utc = UTC_TIMESTAMP(6)
         WHERE id = :session_id'
    );
    $touch->execute(['session_id' => $account['session_id']]);

    return [
        'session_id' => (int) $account['session_id'],
        'user' => ['id' => (int) $account['id'], 'email' => $account['email']],
    ];
}

function enforce_developer_login_rate_limit(): void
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
        'INSERT INTO developer_login_attempts (ip_hash, window_start_utc, attempt_count)
         VALUES (:ip_hash, :window_start_utc, 1)
         ON DUPLICATE KEY UPDATE attempt_count = attempt_count + 1'
    );
    $upsert->execute(['ip_hash' => $ipHash, 'window_start_utc' => $windowStart]);
    $query = $pdo->prepare(
        'SELECT attempt_count FROM developer_login_attempts
         WHERE ip_hash = :ip_hash AND window_start_utc = :window_start_utc'
    );
    $query->execute(['ip_hash' => $ipHash, 'window_start_utc' => $windowStart]);
    if ((int) $query->fetchColumn() > 10) {
        throw new ApiException(429, 'too_many_attempts', 'Too many sign-in attempts. Try again later.');
    }
    $pdo->exec(
        'DELETE FROM developer_login_attempts
         WHERE window_start_utc < UTC_TIMESTAMP() - INTERVAL 1 DAY'
    );
}

function developer_list_plans(): array
{
    $rows = database()->query(
        'SELECT id, code, name, max_locations, max_active_employees,
                monthly_price_cents, currency_code, is_active
         FROM plan_catalog ORDER BY id'
    )->fetchAll();
    foreach ($rows as &$row) {
        $row['feature_codes'] = developer_plan_feature_codes((int) $row['id']);
    }
    unset($row);
    return array_map('developer_plan_payload', $rows);
}

function developer_supported_plan_features(): array
{
    return [
        'location_verification' => 'GPS location verification',
        'schedule_calendar' => 'Admin schedule calendar',
        'daily_gross_estimates' => 'Daily gross estimates',
        'payroll_export' => 'Payroll period approval and export',
        'clock_in_photos' => 'Clock-in photo verification',
    ];
}

function developer_plan_feature_codes(int $planId): array
{
    $query = database()->prepare(
        'SELECT feature_code
         FROM plan_feature_entitlements
         WHERE plan_id = :plan_id AND is_enabled = 1
         ORDER BY feature_code'
    );
    $query->execute(['plan_id' => $planId]);
    return array_map('strval', $query->fetchAll(PDO::FETCH_COLUMN));
}

function developer_plan_payload(array $plan): array
{
    return [
        'id' => (int) $plan['id'],
        'code' => $plan['code'],
        'name' => $plan['name'],
        'max_locations' => $plan['max_locations'] === null ? null : (int) $plan['max_locations'],
        'max_active_employees' => $plan['max_active_employees'] === null
            ? null
            : (int) $plan['max_active_employees'],
        'monthly_price_cents' => $plan['monthly_price_cents'] === null
            ? null
            : (int) $plan['monthly_price_cents'],
        'currency_code' => $plan['currency_code'],
        'is_active' => (bool) $plan['is_active'],
        'feature_codes' => $plan['feature_codes'] ?? [],
    ];
}

function validate_developer_plan(array $payload, ?array $existing = null): array
{
    $values = [];
    foreach (['code', 'name', 'max_locations', 'max_active_employees', 'monthly_price_cents', 'currency_code', 'is_active'] as $field) {
        $values[$field] = array_key_exists($field, $payload)
            ? $payload[$field]
            : ($existing[$field] ?? null);
    }
    $featureCodes = array_key_exists('feature_codes', $payload)
        ? $payload['feature_codes']
        : ($existing['feature_codes'] ?? []);
    if (!is_array($featureCodes) || count($featureCodes) > count(developer_supported_plan_features())) {
        throw new ApiException(400, 'invalid_plan', 'Choose supported plan features.');
    }
    $supportedFeatures = developer_supported_plan_features();
    $normalizedFeatureCodes = [];
    foreach ($featureCodes as $featureCode) {
        if (!is_string($featureCode) || !isset($supportedFeatures[$featureCode])) {
            throw new ApiException(400, 'invalid_plan', 'Choose supported plan features.');
        }
        if (in_array($featureCode, $normalizedFeatureCodes, true)) {
            throw new ApiException(400, 'invalid_plan', 'Plan features must be unique.');
        }
        $normalizedFeatureCodes[] = $featureCode;
    }
    sort($normalizedFeatureCodes);
    if (
        !is_string($values['code']) ||
        preg_match('/^[a-z0-9][a-z0-9_-]{0,63}$/', $values['code']) !== 1
    ) {
        throw new ApiException(400, 'invalid_plan', 'Plan code must be a lowercase identifier.');
    }
    if (
        !is_string($values['name']) ||
        trim($values['name']) === '' ||
        strlen(trim($values['name'])) > 120
    ) {
        throw new ApiException(400, 'invalid_plan', 'Enter a plan name up to 120 characters.');
    }
    $values['name'] = trim($values['name']);
    foreach (['max_locations', 'max_active_employees'] as $field) {
        if (
            $values[$field] !== null &&
            (!is_int($values[$field]) && !(is_string($values[$field]) && ctype_digit($values[$field])))
        ) {
            throw new ApiException(400, 'invalid_plan', 'Plan limits must be non-negative integers or null.');
        }
        if ($values[$field] !== null) {
            $values[$field] = filter_var($values[$field], FILTER_VALIDATE_INT);
            if ($values[$field] === false || $values[$field] < 0 || $values[$field] > 4294967295) {
                throw new ApiException(400, 'invalid_plan', 'Plan limits must be non-negative integers or null.');
            }
        }
    }
    $price = $values['monthly_price_cents'];
    if ($price !== null) {
        if (
            (!is_int($price) && !(is_string($price) && ctype_digit($price))) ||
            filter_var($price, FILTER_VALIDATE_INT) === false ||
            (int) $price < 0
        ) {
            throw new ApiException(400, 'invalid_plan', 'Monthly price must be a non-negative integer in cents or null.');
        }
        $values['monthly_price_cents'] = (int) $price;
    }
    if (
        !is_string($values['currency_code']) ||
        preg_match('/^[A-Z]{3}$/', $values['currency_code']) !== 1
    ) {
        throw new ApiException(400, 'invalid_plan', 'Currency code must be three uppercase letters.');
    }
    if (!is_bool($values['is_active']) && !in_array($values['is_active'], [0, 1], true)) {
        throw new ApiException(400, 'invalid_plan', 'Plan is_active must be a boolean.');
    }
    $values['is_active'] = (bool) $values['is_active'];
    $values['feature_codes'] = $normalizedFeatureCodes;
    return $values;
}

function developer_save_plan_features(PDO $pdo, int $planId, array $featureCodes): void
{
    $delete = $pdo->prepare(
        'DELETE FROM plan_feature_entitlements WHERE plan_id = :plan_id'
    );
    $delete->execute(['plan_id' => $planId]);

    $insert = $pdo->prepare(
        'INSERT INTO plan_feature_entitlements (plan_id, feature_code, is_enabled)
         VALUES (:plan_id, :feature_code, 1)'
    );
    foreach ($featureCodes as $featureCode) {
        $insert->execute([
            'plan_id' => $planId,
            'feature_code' => $featureCode,
        ]);
    }
}

function developer_create_plan(array $payload): array
{
    $plan = validate_developer_plan($payload);
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $insert = $pdo->prepare(
            'INSERT INTO plan_catalog (
                code, name, max_locations, max_active_employees,
                monthly_price_cents, currency_code, is_active
             ) VALUES (
                :code, :name, :max_locations, :max_active_employees,
                :monthly_price_cents, :currency_code, :is_active
             )'
        );
        $insertValues = $plan;
        unset($insertValues['feature_codes']);
        $insert->execute($insertValues);
        $plan['id'] = (int) $pdo->lastInsertId();
        developer_save_plan_features($pdo, $plan['id'], $plan['feature_codes']);
        $pdo->commit();
    } catch (PDOException $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        if ($error->getCode() === '23000') {
            throw new ApiException(409, 'plan_code_exists', 'A plan with that code already exists.');
        }
        throw $error;
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return developer_plan_payload($plan);
}

function developer_update_plan(int $planId, array $payload): array
{
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $query = $pdo->prepare(
            'SELECT id, code, name, max_locations, max_active_employees,
                    monthly_price_cents, currency_code, is_active
             FROM plan_catalog WHERE id = :id FOR UPDATE'
        );
        $query->execute(['id' => $planId]);
        $existing = $query->fetch();
        if ($existing === false) {
            throw new ApiException(404, 'plan_not_found', 'The plan was not found.');
        }
        $existing['feature_codes'] = developer_plan_feature_codes($planId);
        $plan = validate_developer_plan($payload, $existing);
        if ($plan['code'] !== $existing['code']) {
            $referenced = $pdo->prepare(
                'SELECT 1 FROM organization_subscriptions WHERE plan_id = :plan_id LIMIT 1'
            );
            $referenced->execute(['plan_id' => $planId]);
            if ($referenced->fetchColumn() !== false) {
                throw new ApiException(409, 'plan_code_in_use', 'A referenced plan code cannot be changed.');
            }
        }
        try {
            $update = $pdo->prepare(
                'UPDATE plan_catalog SET
                    code = :code, name = :name, max_locations = :max_locations,
                    max_active_employees = :max_active_employees,
                    monthly_price_cents = :monthly_price_cents,
                    currency_code = :currency_code, is_active = :is_active
                 WHERE id = :id'
            );
            $plan['id'] = $planId;
            $updateValues = $plan;
            unset($updateValues['feature_codes']);
            $update->execute($updateValues);
            developer_save_plan_features($pdo, $planId, $plan['feature_codes']);
        } catch (PDOException $error) {
            if ($error->getCode() === '23000') {
                throw new ApiException(409, 'plan_code_exists', 'A plan with that code already exists.');
            }
            throw $error;
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return developer_plan_payload($plan);
}

function developer_list_organizations(): array
{
    $rows = database()->query(
        'SELECT o.id, o.name, o.slug, owner.email AS owner_email,
                owner.is_active AS owner_active,
                sub.id AS subscription_id, sub.plan_id, p.name AS plan_name,
                sub.status, sub.starts_at_utc, sub.ends_at_utc,
                sub.next_payment_due_at_utc, sub.last_paid_at_utc,
                (SELECT COUNT(*) FROM locations l
                 WHERE l.organization_id = o.id AND l.is_active = 1) AS active_locations,
                (SELECT COUNT(*) FROM employees e
                 WHERE e.organization_id = o.id AND e.is_active = 1) AS active_employees
         FROM organizations o
         LEFT JOIN admin_users owner
            ON owner.id = (
                SELECT MIN(a.id) FROM admin_users a
                WHERE a.organization_id = o.id AND a.account_role = \'admin\'
            )
         LEFT JOIN organization_subscriptions sub
            ON sub.id = (
                SELECT s.id FROM organization_subscriptions s
                WHERE s.organization_id = o.id
                ORDER BY s.id DESC LIMIT 1
            )
         LEFT JOIN plan_catalog p ON p.id = sub.plan_id
         ORDER BY o.id'
    )->fetchAll();
    return array_map('developer_organization_payload', $rows);
}

function developer_organization_payload(array $row): array
{
    $subscription = null;
    if ($row['subscription_id'] !== null) {
        $subscription = [
            'id' => (int) $row['subscription_id'],
            'plan_id' => (int) $row['plan_id'],
            'plan_name' => $row['plan_name'],
            'status' => $row['status'],
            'starts_at_utc' => developer_format_datetime($row['starts_at_utc']),
            'ends_at_utc' => developer_format_datetime($row['ends_at_utc']),
            'next_payment_due_at_utc' => developer_format_datetime($row['next_payment_due_at_utc']),
            'last_paid_at_utc' => developer_format_datetime($row['last_paid_at_utc']),
        ];
    }
    return [
        'id' => (int) $row['id'],
        'name' => $row['name'],
        'slug' => $row['slug'],
        'owner_email' => $row['owner_email'],
        'owner_active' => (bool) $row['owner_active'],
        'active_locations' => (int) $row['active_locations'],
        'active_employees' => (int) $row['active_employees'],
        'subscription' => $subscription,
    ];
}

function developer_format_datetime(?string $value): ?string
{
    if ($value === null) {
        return null;
    }
    $date = new DateTimeImmutable($value, new DateTimeZone('UTC'));
    return $date->format('Y-m-d\TH:i:s') .
        ($date->format('u') === '000000' ? '' : '.' . rtrim($date->format('u'), '0')) . 'Z';
}

function developer_parse_utc_datetime(mixed $value, string $field): ?string
{
    if ($value === null) {
        return null;
    }
    if (
        !is_string($value) ||
        preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?Z$/', $value) !== 1
    ) {
        throw new ApiException(400, 'invalid_datetime', "The {$field} must be a UTC ISO-8601 timestamp or null.");
    }
    try {
        $date = new DateTimeImmutable($value);
        $errors = DateTimeImmutable::getLastErrors();
        if ($errors !== false && ($errors['warning_count'] > 0 || $errors['error_count'] > 0)) {
            throw new RuntimeException('Invalid date.');
        }
    } catch (Throwable) {
        throw new ApiException(400, 'invalid_datetime', "The {$field} must be a valid UTC timestamp or null.");
    }
    return $date->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s.u');
}

function developer_create_organization(array $payload): array
{
    $name = is_string($payload['name'] ?? null) ? trim($payload['name']) : '';
    $slug = is_string($payload['slug'] ?? null) ? strtolower(trim($payload['slug'])) : '';
    $email = is_string($payload['owner_email'] ?? null)
        ? strtolower(trim($payload['owner_email']))
        : '';
    $planId = $payload['plan_id'] ?? null;
    $status = $payload['status'] ?? 'trialing';
    if ($name === '' || strlen($name) > 160) {
        throw new ApiException(400, 'invalid_organization', 'Organization name is required and must be at most 160 characters.');
    }
    if (preg_match('/^[a-z0-9](?:[a-z0-9-]{0,98}[a-z0-9])?$/', $slug) !== 1) {
        throw new ApiException(400, 'invalid_organization', 'Slug must contain lowercase letters, numbers, and hyphens.');
    }
    if (strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        throw new ApiException(400, 'invalid_email', 'Enter a valid owner email address.');
    }
    if ((!is_int($planId) && !(is_string($planId) && ctype_digit($planId))) || (int) $planId < 1) {
        throw new ApiException(400, 'invalid_plan', 'Select a valid plan.');
    }
    if (!in_array($status, ['trialing', 'active', 'past_due', 'canceled'], true)) {
        throw new ApiException(400, 'invalid_subscription', 'Select a valid subscription status.');
    }
    $dueAt = developer_parse_utc_datetime($payload['next_payment_due_at_utc'] ?? null, 'next_payment_due_at_utc');
    validate_invitation_mail_config();

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $plan = $pdo->prepare('SELECT id FROM plan_catalog WHERE id = :id AND is_active = 1 FOR UPDATE');
        $plan->execute(['id' => (int) $planId]);
        if ($plan->fetchColumn() === false) {
            throw new ApiException(400, 'invalid_plan', 'Select an active plan.');
        }
        $existingOwner = $pdo->prepare(
            'SELECT id, organization_id, account_role, is_active
             FROM admin_users WHERE email = :email FOR UPDATE'
        );
        $existingOwner->execute(['email' => $email]);
        $owner = $existingOwner->fetch();
        if ($owner !== false) {
            throw new ApiException(409, 'owner_email_exists', 'That email is already registered as an administrator.');
        }

        $insertOrg = $pdo->prepare('INSERT INTO organizations (name, slug) VALUES (:name, :slug)');
        $insertOrg->execute(['name' => $name, 'slug' => $slug]);
        $organizationId = (int) $pdo->lastInsertId();
        $insertSubscription = $pdo->prepare(
            'INSERT INTO organization_subscriptions (
                organization_id, plan_id, status, next_payment_due_at_utc
             ) VALUES (:organization_id, :plan_id, :status, :due_at)'
        );
        $insertSubscription->execute([
            'organization_id' => $organizationId,
            'plan_id' => (int) $planId,
            'status' => $status,
            'due_at' => $dueAt,
        ]);
        $placeholderHash = password_hash(bin2hex(random_bytes(32)), PASSWORD_DEFAULT);
        $insertOwner = $pdo->prepare(
            'INSERT INTO admin_users (
                organization_id, email, password_hash, account_role, is_active
             ) VALUES (:organization_id, :email, :password_hash, \'admin\', 0)'
        );
        $insertOwner->execute([
            'organization_id' => $organizationId,
            'email' => $email,
            'password_hash' => $placeholderHash,
        ]);
        $ownerId = (int) $pdo->lastInsertId();
        $token = rotate_organization_invitation($pdo, $organizationId, $ownerId, $email);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        if ($error instanceof PDOException && $error->getCode() === '23000') {
            throw new ApiException(
                409,
                'organization_conflict',
                'The organization slug or owner email is already in use.'
            );
        }
        throw $error;
    }

    $sent = send_owner_invitation($email, $name, $token);
    $query = $pdo->prepare(
        'SELECT o.id, o.name, o.slug, owner.email AS owner_email,
                owner.is_active AS owner_active,
                sub.id AS subscription_id, sub.plan_id, p.name AS plan_name,
                sub.status, sub.starts_at_utc, sub.ends_at_utc,
                sub.next_payment_due_at_utc, sub.last_paid_at_utc,
                (SELECT COUNT(*) FROM locations l WHERE l.organization_id = o.id AND l.is_active = 1) AS active_locations,
                (SELECT COUNT(*) FROM employees e WHERE e.organization_id = o.id AND e.is_active = 1) AS active_employees
         FROM organizations o
         JOIN admin_users owner ON owner.id = :owner_id
         JOIN organization_subscriptions sub ON sub.organization_id = o.id
         JOIN plan_catalog p ON p.id = sub.plan_id
         WHERE o.id = :organization_id'
    );
    $query->execute(['owner_id' => $ownerId, 'organization_id' => $organizationId]);
    return [
        'organization' => developer_organization_payload($query->fetch()),
        'invitation_email_sent' => $sent,
    ];
}

function validate_invitation_mail_config(): array
{
    $mail = app_config()['mail'] ?? [];
    $fromAddress = $mail['from_address'] ?? '';
    $fromName = $mail['from_name'] ?? '';
    $appUrl = $mail['admin_app_url'] ?? '';
    if (
        !is_string($fromAddress) ||
        !filter_var($fromAddress, FILTER_VALIDATE_EMAIL) ||
        preg_match('/[\r\n]/', $fromAddress) === 1
    ) {
        throw new RuntimeException('A valid mail.from_address must be configured.');
    }
    if (
        !is_string($fromName) || trim($fromName) === '' ||
        preg_match('/[\r\n]/', $fromName) === 1
    ) {
        throw new RuntimeException('A safe mail.from_name must be configured.');
    }
    if (
        !is_string($appUrl) ||
        preg_match('/[\r\n]/', $appUrl) === 1 ||
        filter_var($appUrl, FILTER_VALIDATE_URL) === false
    ) {
        throw new RuntimeException('A valid absolute mail.admin_app_url must be configured.');
    }
    $parts = parse_url($appUrl);
    $scheme = is_array($parts) ? strtolower($parts['scheme'] ?? '') : '';
    $host = is_array($parts) ? strtolower($parts['host'] ?? '') : '';
    $localHost = in_array($host, ['localhost', '127.0.0.1', '::1'], true);
    if (
        !is_array($parts) ||
        ($scheme !== 'https' && !($scheme === 'http' && $localHost)) ||
        empty($parts['host']) ||
        isset($parts['user']) ||
        isset($parts['pass'])
    ) {
        throw new RuntimeException('mail.admin_app_url must use HTTPS except on localhost.');
    }
    return ['from_address' => $fromAddress, 'from_name' => trim($fromName), 'admin_app_url' => $appUrl];
}

function rotate_organization_invitation(
    PDO $pdo,
    int $organizationId,
    int $ownerId,
    string $email
): string {
    $token = rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
    $expires = gmdate('Y-m-d H:i:s', time() + 48 * 60 * 60);
    $query = $pdo->prepare(
        'SELECT id FROM organization_invitations
         WHERE organization_id = :organization_id AND admin_user_id = :admin_user_id
         ORDER BY id DESC LIMIT 1 FOR UPDATE'
    );
    $query->execute(['organization_id' => $organizationId, 'admin_user_id' => $ownerId]);
    $invitationId = $query->fetchColumn();
    if ($invitationId === false) {
        $insert = $pdo->prepare(
            'INSERT INTO organization_invitations (
                organization_id, admin_user_id, email, token_hash, expires_at_utc
             ) VALUES (:organization_id, :admin_user_id, :email, :token_hash, :expires_at)'
        );
        $insert->execute([
            'organization_id' => $organizationId,
            'admin_user_id' => $ownerId,
            'email' => $email,
            'token_hash' => hash('sha256', $token),
            'expires_at' => $expires,
        ]);
    } else {
        $update = $pdo->prepare(
            'UPDATE organization_invitations
             SET email = :email, token_hash = :token_hash, expires_at_utc = :expires_at,
                 accepted_at_utc = NULL, created_at_utc = UTC_TIMESTAMP(6)
             WHERE id = :id'
        );
        $update->execute([
            'email' => $email,
            'token_hash' => hash('sha256', $token),
            'expires_at' => $expires,
            'id' => $invitationId,
        ]);
    }
    return $token;
}

function invitation_url(string $baseUrl, string $token): string
{
    $fragment = '';
    $fragmentPosition = strpos($baseUrl, '#');
    if ($fragmentPosition !== false) {
        $fragment = substr($baseUrl, $fragmentPosition);
        $baseUrl = substr($baseUrl, 0, $fragmentPosition);
    }
    $separator = strpos($baseUrl, '?') === false ? '?' : '&';
    if (str_ends_with($baseUrl, '?') || str_ends_with($baseUrl, '&')) {
        $separator = '';
    }
    return $baseUrl . $separator . 'owner_invite=' . rawurlencode($token) . $fragment;
}

function send_owner_invitation(string $email, string $organizationName, string $token): bool
{
    $mail = validate_invitation_mail_config();
    if (!function_exists('mail')) {
        error_log('Owner invitation email was not sent because PHP mail() is unavailable.');
        return false;
    }
    $url = invitation_url($mail['admin_app_url'], $token);
    $encodedName = '=?UTF-8?B?' . base64_encode($mail['from_name']) . '?=';
    $headers = [
        'From: ' . $encodedName . ' <' . $mail['from_address'] . '>',
        'MIME-Version: 1.0',
        'Content-Type: text/plain; charset=UTF-8',
    ];
    $body = "You have been invited to administer {$organizationName}.\n\n" .
        "Set your password using this one-time link (expires in 48 hours):\n{$url}\n";
    try {
        $sent = mail(
            $email,
            'Organization owner invitation',
            $body,
            implode("\r\n", $headers)
        );
    } catch (Throwable $error) {
        error_log('Owner invitation email failed: ' . $error->getMessage());
        return false;
    }
    if (!$sent) {
        error_log('The hosting mail service did not accept an owner invitation.');
    }
    return $sent;
}

function resend_owner_invitation(int $organizationId): bool
{
    validate_invitation_mail_config();
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $ownerQuery = $pdo->prepare(
            'SELECT id, email, is_active FROM admin_users
             WHERE organization_id = :organization_id AND account_role = \'admin\'
             ORDER BY id LIMIT 1 FOR UPDATE'
        );
        $ownerQuery->execute(['organization_id' => $organizationId]);
        $owner = $ownerQuery->fetch();
        if ($owner === false) {
            throw new ApiException(404, 'organization_not_found', 'The organization owner was not found.');
        }
        $organizationQuery = $pdo->prepare('SELECT name FROM organizations WHERE id = :id FOR UPDATE');
        $organizationQuery->execute(['id' => $organizationId]);
        $name = $organizationQuery->fetchColumn();
        if ($name === false) {
            throw new ApiException(404, 'organization_not_found', 'The organization was not found.');
        }
        if ((int) $owner['is_active'] === 1) {
            throw new ApiException(409, 'invitation_not_available', 'The organization owner has already accepted the invitation.');
        }
        $token = rotate_organization_invitation(
            $pdo,
            $organizationId,
            (int) $owner['id'],
            $owner['email']
        );
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return send_owner_invitation($owner['email'], (string) $name, $token);
}

function accept_organization_invitation(array $payload): array
{
    $token = $payload['token'] ?? null;
    $password = $payload['password'] ?? null;
    if (
        !is_string($token) ||
        preg_match('/^[A-Za-z0-9_-]{40,64}$/', $token) !== 1 ||
        !is_string($password) ||
        strlen($password) < 12 ||
        strlen($password) > 1024
    ) {
        throw new ApiException(400, 'invalid_invitation', 'Provide a valid invitation token and a password of at least 12 characters.');
    }
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $query = $pdo->prepare(
            'SELECT i.id, i.admin_user_id, i.email, u.is_active
             FROM organization_invitations i
             INNER JOIN admin_users u ON u.id = i.admin_user_id
             WHERE i.token_hash = :token_hash
               AND i.accepted_at_utc IS NULL
               AND i.expires_at_utc > UTC_TIMESTAMP(6)
               AND u.account_role = \'admin\'
             FOR UPDATE'
        );
        $query->execute(['token_hash' => hash('sha256', $token)]);
        $invitation = $query->fetch();
        if ($invitation === false || (int) $invitation['is_active'] === 1) {
            throw new ApiException(400, 'invalid_invitation', 'This invitation is invalid or has expired.');
        }
        $activate = $pdo->prepare(
            'UPDATE admin_users SET password_hash = :password_hash, is_active = 1
             WHERE id = :admin_user_id AND email = :email AND is_active = 0'
        );
        $activate->execute([
            'password_hash' => password_hash($password, PASSWORD_DEFAULT),
            'admin_user_id' => $invitation['admin_user_id'],
            'email' => $invitation['email'],
        ]);
        if ($activate->rowCount() !== 1) {
            throw new ApiException(400, 'invalid_invitation', 'This invitation is invalid or has expired.');
        }
        $accept = $pdo->prepare(
            'UPDATE organization_invitations
             SET accepted_at_utc = UTC_TIMESTAMP(6)
             WHERE id = :id AND accepted_at_utc IS NULL'
        );
        $accept->execute(['id' => $invitation['id']]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['status' => 'accepted'];
}

function developer_update_subscription(int $organizationId, array $payload): array
{
    $validFields = [
        'plan_id', 'status', 'starts_at_utc', 'next_payment_due_at_utc',
        'last_paid_at_utc', 'ends_at_utc',
    ];
    foreach (array_keys($payload) as $field) {
        if (!in_array($field, $validFields, true)) {
            throw new ApiException(400, 'invalid_subscription', 'The subscription contains an unsupported field.');
        }
    }
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $organization = $pdo->prepare('SELECT id FROM organizations WHERE id = :id FOR UPDATE');
        $organization->execute(['id' => $organizationId]);
        if ($organization->fetchColumn() === false) {
            throw new ApiException(404, 'organization_not_found', 'The organization was not found.');
        }
        $currentQuery = $pdo->prepare(
            'SELECT * FROM organization_subscriptions
            WHERE organization_id = :organization_id
             ORDER BY id DESC LIMIT 1 FOR UPDATE'
        );
        $currentQuery->execute(['organization_id' => $organizationId]);
        $current = $currentQuery->fetch();
        if ($current === false) {
            throw new ApiException(404, 'subscription_not_found', 'The organization has no current subscription.');
        }
        $planId = array_key_exists('plan_id', $payload)
            ? $payload['plan_id']
            : (int) $current['plan_id'];
        if ((!is_int($planId) && !(is_string($planId) && ctype_digit($planId))) || (int) $planId < 1) {
            throw new ApiException(400, 'invalid_plan', 'Select a valid plan.');
        }
        $planQuery = $pdo->prepare('SELECT id FROM plan_catalog WHERE id = :id AND is_active = 1');
        $planQuery->execute(['id' => (int) $planId]);
        if ($planQuery->fetchColumn() === false) {
            throw new ApiException(400, 'invalid_plan', 'Select an active plan.');
        }
        $status = array_key_exists('status', $payload)
            ? $payload['status']
            : $current['status'];
        if (!in_array($status, ['trialing', 'active', 'past_due', 'canceled'], true)) {
            throw new ApiException(400, 'invalid_subscription', 'Select a valid subscription status.');
        }
        $dates = [];
        foreach (['starts_at_utc', 'next_payment_due_at_utc', 'last_paid_at_utc', 'ends_at_utc'] as $field) {
            $raw = array_key_exists($field, $payload)
                ? $payload[$field]
                : $current[$field];
            $dates[$field] = is_string($raw) && !str_contains($raw, 'T')
                ? $raw
                : developer_parse_utc_datetime($raw, $field);
        }
        $dates['starts_at_utc'] = $dates['starts_at_utc'] ?? gmdate('Y-m-d H:i:s.u');
        $periodChanged = (int) $planId !== (int) $current['plan_id']
            || $status !== $current['status']
            || $dates['starts_at_utc'] !== $current['starts_at_utc']
            || $dates['ends_at_utc'] !== $current['ends_at_utc'];
        if ($periodChanged) {
            if (
                !array_key_exists('starts_at_utc', $payload) &&
                ((int) $planId !== (int) $current['plan_id'] || $status !== $current['status'])
            ) {
                $dates['starts_at_utc'] = gmdate('Y-m-d H:i:s.u');
            }
            $pdo->prepare(
                'UPDATE organization_subscriptions
                 SET ends_at_utc = UTC_TIMESTAMP(6)
                 WHERE organization_id = :organization_id AND ends_at_utc IS NULL'
            )->execute(['organization_id' => $organizationId]);
            $insert = $pdo->prepare(
                'INSERT INTO organization_subscriptions (
                    organization_id, plan_id, status, starts_at_utc, ends_at_utc,
                    next_payment_due_at_utc, last_paid_at_utc
                 ) VALUES (
                    :organization_id, :plan_id, :status, :starts_at_utc, :ends_at_utc,
                    :next_payment_due_at_utc, :last_paid_at_utc
                 )'
            );
            $insert->execute([
                'organization_id' => $organizationId,
                'plan_id' => (int) $planId,
                'status' => $status,
                'starts_at_utc' => $dates['starts_at_utc'],
                'ends_at_utc' => $dates['ends_at_utc'],
                'next_payment_due_at_utc' => $dates['next_payment_due_at_utc'],
                'last_paid_at_utc' => $dates['last_paid_at_utc'],
            ]);
            $subscriptionId = (int) $pdo->lastInsertId();
        } else {
            $update = $pdo->prepare(
                'UPDATE organization_subscriptions
                 SET next_payment_due_at_utc = :due_at, last_paid_at_utc = :paid_at
                 WHERE id = :id'
            );
            $update->execute([
                'due_at' => $dates['next_payment_due_at_utc'],
                'paid_at' => $dates['last_paid_at_utc'],
                'id' => $current['id'],
            ]);
            $subscriptionId = (int) $current['id'];
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    $query = $pdo->prepare(
        'SELECT s.id, s.plan_id, p.name AS plan_name, s.status, s.starts_at_utc,
                s.ends_at_utc, s.next_payment_due_at_utc, s.last_paid_at_utc
         FROM organization_subscriptions s
         JOIN plan_catalog p ON p.id = s.plan_id
         WHERE s.id = :id'
    );
    $query->execute(['id' => $subscriptionId]);
    $row = $query->fetch();
    return [
        'id' => (int) $row['id'],
        'plan_id' => (int) $row['plan_id'],
        'plan_name' => $row['plan_name'],
        'status' => $row['status'],
        'starts_at_utc' => developer_format_datetime($row['starts_at_utc']),
        'ends_at_utc' => developer_format_datetime($row['ends_at_utc']),
        'next_payment_due_at_utc' => developer_format_datetime($row['next_payment_due_at_utc']),
        'last_paid_at_utc' => developer_format_datetime($row['last_paid_at_utc']),
    ];
}
