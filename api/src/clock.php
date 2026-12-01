<?php

declare(strict_types=1);

function record_clock_event(array $payload): array
{
    $pin = $payload['pin'] ?? null;
    if (!is_string($pin) || !preg_match('/^\d{6}$/', $pin)) {
        throw new ApiException(400, 'invalid_pin', 'Enter your 6-digit employee code.');
    }

    $coordinates = validate_location_payload($payload);
    enforce_trusted_network();
    enforce_clock_rate_limit();

    $config = app_config();
    $pinPepper = $config['security']['pin_pepper'] ?? '';
    if (strlen($pinPepper) < 32) {
        throw new RuntimeException('The PIN hashing secret is not configured securely.');
    }
    $pinLookupHash = hash_hmac('sha256', $pin, $pinPepper);

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $employeeQuery = $pdo->prepare(
            'SELECT id, full_name, pin_hash
             FROM employees
             WHERE pin_lookup_hash = :pin_lookup_hash AND is_active = 1
             FOR UPDATE'
        );
        $employeeQuery->execute(['pin_lookup_hash' => $pinLookupHash]);
        $employee = $employeeQuery->fetch();
        if ($employee === false || !password_verify($pin, $employee['pin_hash'])) {
            $pdo->rollBack();
            throw new ApiException(
                401,
                'invalid_credentials',
                'That code could not be verified. Check it and try again.'
            );
        }

        $location = match_employee_location($pdo, (int) $employee['id'], $coordinates);
        $openShiftQuery = $pdo->prepare(
            'SELECT id, clocked_in_at_utc, location_id
             FROM shifts
             WHERE employee_id = :employee_id AND clocked_out_at_utc IS NULL
             FOR UPDATE'
        );
        $openShiftQuery->execute(['employee_id' => $employee['id']]);
        $openShift = $openShiftQuery->fetch();

        if ($openShift === false) {
            $shiftInsert = $pdo->prepare(
                'INSERT INTO shifts (
                    employee_id, location_id, clocked_in_at_utc, clock_in_latitude,
                    clock_in_longitude, clock_in_accuracy_meters,
                    clock_in_distance_meters
                 ) VALUES (
                    :employee_id, :location_id, UTC_TIMESTAMP(6), :latitude,
                    :longitude, :accuracy, :distance
                 )'
            );
            $shiftInsert->execute([
                'employee_id' => $employee['id'],
                'location_id' => $location['id'],
                'latitude' => $location['latitude'],
                'longitude' => $location['longitude'],
                'accuracy' => $location['accuracy_meters'],
                'distance' => $location['distance_meters'],
            ]);
            $shiftId = (int) $pdo->lastInsertId();
            $action = 'clocked_in';
            $hoursWorked = null;
        } else {
            $shiftId = (int) $openShift['id'];
            if ((int) $openShift['location_id'] !== $location['id']) {
                throw new ApiException(
                    403,
                    'clock_out_wrong_location',
                    'You must clock out at the same work location where your shift started.'
                );
            }
            $clockIn = new DateTimeImmutable(
                $openShift['clocked_in_at_utc'],
                new DateTimeZone('UTC')
            );
            $clockOut = new DateTimeImmutable('now', new DateTimeZone('UTC'));
            $hoursWorked = round(
                max(0, $clockOut->getTimestamp() - $clockIn->getTimestamp()) / 3600,
                2
            );

            $shiftUpdate = $pdo->prepare(
                'UPDATE shifts
                 SET clocked_out_at_utc = UTC_TIMESTAMP(6),
                     clock_out_latitude = :latitude,
                     clock_out_longitude = :longitude,
                     clock_out_accuracy_meters = :accuracy,
                     clock_out_distance_meters = :distance
                 WHERE id = :shift_id AND clocked_out_at_utc IS NULL'
            );
            $shiftUpdate->execute([
                'latitude' => $location['latitude'],
                'longitude' => $location['longitude'],
                'accuracy' => $location['accuracy_meters'],
                'distance' => $location['distance_meters'],
                'shift_id' => $shiftId,
            ]);
            if ($shiftUpdate->rowCount() !== 1) {
                throw new RuntimeException('The open shift changed during clock-out.');
            }
            $action = 'clocked_out';
        }

        $eventInsert = $pdo->prepare(
            'INSERT INTO clock_events (
                shift_id, employee_id, location_id, event_type, occurred_at_utc,
                latitude, longitude, accuracy_meters, distance_from_site_meters
             ) VALUES (
                :shift_id, :employee_id, :location_id, :event_type,
                UTC_TIMESTAMP(6), :latitude, :longitude, :accuracy, :distance
             )'
        );
        $eventInsert->execute([
            'shift_id' => $shiftId,
            'employee_id' => $employee['id'],
            'location_id' => $location['id'],
            'event_type' => $action,
            'latitude' => $location['latitude'],
            'longitude' => $location['longitude'],
            'accuracy' => $location['accuracy_meters'],
            'distance' => $location['distance_meters'],
        ]);

        $pdo->commit();

        return [
            'action' => $action,
            'employee_name' => $employee['full_name'],
            'location_name' => $location['name'],
            'recorded_at' => gmdate('Y-m-d\TH:i:s\Z'),
            'hours_worked' => $hoursWorked,
        ];
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
}

function validate_location_payload(array $payload): array
{
    foreach (['latitude', 'longitude', 'accuracy_m'] as $key) {
        if (!isset($payload[$key]) || !is_numeric($payload[$key])) {
            throw new ApiException(400, 'invalid_location', 'A valid device location is required.');
        }
    }

    $latitude = (float) $payload['latitude'];
    $longitude = (float) $payload['longitude'];
    $accuracy = (float) $payload['accuracy_m'];
    if (
        !is_finite($latitude) ||
        !is_finite($longitude) ||
        !is_finite($accuracy) ||
        $latitude < -90 ||
        $latitude > 90 ||
        $longitude < -180 ||
        $longitude > 180 ||
        $accuracy <= 0
    ) {
        throw new ApiException(400, 'invalid_location', 'The device location is invalid.');
    }

    return [
        'latitude' => $latitude,
        'longitude' => $longitude,
        'accuracy_meters' => $accuracy,
    ];
}

