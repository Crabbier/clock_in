<?php

declare(strict_types=1);

function handle_schedule_admin_request(string $path, string $method): ?array
{
    if (
        preg_match('#^/admin/shifts/(\d+)/photo$#', $path, $matches) === 1 &&
        $method === 'GET'
    ) {
        $user = authenticated_admin_user();
        return [
            'status' => 200,
            'content_type' => 'image/jpeg',
            'file_path' => load_admin_shift_photo_path((int) $matches[1], $user),
        ];
    }

    if (
        preg_match('#^/admin/shifts/(\d+)/summary$#', $path, $matches) === 1 &&
        $method === 'GET'
    ) {
        $user = authenticated_admin_user();
        return [
            'status' => 200,
            'body' => admin_shift_summary((int) $matches[1], $user),
        ];
    }

    if (
        preg_match(
            '#^/admin/shifts/(\d+)/breaks(?:/(\d+))?$#',
            $path,
            $matches
        ) === 1
    ) {
        $user = authenticated_admin_user();
        require_schedule_calendar_feature($user);
        $shiftId = (int) $matches[1];
            $breakId = isset($matches[2]) && $matches[2] !== ''
                ? (int) $matches[2]
                : null;
            if ($breakId === null && $method === 'GET') {
            return ['status' => 200, 'body' => list_admin_shift_breaks($shiftId, $user)];
        }
            if ($breakId === null && $method === 'POST') {
                require_admin_role($user, 'admin');
            return [
                'status' => 201,
                'body' => create_admin_shift_break($shiftId, read_json_request(), $user),
            ];
        }
        if ($breakId !== null && $method === 'PATCH') {
            require_admin_role($user, 'admin');
            return [
                'status' => 200,
                'body' => update_admin_shift_break(
                    $shiftId,
                    $breakId,
                    read_json_request(),
                    $user
                ),
            ];
        }
    }
    if (
        preg_match('#^/admin/shifts/(\d+)/break-tracking$#', $path, $matches) === 1 &&
        $method === 'PATCH'
    ) {
        $user = authenticated_admin_user();
        require_schedule_calendar_feature($user);
        require_admin_role($user, 'admin');
        return [
            'status' => 200,
            'body' => update_admin_shift_break_tracking(
                (int) $matches[1],
                read_json_request(),
                $user
            ),
        ];
    }

    if ($path === '/admin/location-validation-policy') {
        $user = authenticated_admin_user();
        if ($method === 'GET') {
            return ['status' => 200, 'body' => location_validation_policy($user)];
        }
        if ($method === 'PATCH') {
            require_admin_role($user, 'admin');
            return [
                'status' => 200,
                'body' => update_organization_location_validation(
                    read_json_request(),
                    $user
                ),
            ];
        }
    }

    if ($path === '/admin/clock-in-photo-policy') {
        $user = authenticated_admin_user();
        if ($method === 'PATCH') {
            require_admin_role($user, 'admin');
            return [
                'status' => 200,
                'body' => update_organization_clock_in_photo_policy(
                    read_json_request(),
                    $user
                ),
            ];
        }
    }

    if (
        preg_match(
            '#^/admin/employees/(\d+)/location-validation-policy$#',
            $path,
            $matches
        ) === 1
    ) {
        $user = authenticated_admin_user();
        if ($method === 'GET') {
            assert_employee_access($user, (int) $matches[1]);
            return [
                'status' => 200,
                'body' => employee_location_validation_policy(
                    (int) $matches[1],
                    $user
                ),
            ];
        }
        if ($method === 'PATCH') {
            require_admin_role($user, 'admin');
            return [
                'status' => 200,
                'body' => update_employee_location_validation(
                    (int) $matches[1],
                    read_json_request(),
                    $user
                ),
            ];
        }
    }

    if (!str_starts_with($path, '/admin/schedule/')) {
        return null;
    }

    $user = authenticated_admin_user();
    require_schedule_calendar_feature($user);

    if ($path === '/admin/schedule/calendar' && $method === 'GET') {
        return ['status' => 200, 'body' => admin_schedule_calendar($user)];
    }
    if ($path === '/admin/schedule/shifts' && $method === 'POST') {
        return [
            'status' => 201,
            'body' => create_calendar_special_shifts(read_json_request(), $user),
        ];
    }
    if ($path === '/admin/schedule/day-offs' && $method === 'POST') {
        return [
            'status' => 201,
            'body' => create_calendar_day_offs(read_json_request(), $user),
        ];
    }
    if (
        preg_match('#^/admin/schedule/day-offs/(\d+)$#', $path, $matches) === 1 &&
        $method === 'PATCH'
    ) {
        return [
            'status' => 200,
            'body' => cancel_calendar_day_off((int) $matches[1], $user),
        ];
    }
    if ($path === '/admin/schedule/closures' && $method === 'POST') {
        return [
            'status' => 201,
            'body' => create_schedule_closure(read_json_request(), $user),
        ];
    }
    if (
        preg_match('#^/admin/schedule/closures/(\d+)$#', $path, $matches) === 1 &&
        $method === 'PATCH'
    ) {
        return [
            'status' => 200,
            'body' => cancel_schedule_closure((int) $matches[1], $user),
        ];
    }

    throw new ApiException(404, 'not_found', 'The requested API endpoint was not found.');
}

function require_schedule_calendar_feature(array $user): void
{
    if (!organization_has_plan_feature(
        (int) $user['organization_id'],
        'schedule_calendar'
    )) {
        throw new ApiException(
            403,
            'feature_not_available',
            'The schedule calendar is not available on the current plan.'
        );
    }
}

function load_admin_shift_photo_path(int $shiftId, array $user): string
{
    assert_shift_access($user, $shiftId);
    if (!organization_has_plan_feature(
        (int) $user['organization_id'],
        'clock_in_photos'
    )) {
        throw new ApiException(
            403,
            'feature_not_available',
            'Clock-in photo verification is not available on the current plan.'
        );
    }
    $query = database()->prepare(
        'SELECT id, storage_key
         FROM shift_clock_in_photos
         WHERE shift_id = :shift_id
           AND organization_id = :organization_id
           AND expires_at_utc > UTC_TIMESTAMP(6)'
    );
    $query->execute([
        'shift_id' => $shiftId,
        'organization_id' => $user['organization_id'],
    ]);
    $photo = $query->fetch();
    if ($photo === false) {
        throw new ApiException(404, 'shift_photo_not_found', 'No active clock-in photo exists for this shift.');
    }
    $path = clock_in_photo_file_path($photo['storage_key']);
    if (!is_file($path) || !is_readable($path)) {
        throw new RuntimeException('The private clock-in photo file is missing or unreadable.');
    }
    $audit = database()->prepare(
        'INSERT INTO shift_clock_in_photo_access_events (
            organization_id, shift_id, admin_user_id
         ) VALUES (:organization_id, :shift_id, :admin_user_id)'
    );
    $audit->execute([
        'organization_id' => $user['organization_id'],
        'shift_id' => $shiftId,
        'admin_user_id' => $user['id'],
    ]);
    return $path;
}

function admin_shift_summary(int $shiftId, array $user): array
{
    $shift = assert_shift_access($user, $shiftId);
    $canViewGross = $user['role'] === 'admin' &&
        organization_has_plan_feature(
            (int) $user['organization_id'],
            'daily_gross_estimates'
        );
    $canViewPhoto = organization_has_plan_feature(
        (int) $user['organization_id'],
        'clock_in_photos'
    );
    if ($shift['location_id'] === null) {
        return admin_shift_summary_payload(
            $shift,
            [],
            $canViewGross,
            'This legacy shift has no assigned location, so paid hours and gross pay cannot be calculated.'
        );
    }

    $timezone = new DateTimeZone($shift['location_timezone'] ?? 'UTC');
    $startUtc = new DateTimeImmutable(
        $shift['clocked_in_at_utc'],
        new DateTimeZone('UTC')
    );
    $endUtc = $shift['clocked_out_at_utc'] === null
        ? new DateTimeImmutable('now', new DateTimeZone('UTC'))
        : new DateTimeImmutable(
            $shift['clocked_out_at_utc'],
            new DateTimeZone('UTC')
        );
    $rangeStart = $startUtc->setTimezone($timezone)->format('Y-m-d');
    $rangeEnd = $endUtc->setTimezone($timezone)->format('Y-m-d');
    $dayCount = (int) (new DateTimeImmutable($rangeStart))->diff(
        new DateTimeImmutable($rangeEnd)
    )->format('%a') + 1;
    if ($dayCount > 366) {
        return admin_shift_summary_payload(
            $shift,
            [],
            $canViewGross,
            'This shift spans more than one year. Review its time and break records manually before using pay estimates.'
        );
    }

    $events = [];
    $chunkStart = new DateTimeImmutable($rangeStart);
    $lastDate = new DateTimeImmutable($rangeEnd);
    while ($chunkStart <= $lastDate) {
        $chunkEnd = $chunkStart->modify('+61 days');
        if ($chunkEnd > $lastDate) {
            $chunkEnd = $lastDate;
        }
        $calendar = admin_schedule_calendar(
            $user,
            $chunkStart->format('Y-m-d'),
            $chunkEnd->format('Y-m-d'),
            (int) $shift['location_id']
        );
        foreach ($calendar['events'] as $event) {
            if (
                ($event['type'] ?? null) === 'actual' &&
                (int) ($event['id'] ?? 0) === $shiftId
            ) {
                $events[] = $event;
            }
        }
        $chunkStart = $chunkEnd->modify('+1 day');
    }
    $summary = admin_shift_summary_payload($shift, $events, $canViewGross);
    $photo = null;
    if ($canViewPhoto) {
        $photoQuery = database()->prepare(
            'SELECT captured_at_utc, expires_at_utc
             FROM shift_clock_in_photos
             WHERE shift_id = :shift_id
               AND organization_id = :organization_id
               AND expires_at_utc > UTC_TIMESTAMP(6)'
        );
        $photoQuery->execute([
            'shift_id' => $shiftId,
            'organization_id' => $user['organization_id'],
        ]);
        $photo = $photoQuery->fetch();
    }
    $summary['clock_in_photo_available'] = $photo !== false && $photo !== null;
    $summary['photo_captured_at_utc'] = $photo === false || $photo === null
        ? null
        : (new DateTimeImmutable(
            $photo['captured_at_utc'],
            new DateTimeZone('UTC')
        ))->format('Y-m-d\TH:i:s\Z');
    $summary['photo_expires_at_utc'] = $photo === false || $photo === null
        ? null
        : (new DateTimeImmutable(
            $photo['expires_at_utc'],
            new DateTimeZone('UTC')
        ))->format('Y-m-d\TH:i:s\Z');
    return $summary;
}

function admin_shift_summary_payload(
    array $shift,
    array $events,
    bool $canViewGross,
    ?string $unavailableReason = null
): array {
    $start = new DateTimeImmutable(
        $shift['clocked_in_at_utc'],
        new DateTimeZone('UTC')
    );
    $end = $shift['clocked_out_at_utc'] === null
        ? new DateTimeImmutable('now', new DateTimeZone('UTC'))
        : new DateTimeImmutable(
            $shift['clocked_out_at_utc'],
            new DateTimeZone('UTC')
        );
    $elapsedHours = round(
        max(0, $end->getTimestamp() - $start->getTimestamp()) / 3600,
        2
    );
    $segments = [];
    $breaks = [];
    $reasons = [];
    $unclassifiedBreakIds = [];
    $rateValues = [];
    $compensationTypes = [];
    $payableHours = 0.0;
    $unpaidBreakMinutes = 0.0;
    $unclassifiedBreakCount = 0;
    $grossAmount = 0.0;
    $allPayableHoursKnown = $events !== [];
    $allGrossAmountsKnown = $events !== [] && $canViewGross;
    $allGrossEstimatesAreFinal = $events !== [];

    foreach ($events as $event) {
        $segmentPayableHours = $event['payable_hours'] ?? null;
        if (is_numeric($segmentPayableHours)) {
            $payableHours += (float) $segmentPayableHours;
        } else {
            $allPayableHoursKnown = false;
        }
        $segmentUnpaidMinutes = (float) ($event['unpaid_break_minutes'] ?? 0);
        $unpaidBreakMinutes += $segmentUnpaidMinutes;

        $segmentGrossAmount = $event['gross_estimate_amount'] ?? null;
        if ($canViewGross && is_numeric($segmentGrossAmount)) {
            $grossAmount += (float) $segmentGrossAmount;
        } else {
            $allGrossAmountsKnown = false;
        }
        if (($event['gross_estimate_status'] ?? null) !== 'estimated') {
            $allGrossEstimatesAreFinal = false;
        }
        if (is_string($event['gross_estimate_reason'] ?? null)) {
            $reasons[] = $event['gross_estimate_reason'];
        }
        $segmentBreaks = is_array($event['breaks'] ?? null)
            ? $event['breaks']
            : [];
        foreach ($segmentBreaks as $break) {
            if (
                ($break['payment_classification'] ?? null) === 'unclassified' ||
                ($break['ended_at_utc'] ?? null) === null
            ) {
                $unclassifiedBreakIds[(int) ($break['id'] ?? 0)] = true;
            }
            $break['work_date'] = $event['date'] ?? null;
            $breaks[] = $break;
        }
        if (is_numeric($event['effective_hourly_rate'] ?? null)) {
            $rateValues[] = round((float) $event['effective_hourly_rate'], 4);
        }
        if (is_string($event['compensation_type'] ?? null)) {
            $compensationTypes[] = $event['compensation_type'];
        }
        $segments[] = [
            'work_date' => $event['date'] ?? null,
            'start_time' => $event['start_time'] ?? null,
            'end_time' => $event['end_time'] ?? null,
            'elapsed_hours' => (float) ($event['hours'] ?? 0),
            'payable_hours' => is_numeric($segmentPayableHours)
                ? (float) $segmentPayableHours
                : null,
            'unpaid_break_minutes' => $segmentUnpaidMinutes,
            'breaks' => $segmentBreaks,
            'compensation_type' => $event['compensation_type'] ?? null,
            'effective_hourly_rate' => is_numeric(
                $event['effective_hourly_rate'] ?? null
            )
                ? (float) $event['effective_hourly_rate']
                : null,
            'gross_estimate_amount' => is_numeric($segmentGrossAmount)
                ? (float) $segmentGrossAmount
                : null,
            'gross_estimate_status' => $event['gross_estimate_status'] ??
                'requires_review',
            'gross_estimate_reason' => $event['gross_estimate_reason'] ?? null,
            'gross_estimate_note' => $event['gross_estimate_note'] ?? null,
            'gross_estimate_scope' => $event['gross_estimate_scope'] ?? null,
            'holiday_name' => $event['holiday_name'] ?? null,
            'holiday_work_pay' => $event['holiday_work_pay'] ?? null,
        ];
    }
    $unclassifiedBreakCount = count($unclassifiedBreakIds);
    $uniqueRates = array_values(array_unique($rateValues));
    $uniqueCompensationTypes = array_values(array_unique($compensationTypes));

    if ($unavailableReason !== null) {
        $reasons[] = $unavailableReason;
    } elseif ($events === []) {
        $reasons[] = 'Detailed attendance data is unavailable for this shift. Verify its location and time records.';
    }
    $grossStatus = !$canViewGross
        ? 'not_available'
        : ($allGrossAmountsKnown && $allGrossEstimatesAreFinal
            ? 'estimated'
            : 'requires_review');
    if ($canViewGross && !$allGrossAmountsKnown && $reasons === []) {
        $reasons[] = 'A complete gross estimate is not available for every part of this shift.';
    }

    return [
        'shift_id' => (int) $shift['id'],
        'timezone' => $shift['location_timezone'] ?? 'UTC',
        'clocked_in_at_utc' => $start->format('Y-m-d\TH:i:s\Z'),
        'clocked_out_at_utc' => $shift['clocked_out_at_utc'] === null
            ? null
            : $end->format('Y-m-d\TH:i:s\Z'),
        'elapsed_hours' => $elapsedHours,
        'break_tracking_complete' => (bool) ($shift['break_tracking_complete'] ?? false),
        'unclassified_break_count' => $unclassifiedBreakCount,
        'unpaid_break_minutes' => round($unpaidBreakMinutes, 2),
        'payable_hours' => $allPayableHoursKnown
            ? round($payableHours, 2)
            : null,
        'gross_estimate_amount' => $allGrossAmountsKnown
            ? round($grossAmount, 2)
            : null,
        'gross_estimate_status' => $grossStatus,
        'effective_hourly_rate' => count($uniqueRates) === 1
            ? $uniqueRates[0]
            : null,
        'rate_varies' => count($uniqueRates) > 1,
        'compensation_type' => count($uniqueCompensationTypes) === 1
            ? $uniqueCompensationTypes[0]
            : null,
        'gross_estimate_reasons' => array_values(array_unique($reasons)),
        'clock_in_photo_available' => false,
        'photo_captured_at_utc' => null,
        'photo_expires_at_utc' => null,
        'breaks' => $breaks,
        'segments' => $segments,
    ];
}

function list_admin_shift_breaks(int $shiftId, array $user): array
{
    $shift = assert_shift_access($user, $shiftId);
    $query = database()->prepare(
        'SELECT id, started_at_utc, ended_at_utc,
                payment_classification, classification_note,
                recorded_by_admin_user_id, classified_by_admin_user_id,
                classified_at_utc
         FROM shift_breaks
         WHERE shift_id = :shift_id
         ORDER BY started_at_utc, id'
    );
    $query->execute(['shift_id' => $shiftId]);
    $timezone = new DateTimeZone($shift['location_timezone'] ?? 'UTC');
    $breaks = array_map(
        static function (array $row) use ($timezone): array {
            $start = new DateTimeImmutable($row['started_at_utc'], new DateTimeZone('UTC'));
            $end = $row['ended_at_utc'] === null
                ? null
                : new DateTimeImmutable($row['ended_at_utc'], new DateTimeZone('UTC'));
            return [
                'id' => (int) $row['id'],
                'started_at_utc' => $start->format('Y-m-d\TH:i:s\Z'),
                'ended_at_utc' => $end?->format('Y-m-d\TH:i:s\Z'),
                'started_at_local' => $start->setTimezone($timezone)->format(DateTimeInterface::ATOM),
                'ended_at_local' => $end?->setTimezone($timezone)->format(DateTimeInterface::ATOM),
                'started_at_local_edit' => $start->setTimezone($timezone)
                    ->format('Y-m-d\TH:i:s'),
                'ended_at_local_edit' => $end?->setTimezone($timezone)
                    ->format('Y-m-d\TH:i:s'),
                'payment_classification' => $row['payment_classification'],
                'classification_note' => $row['classification_note'],
                'recorded_by_admin_user_id' => $row['recorded_by_admin_user_id'] === null
                    ? null
                    : (int) $row['recorded_by_admin_user_id'],
                'classified_by_admin_user_id' => $row['classified_by_admin_user_id'] === null
                    ? null
                    : (int) $row['classified_by_admin_user_id'],
                'classified_at_utc' => $row['classified_at_utc'],
            ];
        },
        $query->fetchAll()
    );
    return [
        'shift_id' => $shiftId,
        'break_tracking_complete' => (bool) $shift['break_tracking_complete'],
        'breaks' => $breaks,
    ];
}

function validate_break_reason(mixed $value): string
{
    $reason = trim(is_string($value) ? $value : '');
    if (strlen($reason) < 5 || strlen($reason) > 500) {
        throw new ApiException(
            400,
            'invalid_reason',
            'Provide a break correction reason between 5 and 500 characters.'
        );
    }
    return $reason;
}

function validate_break_classification(mixed $value): string
{
    if (!is_string($value) || !in_array($value, ['unclassified', 'paid', 'unpaid'], true)) {
        throw new ApiException(
            400,
            'invalid_break_classification',
            'Choose unclassified, paid, or unpaid for the break.'
        );
    }
    return $value;
}