function match_employee_location(PDO $pdo, int $employeeId, array $coordinates): array
{
    $locationsQuery = $pdo->prepare(
        'SELECT l.id, l.name, l.latitude, l.longitude, l.radius_meters,
                l.max_accuracy_meters
         FROM employee_locations AS el
         INNER JOIN locations AS l ON l.id = el.location_id
        INNER JOIN employees AS e
          ON e.id = el.employee_id AND e.organization_id = l.organization_id
         WHERE el.employee_id = :employee_id AND l.is_active = 1
         ORDER BY l.id'
    );
    $locationsQuery->execute(['employee_id' => $employeeId]);
    $locations = $locationsQuery->fetchAll();
    if ($locations === []) {
        throw new ApiException(
            403,
            'no_assigned_location',
            'Your employee profile is not assigned to an active work location.'
        );
    }

    return select_employee_location($locations, $coordinates);
}

function select_employee_location(array $locations, array $coordinates): array
{
    $bestMatch = null;
    $insideRadiusButInaccurate = false;
    foreach ($locations as $site) {
        $distance = distance_in_meters(
            $coordinates['latitude'],
            $coordinates['longitude'],
            (float) $site['latitude'],
            (float) $site['longitude']
        );
        if ($distance > (float) $site['radius_meters']) {
            continue;
        }
        if (
            $coordinates['accuracy_meters'] > (float) $site['max_accuracy_meters'] ||
            $distance + $coordinates['accuracy_meters'] > (float) $site['radius_meters']
        ) {
            $insideRadiusButInaccurate = true;
            continue;
        }

        if ($bestMatch === null || $distance < $bestMatch['distance_meters']) {
            $bestMatch = [
                'id' => (int) $site['id'],
                'name' => $site['name'],
                'distance_meters' => round($distance, 2),
            ];
        }
    }

    if ($bestMatch === null && $insideRadiusButInaccurate) {
        throw new ApiException(
            403,
            'location_accuracy_too_low',
            'Your location is not accurate enough. Move near a window and try again.'
        );
    }
    if ($bestMatch === null) {
        throw new ApiException(
            403,
            'outside_geofence',
            'You must be at an assigned work location to record attendance.'
        );
    }

    return array_merge($coordinates, $bestMatch);
}

function enforce_trusted_network(): void
{
    $trustedIps = app_config()['security']['trusted_network_ips'] ?? [];
    if (!is_array($trustedIps)) {
        throw new RuntimeException('Trusted network IPs must be configured as a list.');
    }
    if ($trustedIps === []) {
        return;
    }

    $clientIp = $_SERVER['REMOTE_ADDR'] ?? '';
    if (!in_array($clientIp, $trustedIps, true)) {
        throw new ApiException(
            403,
            'network_not_allowed',
            'Attendance can only be recorded on the company network.'
        );
    }
}

function distance_in_meters(
    float $latitudeA,
    float $longitudeA,
    float $latitudeB,
    float $longitudeB
): float {
    $earthRadiusMeters = 6371000;
    $latitudeDifference = deg2rad($latitudeB - $latitudeA);
    $longitudeDifference = deg2rad($longitudeB - $longitudeA);
    $a = sin($latitudeDifference / 2) ** 2
        + cos(deg2rad($latitudeA))
        * cos(deg2rad($latitudeB))
        * sin($longitudeDifference / 2) ** 2;
    $a = min(1.0, max(0.0, $a));

    return $earthRadiusMeters * 2 * atan2(sqrt($a), sqrt(1 - $a));
}

function enforce_clock_rate_limit(): void
{
    $security = app_config()['security'] ?? [];
    $rateLimitKey = $security['rate_limit_key'] ?? '';
    if (strlen($rateLimitKey) < 32) {
        throw new RuntimeException('The API rate-limit secret is not configured securely.');
    }

    $clientIp = $_SERVER['REMOTE_ADDR'] ?? '';
    if ($clientIp === '') {
        throw new RuntimeException('The client IP address is unavailable.');
    }

    $ipHash = hash_hmac('sha256', $clientIp, $rateLimitKey);
    $windowStart = gmdate('Y-m-d H:i:s', intdiv(time(), 900) * 900);
    $pdo = database();
    $limit = $pdo->prepare(
        'INSERT INTO clock_rate_limits (ip_hash, window_start_utc, attempt_count)
         VALUES (:ip_hash, :window_start_utc, 1)
         ON DUPLICATE KEY UPDATE attempt_count = attempt_count + 1'
    );
    $limit->execute([
        'ip_hash' => $ipHash,
        'window_start_utc' => $windowStart,
    ]);

    $count = $pdo->prepare(
        'SELECT attempt_count
         FROM clock_rate_limits
         WHERE ip_hash = :ip_hash AND window_start_utc = :window_start_utc'
    );
    $count->execute([
        'ip_hash' => $ipHash,
        'window_start_utc' => $windowStart,
    ]);
    if ((int) $count->fetchColumn() > 60) {
        throw new ApiException(
            429,
            'too_many_attempts',
            'Too many attempts from this device. Please wait a few minutes and try again.'
        );
    }

    $pdo->exec(
        'DELETE FROM clock_rate_limits
         WHERE window_start_utc < UTC_TIMESTAMP() - INTERVAL 1 DAY'
    );
}