function validate_admin_break_interval(
    array $shift,
    string $startedAtUtc,
    string $endedAtUtc
): void {
    $start = new DateTimeImmutable($startedAtUtc, new DateTimeZone('UTC'));
    $end = new DateTimeImmutable($endedAtUtc, new DateTimeZone('UTC'));
    $shiftStart = new DateTimeImmutable(
        $shift['clocked_in_at_utc'],
        new DateTimeZone('UTC')
    );
    $shiftEnd = $shift['clocked_out_at_utc'] === null
        ? new DateTimeImmutable('now', new DateTimeZone('UTC'))
        : new DateTimeImmutable(
            $shift['clocked_out_at_utc'],
            new DateTimeZone('UTC')
        );
    if ($end <= $start || $start < $shiftStart || $end > $shiftEnd) {
        throw new ApiException(
            400,
            'invalid_break_interval',
            'The break must be inside the shift and end after it starts.'
        );
    }
}

function assert_no_overlapping_shift_break(
    PDO $pdo,
    int $shiftId,
    string $startedAtUtc,
    string $endedAtUtc,
    ?int $exceptBreakId = null
): void {
    $sql = 'SELECT id FROM shift_breaks
            WHERE shift_id = :shift_id
              AND started_at_utc < :new_end
              AND (ended_at_utc IS NULL OR ended_at_utc > :new_start)';
    $params = [
        'shift_id' => $shiftId,
        'new_start' => $startedAtUtc,
        'new_end' => $endedAtUtc,
    ];
    if ($exceptBreakId !== null) {
        $sql .= ' AND id <> :except_break_id';
        $params['except_break_id'] = $exceptBreakId;
    }
    $query = $pdo->prepare($sql . ' LIMIT 1');
    $query->execute($params);
    if ($query->fetchColumn() !== false) {
        throw new ApiException(
            409,
            'break_overlap',
            'Break intervals for a shift cannot overlap.'
        );
    }
}

function create_admin_shift_break(int $shiftId, array $payload, array $user): array
{
    $reason = validate_break_reason($payload['reason'] ?? null);
    $classification = validate_break_classification(
        $payload['payment_classification'] ?? null
    );
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $shift = assert_shift_access($user, $shiftId, forUpdate: true);
        if ($shift['clocked_out_at_utc'] === null) {
            throw new ApiException(
                409,
                'shift_open',
                'Add a manual break after the shift is closed.'
            );
        }
        $timezone = is_string($shift['location_timezone'] ?? null)
            ? $shift['location_timezone']
            : 'UTC';
        $startedAtUtc = parse_admin_datetime(
            $payload['started_at'] ?? null,
            'break start',
            $timezone
        );
        $endedAtUtc = parse_admin_datetime(
            $payload['ended_at'] ?? null,
            'break end',
            $timezone
        );
        if ($startedAtUtc === null || $endedAtUtc === null) {
            throw new ApiException(
                400,
                'invalid_break_interval',
                'Both break start and end times are required.'
            );
        }
        validate_admin_break_interval($shift, $startedAtUtc, $endedAtUtc);
        assert_no_overlapping_shift_break($pdo, $shiftId, $startedAtUtc, $endedAtUtc);
        $insert = $pdo->prepare(
            'INSERT INTO shift_breaks (
                shift_id, started_at_utc, ended_at_utc,
                payment_classification, classification_note,
                recorded_by_admin_user_id, classified_by_admin_user_id,
                classified_at_utc
             ) VALUES (
                :shift_id, :started_at, :ended_at,
                :classification, :reason,
                :admin_user_id, :classified_by,
                :classified_at
             )'
        );
        $insert->execute([
            'shift_id' => $shiftId,
            'started_at' => $startedAtUtc,
            'ended_at' => $endedAtUtc,
            'classification' => $classification,
            'reason' => $reason,
            'admin_user_id' => $user['id'],
            'classified_by' => $classification === 'unclassified' ? null : $user['id'],
            'classified_at' => $classification === 'unclassified'
                ? null
                : gmdate('Y-m-d H:i:s'),
        ]);
        $breakId = (int) $pdo->lastInsertId();
        $audit = $pdo->prepare(
            'INSERT INTO shift_break_adjustments (
                shift_break_id, admin_user_id, action, reason,
                new_started_at_utc, new_ended_at_utc,
                new_payment_classification
             ) VALUES (
                :shift_break_id, :admin_user_id, \'created\', :reason,
                :started_at, :ended_at, :classification
             )'
        );
        $audit->execute([
            'shift_break_id' => $breakId,
            'admin_user_id' => $user['id'],
            'reason' => $reason,
            'started_at' => $startedAtUtc,
            'ended_at' => $endedAtUtc,
            'classification' => $classification,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['id' => $breakId, 'status' => 'created'];
}

function update_admin_shift_break(
    int $shiftId,
    int $breakId,
    array $payload,
    array $user
): array {
    $reason = validate_break_reason($payload['reason'] ?? null);
    $classification = validate_break_classification(
        $payload['payment_classification'] ?? null
    );
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $shift = assert_shift_access($user, $shiftId, forUpdate: true);
        if ($shift['clocked_out_at_utc'] === null) {
            throw new ApiException(
                409,
                'shift_open',
                'Correct breaks after the shift is closed.'
            );
        }
        $breakQuery = $pdo->prepare(
            'SELECT id, started_at_utc, ended_at_utc, payment_classification
             FROM shift_breaks
             WHERE id = :id AND shift_id = :shift_id
             FOR UPDATE'
        );
        $breakQuery->execute(['id' => $breakId, 'shift_id' => $shiftId]);
        $existing = $breakQuery->fetch();
        if ($existing === false) {
            throw new ApiException(404, 'break_not_found', 'The break was not found.');
        }
        $timezone = is_string($shift['location_timezone'] ?? null)
            ? $shift['location_timezone']
            : 'UTC';
        $startedAtUtc = parse_admin_datetime(
            $payload['started_at'] ?? null,
            'break start',
            $timezone
        );
        $endedAtUtc = parse_admin_datetime(
            $payload['ended_at'] ?? null,
            'break end',
            $timezone
        );
        if ($startedAtUtc === null || $endedAtUtc === null) {
            throw new ApiException(
                400,
                'invalid_break_interval',
                'Both break start and end times are required.'
            );
        }
        validate_admin_break_interval($shift, $startedAtUtc, $endedAtUtc);
        assert_no_overlapping_shift_break(
            $pdo,
            $shiftId,
            $startedAtUtc,
            $endedAtUtc,
            $breakId
        );
        $update = $pdo->prepare(
            'UPDATE shift_breaks
             SET started_at_utc = :started_at,
                 ended_at_utc = :ended_at,
                 payment_classification = :classification,
                 classification_note = :reason,
                 classified_by_admin_user_id = :classified_by,
                 classified_at_utc = :classified_at
             WHERE id = :id AND shift_id = :shift_id'
        );
        $update->execute([
            'started_at' => $startedAtUtc,
            'ended_at' => $endedAtUtc,
            'classification' => $classification,
            'reason' => $reason,
            'classified_by' => $classification === 'unclassified' ? null : $user['id'],
            'classified_at' => $classification === 'unclassified'
                ? null
                : gmdate('Y-m-d H:i:s'),
            'id' => $breakId,
            'shift_id' => $shiftId,
        ]);
        $audit = $pdo->prepare(
            'INSERT INTO shift_break_adjustments (
                shift_break_id, admin_user_id, action, reason,
                old_started_at_utc, old_ended_at_utc, old_payment_classification,
                new_started_at_utc, new_ended_at_utc, new_payment_classification
             ) VALUES (
                :shift_break_id, :admin_user_id, \'updated\', :reason,
                :old_started_at, :old_ended_at, :old_classification,
                :new_started_at, :new_ended_at, :new_classification
             )'
        );
        $audit->execute([
            'shift_break_id' => $breakId,
            'admin_user_id' => $user['id'],
            'reason' => $reason,
            'old_started_at' => $existing['started_at_utc'],
            'old_ended_at' => $existing['ended_at_utc'],
            'old_classification' => $existing['payment_classification'],
            'new_started_at' => $startedAtUtc,
            'new_ended_at' => $endedAtUtc,
            'new_classification' => $classification,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['status' => 'updated'];
}

function update_admin_shift_break_tracking(
    int $shiftId,
    array $payload,
    array $user
): array {
    $complete = $payload['complete'] ?? null;
    if (!is_bool($complete)) {
        throw new ApiException(
            400,
            'invalid_break_tracking',
            'The break-tracking status must be true or false.'
        );
    }
    $reason = validate_break_reason($payload['reason'] ?? null);
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $shift = assert_shift_access($user, $shiftId, forUpdate: true);
        if ($shift['clocked_out_at_utc'] === null) {
            throw new ApiException(
                409,
                'shift_open',
                'Break tracking can be reviewed after the shift is closed.'
            );
        }
        if ($complete) {
            $openBreak = $pdo->prepare(
                'SELECT id FROM shift_breaks
                 WHERE shift_id = :shift_id AND ended_at_utc IS NULL
                 LIMIT 1'
            );
            $openBreak->execute(['shift_id' => $shiftId]);
            if ($openBreak->fetchColumn() !== false) {
                throw new ApiException(
                    409,
                    'break_in_progress',
                    'End all breaks before marking break tracking complete.'
                );
            }
        }
        $oldComplete = (bool) $shift['break_tracking_complete'];
        if ($oldComplete !== $complete) {
            $update = $pdo->prepare(
                'UPDATE shifts SET break_tracking_complete = :complete
                 WHERE id = :shift_id'
            );
            $update->execute([
                'complete' => $complete ? 1 : 0,
                'shift_id' => $shiftId,
            ]);
            $audit = $pdo->prepare(
                'INSERT INTO shift_break_tracking_adjustments (
                    shift_id, admin_user_id, reason,
                    old_break_tracking_complete, new_break_tracking_complete
                 ) VALUES (
                    :shift_id, :admin_user_id, :reason, :old_complete, :new_complete
                 )'
            );
            $audit->execute([
                'shift_id' => $shiftId,
                'admin_user_id' => $user['id'],
                'reason' => $reason,
                'old_complete' => $oldComplete ? 1 : 0,
                'new_complete' => $complete ? 1 : 0,
            ]);
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['shift_id' => $shiftId, 'break_tracking_complete' => $complete];
}

function location_validation_policy(array $user): array
{
    $query = database()->prepare(
        'SELECT location_verification_required, clock_in_photo_required
         FROM organizations
         WHERE id = :organization_id'
    );
    $query->execute(['organization_id' => $user['organization_id']]);
    $organization = $query->fetch();
    if ($organization === false) {
        throw new ApiException(404, 'organization_not_found', 'The organization was not found.');
    }

    return [
        'available' => organization_has_plan_feature(
            (int) $user['organization_id'],
            'location_verification'
        ),
        'schedule_calendar_available' => organization_has_plan_feature(
            (int) $user['organization_id'],
            'schedule_calendar'
        ),
        'daily_gross_estimates_available' => organization_has_plan_feature(
            (int) $user['organization_id'],
            'daily_gross_estimates'
        ),
        'payroll_export_available' => organization_has_plan_feature(
            (int) $user['organization_id'],
            'payroll_export'
        ),
        'organization_required' => (bool) $organization['location_verification_required'],
        'clock_in_photo_available' => organization_has_plan_feature(
            (int) $user['organization_id'],
            'clock_in_photos'
        ),
        'organization_clock_in_photo_required' =>
            (bool) $organization['clock_in_photo_required'],
    ];
}

function update_organization_clock_in_photo_policy(
    array $payload,
    array $user
): array {
    $required = $payload['required'] ?? null;
    if (!is_bool($required)) {
        throw new ApiException(
            400,
            'invalid_photo_policy',
            'The organization photo policy must be true or false.'
        );
    }
    if (
        $required &&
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
    $query = database()->prepare(
        'UPDATE organizations
         SET clock_in_photo_required = :required
         WHERE id = :organization_id'
    );
    $query->execute([
        'required' => $required ? 1 : 0,
        'organization_id' => $user['organization_id'],
    ]);
    $policy = location_validation_policy($user);
    return [
        'available' => $policy['clock_in_photo_available'],
        'organization_required' => $policy['organization_clock_in_photo_required'],
    ];
}

function update_organization_location_validation(
    array $payload,
    array $user
): array {
    $required = $payload['required'] ?? null;
    if (!is_bool($required)) {
        throw new ApiException(400, 'invalid_location_policy', 'The policy must be true or false.');
    }
    if (
        $required &&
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

    $query = database()->prepare(
        'UPDATE organizations
         SET location_verification_required = :required
         WHERE id = :organization_id'
    );
    $query->execute([
        'required' => $required ? 1 : 0,
        'organization_id' => $user['organization_id'],
    ]);

    return location_validation_policy($user);
}

function employee_location_validation_policy(
    int $employeeId,
    array $user
): array {
    $query = database()->prepare(
        'SELECT el.location_id, l.name,
                e.location_verification_required AS employee_required,
                l.location_verification_required AS location_required,
                o.location_verification_required AS organization_required
         FROM employee_locations AS el
         INNER JOIN employees AS e ON e.id = el.employee_id
         INNER JOIN locations AS l ON l.id = el.location_id
         INNER JOIN organizations AS o ON o.id = e.organization_id
         WHERE el.employee_id = :employee_id
           AND e.organization_id = :organization_id
           AND l.is_active = 1
         ORDER BY l.name'
    );
    $query->execute([
        'employee_id' => $employeeId,
        'organization_id' => $user['organization_id'],
    ]);
    $available = organization_has_plan_feature(
        (int) $user['organization_id'],
        'location_verification'
    );
    $locations = array_map(
        static function (array $row) use ($available): array {
            $override = $row['employee_required'];
            $locationSetting = $row['location_required'];
            $effective = $override !== null
                ? (bool) $override
                : ($locationSetting !== null
                    ? (bool) $locationSetting
                    : (bool) $row['organization_required']);
            return [
                'id' => (int) $row['location_id'],
                'name' => $row['name'],
                'override' => $override === null ? null : (bool) $override,
                'effective_required' => $available && $effective,
            ];
        },
        $query->fetchAll()
    );

    return ['available' => $available, 'locations' => $locations];
}

function update_employee_location_validation(
    int $employeeId,
    array $payload,
    array $user
): array {
    assert_employee_access($user, $employeeId);
    if (!array_key_exists('required', $payload)) {
        throw new ApiException(400, 'invalid_location_policy', 'Choose a location validation policy.');
    }
    $required = $payload['required'];
    if ($required !== null && !is_bool($required)) {
        throw new ApiException(
            400,
            'invalid_location_policy',
            'Choose required, not required, or inherited location validation.'
        );
    }
    if (
        $required === true &&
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
    $assigned = database()->prepare(
        'SELECT 1 FROM employee_locations
         WHERE employee_id = :employee_id LIMIT 1'
    );
    $assigned->execute(['employee_id' => $employeeId]);
    if ($assigned->fetchColumn() === false) {
        throw new ApiException(
            404,
            'no_assigned_location',
            'The employee has no assigned work locations.'
        );
    }
    $update = database()->prepare(
        'UPDATE employees
         SET location_verification_required = :required
         WHERE id = :employee_id AND organization_id = :organization_id'
    );
    $update->execute([
        'required' => $required === null ? null : ($required ? 1 : 0),
        'employee_id' => $employeeId,
        'organization_id' => $user['organization_id'],
    ]);
    return employee_location_validation_policy($employeeId, $user);
}

function calendar_range_from_query(): array
{
    $from = valid_iso_date($_GET['from'] ?? null, 'calendar start');
    $to = valid_iso_date($_GET['to'] ?? null, 'calendar end');
    $fromDate = new DateTimeImmutable($from);
    $toDate = new DateTimeImmutable($to);
    if ($toDate < $fromDate || (int) $fromDate->diff($toDate)->format('%a') > 61) {
        throw new ApiException(
            400,
            'invalid_calendar_range',
            'The calendar range must be between 1 and 62 days.'
        );
    }
    return [$from, $to, $fromDate, $toDate];
}

function calendar_query_filter(array $user, ?int $locationId): array
{
    if ($locationId !== null) {
        assert_location_access($user, $locationId);
        return [$locationId];
    }
    if ($user['role'] === 'admin') {
        return [];
    }
    return manager_location_ids($user);
}

function admin_schedule_calendar(
    array $user,
    ?string $requestedFrom = null,
    ?string $requestedTo = null,
    ?int $requestedLocationId = null
): array
{
    if ($requestedFrom === null && $requestedTo === null) {
        [$from, $to, $fromDate, $toDate] = calendar_range_from_query();
        $locationId = null;
        if (isset($_GET['location_id'])) {
            if (
                !ctype_digit((string) $_GET['location_id']) ||
                (int) $_GET['location_id'] < 1
            ) {
                throw new ApiException(400, 'invalid_location', 'The location filter is invalid.');
            }
            $locationId = (int) $_GET['location_id'];
        }
    } else {
        if ($requestedFrom === null || $requestedTo === null) {
            throw new ApiException(
                400,
                'invalid_calendar_range',
                'Both calendar start and end dates are required.'
            );
        }
        $from = valid_iso_date($requestedFrom, 'calendar start');
        $to = valid_iso_date($requestedTo, 'calendar end');
        $fromDate = new DateTimeImmutable($from);
        $toDate = new DateTimeImmutable($to);
        if (
            $toDate < $fromDate ||
            (int) $fromDate->diff($toDate)->format('%a') > 61
        ) {
            throw new ApiException(
                400,
                'invalid_calendar_range',
                'The calendar range must be between 1 and 62 days.'
            );
        }
        $locationId = $requestedLocationId;
    }
    $visibleLocationIds = calendar_query_filter($user, $locationId);

    $sql = 'SELECT e.id AS employee_id, e.full_name,
                   l.id AS location_id, l.name AS location_name,
                   l.timezone, l.jurisdiction, l.quebec_easter_holiday
            FROM employees AS e
            INNER JOIN employee_locations AS el ON el.employee_id = e.id
            INNER JOIN locations AS l ON l.id = el.location_id
            WHERE e.organization_id = :organization_id
              AND e.is_active = 1 AND l.is_active = 1';
    $params = ['organization_id' => $user['organization_id']];
    if ($visibleLocationIds !== []) {
        [$in, $locationParams] = calendar_in_params('visible_location', $visibleLocationIds);
        $sql .= ' AND l.id IN (' . $in . ')';
        $params += $locationParams;
    } elseif ($user['role'] !== 'admin') {
        return ['from' => $from, 'to' => $to, 'events' => []];
    }
    if ($user['role'] !== 'admin') {
        $sql .= ' AND EXISTS (
                    SELECT 1 FROM admin_locations AS al
                    WHERE al.location_id = l.id AND al.admin_user_id = :admin_user_id
                  )';
        $params['admin_user_id'] = $user['id'];
    }
    $sql .= ' ORDER BY e.full_name, l.name';
    $assignmentQuery = database()->prepare($sql);
    $assignmentQuery->execute($params);
    $employeeNames = [];
    $locations = [];
    $employeeLocations = [];
    foreach ($assignmentQuery->fetchAll() as $row) {
        $employeeId = (int) $row['employee_id'];
        $locationId = (int) $row['location_id'];
        $employeeNames[$employeeId] = $row['full_name'];
        $locations[$locationId] = [
            'id' => $locationId,
            'name' => $row['location_name'],
            'timezone' => $row['timezone'],
            'jurisdiction' => $row['jurisdiction'],
            'quebec_easter_holiday' => $row['quebec_easter_holiday'],
        ];
        $employeeLocations[$employeeId][$locationId] = true;
    }
    if ($employeeNames === []) {
        return ['from' => $from, 'to' => $to, 'events' => []];
    }

    $employeeIds = array_keys($employeeNames);
    [$employeeIn, $employeeParams] = calendar_in_params('employee', $employeeIds);
    $events = [];
    $dayOffMap = [];
    $dayOffQuery = database()->prepare(
        'SELECT d.id, d.employee_id, d.location_id, d.shift_date, d.reason,
                e.full_name, l.name AS location_name
         FROM employee_schedule_day_offs AS d
         INNER JOIN employees AS e ON e.id = d.employee_id
         LEFT JOIN locations AS l ON l.id = d.location_id
         WHERE d.employee_id IN (' . $employeeIn . ')
           AND d.shift_date BETWEEN :calendar_start AND :calendar_end
           AND d.cancelled_at_utc IS NULL
         ORDER BY d.shift_date, e.full_name'
    );
    $dayOffQuery->execute($employeeParams + [
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    foreach ($dayOffQuery->fetchAll() as $row) {
        $employeeId = (int) $row['employee_id'];
        $day = $row['shift_date'];
        $locationId = $row['location_id'] === null ? null : (int) $row['location_id'];
        if ($locationId !== null && !isset($employeeLocations[$employeeId][$locationId])) {
            continue;
        }
        $dayOffMap[$employeeId][$day][$locationId ?? 0] = true;
        $events[] = [
            'type' => 'day_off',
            'id' => (int) $row['id'],
            'date' => $day,
            'employee_id' => $employeeId,
            'employee_name' => $row['full_name'],
            'location_id' => $locationId,
            'location_name' => $row['location_name'],
            'reason' => $row['reason'],
        ];
    }

    $closureQuery = database()->prepare(
        'SELECT c.id, c.location_id, c.start_date, c.end_date, c.reason,
                l.name AS location_name
         FROM organization_schedule_closures AS c
         LEFT JOIN locations AS l ON l.id = c.location_id
         WHERE c.organization_id = :organization_id
           AND c.cancelled_at_utc IS NULL
           AND c.start_date <= :calendar_end
           AND c.end_date >= :calendar_start
         ORDER BY c.start_date'
    );
    $closureQuery->execute([
        'organization_id' => $user['organization_id'],
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $closuresByDate = [];
    foreach ($closureQuery->fetchAll() as $row) {
        $closureLocationId = $row['location_id'] === null ? null : (int) $row['location_id'];
        if (
            $closureLocationId !== null &&
            !in_array($closureLocationId, array_keys($locations), true)
        ) {
            continue;
        }
        $closureStart = new DateTimeImmutable($row['start_date']);
        $closureEnd = new DateTimeImmutable($row['end_date']);
        for ($date = $closureStart > $fromDate ? $closureStart : $fromDate;
             $date <= ($closureEnd < $toDate ? $closureEnd : $toDate);
             $date = $date->modify('+1 day')) {
            $dateString = $date->format('Y-m-d');
            $closuresByDate[$dateString][$closureLocationId ?? 0] = true;
            $events[] = [
                'type' => 'closure',
                'id' => (int) $row['id'],
                'date' => $dateString,
                'location_id' => $closureLocationId,
                'location_name' => $row['location_name'],
                'reason' => $row['reason'],
            ];
        }
    }

    $scheduleQuery = database()->prepare(
        'SELECT s.employee_id, s.effective_from, s.effective_to,
                d.weekday, d.location_id, d.start_time, d.end_time,
                d.unpaid_break_minutes
         FROM employee_schedules AS s
         INNER JOIN employee_schedule_days AS d ON d.schedule_id = s.id
         WHERE s.employee_id IN (' . $employeeIn . ')
           AND s.superseded_at_utc IS NULL
           AND s.effective_from <= :calendar_end
           AND (s.effective_to IS NULL OR s.effective_to >= :calendar_start)
         ORDER BY s.employee_id, s.effective_from DESC'
    );
    $scheduleQuery->execute($employeeParams + [
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $schedules = [];
    foreach ($scheduleQuery->fetchAll() as $row) {
        $employeeId = (int) $row['employee_id'];
        $locationId = (int) $row['location_id'];
        if (!isset($locations[$locationId])) {
            continue;
        }
        $schedules[$employeeId][] = [
            'effective_from' => $row['effective_from'],
            'effective_to' => $row['effective_to'],
            'weekday' => (int) $row['weekday'],
            'location_id' => $locationId,
            'start_time' => substr($row['start_time'], 0, 5),
            'end_time' => substr($row['end_time'], 0, 5),
            'unpaid_break_minutes' => (int) $row['unpaid_break_minutes'],
        ];
    }

    $specialQuery = database()->prepare(
        'SELECT s.id, s.employee_id, s.location_id, s.shift_date,
                s.start_time, s.end_time, s.unpaid_break_minutes, s.note
         FROM employee_special_shifts AS s
         WHERE s.employee_id IN (' . $employeeIn . ')
           AND s.shift_date BETWEEN :calendar_start AND :calendar_end
           AND s.status = \'scheduled\'
         ORDER BY s.shift_date, s.start_time'
    );
    $specialQuery->execute($employeeParams + [
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $specialByDate = [];
    foreach ($specialQuery->fetchAll() as $row) {
        $employeeId = (int) $row['employee_id'];
        $locationId = (int) $row['location_id'];
        if (!isset($locations[$locationId])) {
            continue;
        }
        $specialByDate[$row['shift_date']][$employeeId][$locationId] = $row;
    }

    $utcStart = (new DateTimeImmutable($from . 'T00:00:00', new DateTimeZone('UTC')))
        ->modify('-2 days');
    $utcEnd = (new DateTimeImmutable($to . 'T23:59:59', new DateTimeZone('UTC')))
        ->modify('+2 days');
    $actualQuery = database()->prepare(
        'SELECT s.id, s.employee_id, s.location_id,
                s.clocked_in_at_utc, s.clocked_out_at_utc,
                s.break_tracking_complete, s.updated_at_utc,
                e.full_name AS employee_name, l.updated_at_utc AS location_updated_at_utc
         FROM shifts AS s
         INNER JOIN employees AS e ON e.id = s.employee_id
         LEFT JOIN locations AS l ON l.id = s.location_id
         WHERE s.employee_id IN (' . $employeeIn . ')
           AND s.clocked_in_at_utc < :utc_end
           AND (s.clocked_out_at_utc IS NULL OR s.clocked_out_at_utc > :utc_start)
         ORDER BY s.clocked_in_at_utc'
    );
    $actualQuery->execute($employeeParams + [
        'utc_start' => $utcStart->format('Y-m-d H:i:s'),
        'utc_end' => $utcEnd->format('Y-m-d H:i:s'),
    ]);
    $actualShifts = $actualQuery->fetchAll();
    $breaksByShift = [];
    if ($actualShifts !== []) {
        $shiftIds = array_map(
            static fn (array $shift): int => (int) $shift['id'],
            $actualShifts
        );
        [$shiftIn, $shiftParams] = calendar_in_params('break_shift', $shiftIds);
        $breakQuery = database()->prepare(
            'SELECT id, shift_id, started_at_utc, ended_at_utc,
                    payment_classification, classification_note, updated_at_utc
             FROM shift_breaks
             WHERE shift_id IN (' . $shiftIn . ')
             ORDER BY started_at_utc, id'
        );
        $breakQuery->execute($shiftParams);
        foreach ($breakQuery->fetchAll() as $break) {
            $shiftId = (int) $break['shift_id'];
            $breaksByShift[$shiftId][] = $break;
            if (
                !isset($breaksUpdatedAtByShift[$shiftId]) ||
                $break['updated_at_utc'] > $breaksUpdatedAtByShift[$shiftId]
            ) {
                $breaksUpdatedAtByShift[$shiftId] = $break['updated_at_utc'];
            }
        }
    }
    $actualByDate = [];
    $payHistoryByEmployee = [];
    $compensationByEmployeeDate = [];
    $breaksUpdatedAtByShift = [];
    $canViewCompensation = $user['role'] === 'admin' &&
        organization_has_plan_feature(
            (int) $user['organization_id'],
            'daily_gross_estimates'
        );
    foreach ($actualShifts as $row) {
        $employeeId = (int) $row['employee_id'];
        $locationId = $row['location_id'] === null ? 0 : (int) $row['location_id'];
        $location = $locations[$locationId] ?? null;
        if ($location === null) {
            continue;
        }
        foreach (calendar_actual_shift_segments($row, $location, $from, $to) as $segment) {
            $breakSummary = calendar_breaks_in_segment(
                $breaksByShift[(int) $row['id']] ?? [],
                $segment['_segment_start_timestamp'],
                $segment['_segment_end_timestamp'],
                new DateTimeZone($location['timezone'])
            );
            $breakTrackingComplete = (bool) $row['break_tracking_complete'];
            $payableHours = !$breakTrackingComplete ||
                    $breakSummary['unclassified_break_count'] > 0 ||
                    $segment['status'] !== 'worked'
                ? null
                : round(
                    max(0, $segment['hours'] - $breakSummary['unpaid_minutes'] / 60),
                    2
                );
            $compensationKey = $employeeId . ':' . $segment['date'];
            if (
                $canViewCompensation &&
                !array_key_exists($compensationKey, $compensationByEmployeeDate)
            ) {
                $compensationByEmployeeDate[$compensationKey] =
                    active_employee_compensation($employeeId, $segment['date']);
            }
            $compensation = $canViewCompensation
                ? ($compensationByEmployeeDate[$compensationKey] ?? null)
                : null;
            $grossEstimate = $canViewCompensation
                ? calendar_gross_estimate(
                    $compensation,
                    $payableHours,
                    $segment['status'],
                    $breakTrackingComplete,
                    $breakSummary['unclassified_break_count']
                )
                : [
                    'amount' => null,
                    'status' => 'not_available',
                    'reason' => null,
                    'note' => null,
                    'scope' => null,
                    'hourly_rate' => null,
                ];

            if ($canViewCompensation && !isset($payHistoryByEmployee[$employeeId])) {
                $payHistoryByEmployee[$employeeId] = list_employee_pay_history($employeeId);
            }
            $regularScheduledDay = calendar_employee_scheduled_on(
                $schedules,
                $employeeId,
                $segment['date'],
                $locationId
            );
            $holidayEvent = !$canViewCompensation ||
                    $payableHours === null ||
                    $compensation === null
                ? []
                : calendar_shift_event(
                    $employeeId,
                    $segment['date'],
                    $locationId,
                    $location,
                    $segment['start_time'],
                    $segment['end_time'],
                    $payableHours,
                    'actual',
                    $payHistoryByEmployee[$employeeId],
                    $regularScheduledDay,
                    false,
                    true
                );
            unset(
                $segment['_segment_start_timestamp'],
                $segment['_segment_end_timestamp']
            );
            $segment['employee_id'] = $employeeId;
            $segment['employee_name'] = $row['employee_name'];
            $segment['location_id'] = $locationId;
            $segment['location_name'] = $location['name'];
            $segment['timezone'] = $location['timezone'];
            $segment['hours_elapsed'] = $segment['hours'];
            $segment['break_tracking_complete'] = $breakTrackingComplete;
            $segment['breaks'] = $breakSummary['breaks'];
            $segment['unclassified_break_count'] =
                $breakSummary['unclassified_break_count'];
            $segment['unpaid_break_minutes'] = $breakSummary['unpaid_minutes'];
            $segment['payable_hours'] = $canViewCompensation ? $payableHours : null;
            $segment['compensation_type'] =
                $canViewCompensation ? ($compensation['compensation_type'] ?? null) : null;
            $segment['effective_hourly_rate'] = $grossEstimate['hourly_rate'];
            $segment['gross_estimate_amount'] = $grossEstimate['amount'];
            $segment['gross_estimate_status'] = $grossEstimate['status'];
            $segment['gross_estimate_reason'] = $grossEstimate['reason'];
            $segment['gross_estimate_note'] = $grossEstimate['note'];
            $segment['gross_estimate_scope'] = $grossEstimate['scope'];
            $segment['currency'] = 'CAD';
            $segment['source_shift_updated_at_utc'] = $row['updated_at_utc'];
            $segment['source_location_updated_at_utc'] =
                $row['location_updated_at_utc'];
            $segment['source_breaks_updated_at_utc'] =
                $breaksUpdatedAtByShift[(int) $row['id']] ?? null;
            $segment['source_compensation_id'] =
                $canViewCompensation && $compensation !== null
                    ? (int) $compensation['id']
                    : null;
            if (isset($holidayEvent['holiday_name'])) {
                $segment['holiday_name'] = $holidayEvent['holiday_name'];
                $segment['holiday_work_pay'] = $holidayEvent['holiday_work_pay'];
            }
            $actualByDate[$segment['date']][$employeeId][$locationId] = true;
            $events[] = $segment;
        }
    }

    $leaveQuery = database()->prepare(
        'SELECT r.id, r.employee_id, r.location_id, r.leave_type,
                r.start_date, r.end_date, r.status, r.start_time, r.end_time,
                r.reason, e.full_name, l.name AS location_name
         FROM leave_requests AS r
         INNER JOIN employees AS e ON e.id = r.employee_id
         LEFT JOIN locations AS l ON l.id = r.location_id
         WHERE r.employee_id IN (' . $employeeIn . ')
           AND r.status IN (\'pending\', \'approved\')
           AND r.start_date <= :calendar_end
           AND r.end_date >= :calendar_start'
    );
    $leaveQuery->execute($employeeParams + [
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $leaves = $leaveQuery->fetchAll();

    $holidayCache = [];
    for ($date = $fromDate; $date <= $toDate; $date = $date->modify('+1 day')) {
        $dateString = $date->format('Y-m-d');
        $weekday = (int) $date->format('N');
        foreach ($employeeNames as $employeeId => $employeeName) {
            foreach ($schedules[$employeeId] ?? [] as $schedule) {
                if (
                    $schedule['weekday'] !== $weekday ||
                    $schedule['effective_from'] > $dateString ||
                    ($schedule['effective_to'] !== null && $schedule['effective_to'] < $dateString)
                ) {
                    continue;
                }
                $locationId = $schedule['location_id'];
                if (
                    calendar_employee_day_off($dayOffMap, $employeeId, $dateString, $locationId) ||
                    calendar_date_closed($closuresByDate, $dateString, $locationId) ||
                    isset($specialByDate[$dateString][$employeeId][$locationId]) ||
                    isset($actualByDate[$dateString][$employeeId][$locationId])
                ) {
                    continue;
                }
                $duration = calendar_scheduled_hours(
                    $schedule['start_time'],
                    $schedule['end_time'],
                    $schedule['unpaid_break_minutes']
                );
                $events[] = [
                    'type' => 'scheduled',
                    'date' => $dateString,
                    'employee_id' => $employeeId,
                    'employee_name' => $employeeName,
                    'location_id' => $locationId,
                    'location_name' => $locations[$locationId]['name'],
                    'timezone' => $locations[$locationId]['timezone'],
                    'start_time' => $schedule['start_time'],
                    'end_time' => $schedule['end_time'],
                    'hours' => $duration,
                ];
            }
        }

        foreach ($specialByDate[$dateString] ?? [] as $employeeId => $byLocation) {
            foreach ($byLocation as $locationId => $special) {
                if (
                    calendar_employee_day_off($dayOffMap, (int) $employeeId, $dateString, (int) $locationId)
                ) {
                    continue;
                }
                $events[] = [
                    'type' => 'special',
                    'id' => (int) $special['id'],
                    'date' => $dateString,
                    'employee_id' => (int) $employeeId,
                    'employee_name' => $employeeNames[$employeeId],
                    'location_id' => (int) $locationId,
                    'location_name' => $locations[$locationId]['name'],
                    'timezone' => $locations[$locationId]['timezone'],
                    'start_time' => substr($special['start_time'], 0, 5),
                    'end_time' => substr($special['end_time'], 0, 5),
                    'hours' => calendar_scheduled_hours(
                        substr($special['start_time'], 0, 5),
                        substr($special['end_time'], 0, 5),
                        (int) $special['unpaid_break_minutes']
                    ),
                    'note' => $special['note'],
                ];
            }
        }

        foreach ($locations as $locationId => $location) {
            if ($locationId !== 0 && !isset($locations[$locationId])) {
                continue;
            }
            $cacheKey = $locationId . ':' . $date->format('Y');
            if (!isset($holidayCache[$cacheKey])) {
                $holidayCache[$cacheKey] = public_holidays_for_year(
                    $location['jurisdiction'],
                    (int) $date->format('Y'),
                    $location['quebec_easter_holiday']
                );
            }
            foreach ($holidayCache[$cacheKey] as $holiday) {
                if ($holiday['date'] === $dateString) {
                    $events[] = [
                        'type' => 'holiday',
                        'date' => $dateString,
                        'location_id' => $locationId,
                        'location_name' => $location['name'],
                        'name' => $holiday['name'],
                        'requires_review' => $holiday['requires_review'],
                    ];
                }
            }
        }

        foreach ($leaves as $leave) {
            if ($leave['start_date'] > $dateString || $leave['end_date'] < $dateString) {
                continue;
            }
            $leaveLocationId = (int) $leave['location_id'];
            if (!isset($locations[$leaveLocationId])) {
                continue;
            }
            $events[] = [
                'type' => 'leave',
                'id' => (int) $leave['id'],
                'date' => $dateString,
                'employee_id' => (int) $leave['employee_id'],
                'employee_name' => $leave['full_name'],
                'location_id' => $leaveLocationId,
                'location_name' => $leave['location_name'],
                'leave_type' => $leave['leave_type'],
                'status' => $leave['status'],
                'start_time' => $leave['start_time'] === null
                    ? null
                    : substr($leave['start_time'], 0, 5),
                'end_time' => $leave['end_time'] === null
                    ? null
                    : substr($leave['end_time'], 0, 5),
            ];
        }
    }

    usort($events, static function (array $left, array $right): int {
        $dateOrder = strcmp($left['date'], $right['date']);
        if ($dateOrder !== 0) {
            return $dateOrder;
        }
        $employeeOrder = strcmp(
            $left['employee_name'] ?? '',
            $right['employee_name'] ?? ''
        );
        if ($employeeOrder !== 0) {
            return $employeeOrder;
        }
        return strcmp($left['start_time'] ?? '', $right['start_time'] ?? '');
    });

    return ['from' => $from, 'to' => $to, 'events' => $events];
}

function calendar_in_params(string $prefix, array $ids): array
{
    $placeholders = [];
    $params = [];
    foreach (array_values($ids) as $index => $id) {
        $key = $prefix . '_' . $index;
        $placeholders[] = ':' . $key;
        $params[$key] = $id;
    }
    return [implode(',', $placeholders), $params];
}

function calendar_employee_day_off(
    array $dayOffMap,
    int $employeeId,
    string $date,
    int $locationId
): bool {
    return isset($dayOffMap[$employeeId][$date][0]) ||
        isset($dayOffMap[$employeeId][$date][$locationId]);
}

function calendar_date_closed(
    array $closuresByDate,
    string $date,
    int $locationId
): bool {
    return isset($closuresByDate[$date][0]) ||
        isset($closuresByDate[$date][$locationId]);
}

function calendar_scheduled_hours(
    string $startTime,
    string $endTime,
    int $breakMinutes
): float {
    $startMinutes = ((int) substr($startTime, 0, 2) * 60) +
        (int) substr($startTime, 3, 2);
    $endMinutes = ((int) substr($endTime, 0, 2) * 60) +
        (int) substr($endTime, 3, 2);
    return round(max(0, $endMinutes - $startMinutes - $breakMinutes) / 60, 2);
}

function calendar_employee_scheduled_on(
    array $schedules,
    int $employeeId,
    string $date,
    int $locationId
): bool {
    $weekday = (int) (new DateTimeImmutable($date))->format('N');
    foreach ($schedules[$employeeId] ?? [] as $schedule) {
        if (
            $schedule['location_id'] === $locationId &&
            $schedule['weekday'] === $weekday &&
            $schedule['effective_from'] <= $date &&
            ($schedule['effective_to'] === null || $schedule['effective_to'] >= $date)
        ) {
            return true;
        }
    }
    return false;
}

function calendar_breaks_in_segment(
    array $breaks,
    int $segmentStartTimestamp,
    int $segmentEndTimestamp,
    DateTimeZone $timezone
): array {
    $unpaidSeconds = 0;
    $unclassifiedBreakCount = 0;
    $breakSegments = [];
    foreach ($breaks as $break) {
        $breakStart = new DateTimeImmutable(
            $break['started_at_utc'],
            new DateTimeZone('UTC')
        );
        $breakEnd = $break['ended_at_utc'] === null
            ? new DateTimeImmutable('now', new DateTimeZone('UTC'))
            : new DateTimeImmutable(
                $break['ended_at_utc'],
                new DateTimeZone('UTC')
            );
        $overlapStart = max($segmentStartTimestamp, $breakStart->getTimestamp());
        $overlapEnd = min($segmentEndTimestamp, $breakEnd->getTimestamp());
        if ($overlapEnd <= $overlapStart) {
            continue;
        }
        $overlapMinutes = ($overlapEnd - $overlapStart) / 60;
        if ($break['payment_classification'] === 'unpaid') {
            $unpaidSeconds += $overlapEnd - $overlapStart;
        } elseif (
            $break['payment_classification'] === 'unclassified' ||
            $break['ended_at_utc'] === null
        ) {
            $unclassifiedBreakCount++;
        }
        $breakSegments[] = [
            'id' => (int) $break['id'],
            'started_at_utc' => $breakStart->format('Y-m-d\TH:i:s\Z'),
            'ended_at_utc' => $break['ended_at_utc'] === null
                ? null
                : $breakEnd->format('Y-m-d\TH:i:s\Z'),
            'started_at_local' => $breakStart
                ->setTimezone($timezone)
                ->format(DateTimeInterface::ATOM),
            'ended_at_local' => $break['ended_at_utc'] === null
                ? null
                : $breakEnd->setTimezone($timezone)->format(DateTimeInterface::ATOM),
            'segment_start_time' => (new DateTimeImmutable('@' . $overlapStart))
                ->setTimezone($timezone)
                ->format('H:i'),
            'segment_end_time' => (new DateTimeImmutable('@' . $overlapEnd))
                ->setTimezone($timezone)
                ->format('H:i'),
            'minutes' => round($overlapMinutes, 2),
            'payment_classification' => $break['payment_classification'],
            'classification_note' => $break['classification_note'],
        ];
    }
    return [
        'breaks' => $breakSegments,
        'unpaid_minutes' => round($unpaidSeconds / 60, 2),
        'unclassified_break_count' => $unclassifiedBreakCount,
    ];
}

function calendar_gross_estimate(
    ?array $compensation,
    ?float $payableHours,
    string $shiftStatus,
    bool $breakTrackingComplete,
    int $unclassifiedBreakCount
): array {
    $result = [
        'amount' => null,
        'status' => 'requires_review',
        'reason' => null,
        'note' => null,
        'scope' => null,
        'hourly_rate' => null,
    ];
    if ($compensation !== null) {
        $result['hourly_rate'] = (float) $compensation['hourly_equivalent'];
        $result['scope'] = $compensation['compensation_type'] === 'hourly'
            ? 'hourly_base_wages'
            : 'hourly_equivalent_labor_cost';
    }
    if ($shiftStatus !== 'worked') {
        $result['reason'] = 'The shift is still in progress.';
        return $result;
    }
    if (!$breakTrackingComplete) {
        $result['reason'] = 'The break record has not been confirmed.';
        return $result;
    }
    if ($unclassifiedBreakCount > 0) {
        $result['reason'] = 'Classify each break as paid or unpaid.';
        return $result;
    }
    if ($compensation === null) {
        $result['reason'] = 'No effective compensation record exists for this date.';
        return $result;
    }
    if ($payableHours === null || $payableHours < 0) {
        $result['reason'] = 'Payable hours could not be determined.';
        return $result;
    }

    $hourlyRate = (float) $compensation['hourly_equivalent'];
    $result['amount'] = round($hourlyRate * $payableHours, 2);
    if ($compensation['compensation_type'] === 'hourly') {
        $result['status'] = 'estimated';
        $result['note'] =
            'Base wages only; overtime, holiday premiums, vacation pay, and deductions are excluded.';
        return $result;
    }

    $result['reason'] =
        'Annual salary allocation is shown as an hourly-equivalent labor estimate.';
    $result['note'] =
        'This is an hourly-equivalent labor-cost estimate, not the daily salary payment.';
    $result['scope'] = 'hourly_equivalent_labor_cost';
    return $result;
}

function calendar_actual_shift_segments(
    array $shift,
    array $location,
    string $from,
    string $to
): array {
    $timezone = new DateTimeZone($location['timezone']);
    $startUtc = new DateTimeImmutable(
        $shift['clocked_in_at_utc'],
        new DateTimeZone('UTC')
    );
    $endUtc = $shift['clocked_out_at_utc'] === null
        ? new DateTimeImmutable('now', new DateTimeZone('UTC'))
        : new DateTimeImmutable(
            $shift['clocked_out_at_utc'],
            new DateTimeZone('UTC')
        );
    if ($endUtc <= $startUtc) {
        return [];
    }
    $localStart = $startUtc->setTimezone($timezone);
    $localEnd = $endUtc->setTimezone($timezone);
    $segments = [];
    for (
        $date = new DateTimeImmutable($localStart->format('Y-m-d'));
        $date <= new DateTimeImmutable($localEnd->format('Y-m-d'));
        $date = $date->modify('+1 day')
    ) {
        $dateString = $date->format('Y-m-d');
        if ($dateString < $from || $dateString > $to) {
            continue;
        }
        $dayStartLocal = new DateTimeImmutable(
            $dateString . ' 00:00:00',
            $timezone
        );
        $dayStartUtc = $dayStartLocal->setTimezone(new DateTimeZone('UTC'));
        $dayEndUtc = $dayStartLocal
            ->modify('+1 day')
            ->setTimezone(new DateTimeZone('UTC'));
        $segmentStart = $startUtc > $dayStartUtc ? $startUtc : $dayStartUtc;
        $segmentEnd = $endUtc < $dayEndUtc ? $endUtc : $dayEndUtc;
        if ($segmentEnd <= $segmentStart) {
            continue;
        }
        $segments[] = [
            'type' => 'actual',
            'id' => (int) $shift['id'],
            'date' => $dateString,
            'start_time' => $segmentStart->setTimezone($timezone)->format('H:i'),
            'end_time' => $segmentEnd->setTimezone($timezone)->format('H:i'),
            'hours' => round(
                ($segmentEnd->getTimestamp() - $segmentStart->getTimestamp()) / 3600,
                2
            ),
            '_segment_start_timestamp' => $segmentStart->getTimestamp(),
            '_segment_end_timestamp' => $segmentEnd->getTimestamp(),
            'status' => $shift['clocked_out_at_utc'] === null
                ? 'in_progress'
                : 'worked',
        ];
    }
    return $segments;
}

function validate_calendar_employee_ids(mixed $value): array
{
    if (!is_array($value) || $value === [] || count($value) > 500) {
        throw new ApiException(
            400,
            'invalid_employees',
            'Select between 1 and 500 employees.'
        );
    }
    $ids = [];
    foreach ($value as $id) {
        if (
            (!is_int($id) && !(is_string($id) && ctype_digit($id))) ||
            (int) $id < 1
        ) {
            throw new ApiException(400, 'invalid_employees', 'The employee selection is invalid.');
        }
        $ids[] = (int) $id;
    }
    if (count(array_unique($ids)) !== count($ids)) {
        throw new ApiException(400, 'invalid_employees', 'Select each employee only once.');
    }
    sort($ids);
    return $ids;
}

function validate_calendar_reason(mixed $value): string
{
    if (!is_string($value) || trim($value) === '' || strlen(trim($value)) > 255) {
        throw new ApiException(
            400,
            'invalid_reason',
            'Enter a reason up to 255 characters.'
        );
    }
    return trim($value);
}

function create_calendar_day_offs(array $payload, array $user): array
{
    $date = valid_iso_date($payload['shift_date'] ?? null, 'day off');
    $employeeIds = validate_calendar_employee_ids($payload['employee_ids'] ?? null);
    $reason = validate_calendar_reason($payload['reason'] ?? null);
    $locationId = $payload['location_id'] ?? null;
    if ($locationId !== null) {
        if (
            (!is_int($locationId) && !(is_string($locationId) && ctype_digit($locationId))) ||
            (int) $locationId < 1
        ) {
            throw new ApiException(400, 'invalid_location', 'Choose a valid work location.');
        }
        $locationId = (int) $locationId;
        assert_location_access($user, $locationId);
    } elseif ($user['role'] !== 'admin') {
        throw new ApiException(
            403,
            'forbidden',
            'Managers must apply a day off to one of their assigned locations.'
        );
    }

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $assignment = $pdo->prepare(
            'SELECT 1
             FROM employee_locations AS el
             INNER JOIN employees AS e ON e.id = el.employee_id
             WHERE el.employee_id = :employee_id
               AND el.location_id = :location_id
               AND e.organization_id = :organization_id
               AND e.is_active = 1'
        );
        $existing = $pdo->prepare(
            'SELECT id FROM employee_schedule_day_offs
             WHERE employee_id = :employee_id
               AND shift_date = :shift_date
               AND (
                   location_id IS NULL
                   OR :new_is_global = 1
                   OR location_id = :location_id_match
               )
               AND cancelled_at_utc IS NULL
             LIMIT 1'
        );
        $specialShift = $pdo->prepare(
            'SELECT id FROM employee_special_shifts
             WHERE employee_id = :employee_id
               AND shift_date = :shift_date
               AND status = \'scheduled\'
               AND (:new_is_global = 1 OR location_id = :location_id_match)
             LIMIT 1'
        );
        $insert = $pdo->prepare(
            'INSERT INTO employee_schedule_day_offs (
                employee_id, location_id, shift_date, reason,
                created_by_admin_user_id
             ) VALUES (
                :employee_id, :location_id, :shift_date, :reason,
                :admin_user_id
             )'
        );
        foreach ($employeeIds as $employeeId) {
            assert_employee_access($user, $employeeId);
            $lock = $pdo->prepare(
                'SELECT id FROM employees
                 WHERE id = :employee_id AND organization_id = :organization_id
                 FOR UPDATE'
            );
            $lock->execute([
                'employee_id' => $employeeId,
                'organization_id' => $user['organization_id'],
            ]);
            if ($lock->fetchColumn() === false) {
                throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
            }
            if ($locationId !== null) {
                $assignment->execute([
                    'employee_id' => $employeeId,
                    'location_id' => $locationId,
                    'organization_id' => $user['organization_id'],
                ]);
                if ($assignment->fetchColumn() === false) {
                    throw new ApiException(
                        409,
                        'location_not_assigned',
                        'Every selected employee must be assigned to the selected location.'
                    );
                }
            }
            $existing->execute([
                'employee_id' => $employeeId,
                'shift_date' => $date,
                'new_is_global' => $locationId === null ? 1 : 0,
                'location_id_match' => $locationId ?? 0,
            ]);
            if ($existing->fetchColumn() !== false) {
                throw new ApiException(
                    409,
                    'day_off_exists',
                    'A day-off exception already exists for a selected employee.'
                );
            }
            $specialShift->execute([
                'employee_id' => $employeeId,
                'shift_date' => $date,
                'new_is_global' => $locationId === null ? 1 : 0,
                'location_id_match' => $locationId ?? 0,
            ]);
            if ($specialShift->fetchColumn() !== false) {
                throw new ApiException(
                    409,
                    'special_shift_exists',
                    'Cancel the special shift before assigning a day off.'
                );
            }
            $insert->execute([
                'employee_id' => $employeeId,
                'location_id' => $locationId,
                'shift_date' => $date,
                'reason' => $reason,
                'admin_user_id' => $user['id'],
            ]);
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => 'created', 'employees_affected' => count($employeeIds)];
}

function cancel_calendar_day_off(int $dayOffId, array $user): array
{
    $query = database()->prepare(
        'SELECT d.employee_id, d.location_id
         FROM employee_schedule_day_offs AS d
         INNER JOIN employees AS e ON e.id = d.employee_id
         WHERE d.id = :id
           AND e.organization_id = :organization_id
           AND d.cancelled_at_utc IS NULL'
    );
    $query->execute([
        'id' => $dayOffId,
        'organization_id' => $user['organization_id'],
    ]);
    $dayOff = $query->fetch();
    if ($dayOff === false) {
        throw new ApiException(404, 'day_off_not_found', 'The day-off exception was not found.');
    }
    assert_employee_access($user, (int) $dayOff['employee_id']);
    if ($dayOff['location_id'] === null && $user['role'] !== 'admin') {
        throw new ApiException(403, 'forbidden', 'Only an administrator can change a company-wide day off.');
    }
    if ($dayOff['location_id'] !== null) {
        assert_location_access($user, (int) $dayOff['location_id']);
    }
    $update = database()->prepare(
        'UPDATE employee_schedule_day_offs
         SET cancelled_by_admin_user_id = :admin_user_id,
             cancelled_at_utc = UTC_TIMESTAMP(6)
         WHERE id = :id AND cancelled_at_utc IS NULL'
    );
    $update->execute(['admin_user_id' => $user['id'], 'id' => $dayOffId]);
    if ($update->rowCount() !== 1) {
        throw new ApiException(404, 'day_off_not_found', 'The day-off exception was not found.');
    }
    return ['status' => 'cancelled'];
}

function create_schedule_closure(array $payload, array $user): array
{
    $start = valid_iso_date($payload['start_date'] ?? null, 'closure start');
    $end = valid_iso_date($payload['end_date'] ?? null, 'closure end');
    $dayCount = (int) (new DateTimeImmutable($start))->diff(
        new DateTimeImmutable($end)
    )->format('%a') + 1;
    if ($end < $start || $dayCount > 62) {
        throw new ApiException(
            400,
            'invalid_closure_range',
            'A closure must be between 1 and 62 days.'
        );
    }
    $reason = validate_calendar_reason($payload['reason'] ?? null);
    $locationId = $payload['location_id'] ?? null;
    if ($locationId !== null) {
        if (
            (!is_int($locationId) && !(is_string($locationId) && ctype_digit($locationId))) ||
            (int) $locationId < 1
        ) {
            throw new ApiException(400, 'invalid_location', 'Choose a valid work location.');
        }
        $locationId = (int) $locationId;
        assert_location_access($user, $locationId);
    } elseif ($user['role'] !== 'admin') {
        throw new ApiException(
            403,
            'forbidden',
            'Managers can close only one of their assigned work locations.'
        );
    }

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $organizationLock = $pdo->prepare(
            'SELECT id FROM organizations WHERE id = :organization_id FOR UPDATE'
        );
        $organizationLock->execute(['organization_id' => $user['organization_id']]);
        if ($organizationLock->fetchColumn() === false) {
            throw new ApiException(404, 'organization_not_found', 'The organization was not found.');
        }
        $overlap = $pdo->prepare(
            'SELECT id
             FROM organization_schedule_closures
             WHERE organization_id = :organization_id
               AND cancelled_at_utc IS NULL
               AND (
                   location_id IS NULL
                   OR :new_is_global = 1
                   OR location_id = :location_id_match
               )
               AND start_date <= :end_date AND end_date >= :start_date
             LIMIT 1
             FOR UPDATE'
        );
        $overlap->execute([
            'organization_id' => $user['organization_id'],
            'new_is_global' => $locationId === null ? 1 : 0,
            'location_id_match' => $locationId ?? 0,
            'start_date' => $start,
            'end_date' => $end,
        ]);
        if ($overlap->fetchColumn() !== false) {
            throw new ApiException(
                409,
                'closure_overlap',
                'An active company or location closure already overlaps these dates.'
            );
        }
        $insert = $pdo->prepare(
            'INSERT INTO organization_schedule_closures (
                organization_id, location_id, start_date, end_date,
                reason, created_by_admin_user_id
             ) VALUES (
                :organization_id, :location_id, :start_date, :end_date,
                :reason, :admin_user_id
             )'
        );
        $insert->execute([
            'organization_id' => $user['organization_id'],
            'location_id' => $locationId,
            'start_date' => $start,
            'end_date' => $end,
            'reason' => $reason,
            'admin_user_id' => $user['id'],
        ]);
        $closureId = (int) $pdo->lastInsertId();
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['id' => $closureId, 'status' => 'created'];
}

function cancel_schedule_closure(int $closureId, array $user): array
{
    $query = database()->prepare(
        'SELECT location_id FROM organization_schedule_closures
         WHERE id = :id AND organization_id = :organization_id
           AND cancelled_at_utc IS NULL'
    );
    $query->execute([
        'id' => $closureId,
        'organization_id' => $user['organization_id'],
    ]);
    $locationId = $query->fetchColumn();
    if ($locationId === false) {
        throw new ApiException(404, 'closure_not_found', 'The schedule closure was not found.');
    }
    if ($locationId === null && $user['role'] !== 'admin') {
        throw new ApiException(403, 'forbidden', 'Only an administrator can change a company-wide closure.');
    }
    if ($locationId !== null) {
        assert_location_access($user, (int) $locationId);
    }
    $update = database()->prepare(
        'UPDATE organization_schedule_closures
         SET cancelled_by_admin_user_id = :admin_user_id,
             cancelled_at_utc = UTC_TIMESTAMP(6)
         WHERE id = :id AND cancelled_at_utc IS NULL'
    );
    $update->execute(['admin_user_id' => $user['id'], 'id' => $closureId]);
    if ($update->rowCount() !== 1) {
        throw new ApiException(404, 'closure_not_found', 'The schedule closure was not found.');
    }
    return ['status' => 'cancelled'];
}

function create_calendar_special_shifts(array $payload, array $user): array
{
    $employeeIds = validate_calendar_employee_ids($payload['employee_ids'] ?? null);
    $shiftPayload = $payload;
    unset($shiftPayload['employee_ids']);

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $validated = [];
        $employeeLock = $pdo->prepare(
            'SELECT id FROM employees
             WHERE id = :employee_id AND organization_id = :organization_id
               AND is_active = 1
             FOR UPDATE'
        );
        foreach ($employeeIds as $employeeId) {
            $employeeLock->execute([
                'employee_id' => $employeeId,
                'organization_id' => $user['organization_id'],
            ]);
            if ($employeeLock->fetchColumn() === false) {
                throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
            }
            $validated[$employeeId] = validate_special_shift(
                $shiftPayload,
                $user,
                $employeeId
            );
        }
        $existing = $pdo->prepare(
            'SELECT id FROM employee_special_shifts
             WHERE employee_id = :employee_id
               AND location_id = :location_id
               AND shift_date = :shift_date
               AND status = \'scheduled\'
             LIMIT 1'
        );
        $dayOff = $pdo->prepare(
            'SELECT id FROM employee_schedule_day_offs
             WHERE employee_id = :employee_id
               AND shift_date = :shift_date
               AND (location_id IS NULL OR location_id = :location_id)
               AND cancelled_at_utc IS NULL
             LIMIT 1'
        );
        $insert = $pdo->prepare(
            'INSERT INTO employee_special_shifts (
                employee_id, location_id, shift_date, start_time, end_time,
                unpaid_break_minutes, note, created_by_admin_user_id
             ) VALUES (
                :employee_id, :location_id, :shift_date, :start_time, :end_time,
                :unpaid_break_minutes, :note, :admin_user_id
             )'
        );
        foreach ($validated as $employeeId => $shift) {
            $existing->execute([
                'employee_id' => $employeeId,
                'location_id' => $shift['location_id'],
                'shift_date' => $shift['shift_date'],
            ]);
            if ($existing->fetchColumn() !== false) {
                throw new ApiException(
                    409,
                    'special_shift_exists',
                    'A special shift already exists for a selected employee.'
                );
            }
            $dayOff->execute([
                'employee_id' => $employeeId,
                'location_id' => $shift['location_id'],
                'shift_date' => $shift['shift_date'],
            ]);
            if ($dayOff->fetchColumn() !== false) {
                throw new ApiException(
                    409,
                    'day_off_exists',
                    'Remove the day-off exception before assigning a shift.'
                );
            }
            $insert->execute(array_merge($shift, [
                'employee_id' => $employeeId,
                'admin_user_id' => $user['id'],
            ]));
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['status' => 'created', 'employees_affected' => count($employeeIds)];
}
