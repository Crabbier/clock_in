<?php

declare(strict_types=1);

function parse_leave_date(mixed $value, string $field): string
{
    if (!is_string($value) || preg_match('/^\d{4}-\d{2}-\d{2}$/', $value) !== 1) {
        throw new ApiException(400, 'invalid_leave_date', "Enter a valid {$field} date.");
    }

    $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value);
    $errors = DateTimeImmutable::getLastErrors();
    if (
        $date === false ||
        ($errors !== false &&
            ($errors['warning_count'] > 0 || $errors['error_count'] > 0)) ||
        $date->format('Y-m-d') !== $value
    ) {
        throw new ApiException(400, 'invalid_leave_date', "Enter a valid {$field} date.");
    }

    return $value;
}

function parse_leave_time(mixed $value, string $field): string
{
    if (!is_string($value) || preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d$/', $value) !== 1) {
        throw new ApiException(400, 'invalid_leave_time', "Enter a valid {$field} time in HH:MM format.");
    }

    return $value . ':00';
}

function validate_leave_request(array $payload, int $employeeId): array
{
    $type = $payload['leave_type'] ?? null;
    if (!is_string($type) || !in_array($type, ['vacation', 'sick', 'other'], true)) {
        throw new ApiException(400, 'invalid_leave_type', 'Choose vacation, sick leave, or another absence.');
    }

    $locationId = $payload['location_id'] ?? null;
    if (
        (!is_int($locationId) && !(is_string($locationId) && ctype_digit($locationId))) ||
        (int) $locationId < 1
    ) {
        throw new ApiException(400, 'invalid_location', 'Choose one of your assigned work locations.');
    }
    $locationId = (int) $locationId;

    $startDate = parse_leave_date($payload['start_date'] ?? null, 'start');
    $endDate = parse_leave_date($payload['end_date'] ?? null, 'end');
    if ($endDate < $startDate) {
        throw new ApiException(400, 'invalid_leave_range', 'The end date must not be before the start date.');
    }
    $startTimeValue = $payload['start_time'] ?? null;
    $endTimeValue = $payload['end_time'] ?? null;
    $hasStartTime = $startTimeValue !== null && $startTimeValue !== '';
    $hasEndTime = $endTimeValue !== null && $endTimeValue !== '';
    if ($hasStartTime !== $hasEndTime) {
        throw new ApiException(400, 'invalid_leave_time', 'For a partial day, enter both a start and end time.');
    }
    $startTime = $hasStartTime ? parse_leave_time($startTimeValue, 'start') : null;
    $endTime = $hasEndTime ? parse_leave_time($endTimeValue, 'end') : null;
    if ($startTime !== null) {
        if ($startDate !== $endDate) {
            throw new ApiException(400, 'invalid_partial_day', 'Partial-day requests must be for one day.');
        }
        if ($endTime <= $startTime) {
            throw new ApiException(400, 'invalid_leave_time', 'The end time must be later than the start time.');
        }
    }

    $reason = $payload['reason'] ?? null;
    if ($reason !== null && !is_string($reason)) {
        throw new ApiException(400, 'invalid_reason', 'The optional note must be text.');
    }
    $reason = $reason === null ? null : trim($reason);
    if ($reason === '') {
        $reason = null;
    }
    if ($reason !== null && strlen($reason) > 500) {
        throw new ApiException(400, 'invalid_reason', 'The optional note must be 500 characters or fewer.');
    }

    $locationQuery = database()->prepare(
        'SELECT l.timezone
         FROM employee_locations AS el
         INNER JOIN locations AS l ON l.id = el.location_id
         INNER JOIN employees AS e
           ON e.id = el.employee_id AND e.organization_id = l.organization_id
         WHERE el.employee_id = :employee_id
           AND l.id = :location_id
           AND l.is_active = 1
           AND e.is_active = 1'
    );
    $locationQuery->execute([
        'employee_id' => $employeeId,
        'location_id' => $locationId,
    ]);
    $timezone = $locationQuery->fetchColumn();
    if (!is_string($timezone)) {
        throw new ApiException(403, 'location_not_assigned', 'Choose one of your assigned active work locations.');
    }

    try {
        $timezoneObject = new DateTimeZone($timezone);
    } catch (Throwable) {
        throw new RuntimeException('The assigned work location has an invalid time zone.');
    }
    $start = new DateTimeImmutable($startDate, $timezoneObject);
    $end = new DateTimeImmutable($endDate, $timezoneObject);
    if ($start < new DateTimeImmutable('today', $timezoneObject) && $type !== 'sick') {
        throw new ApiException(
            400,
            'past_leave_date',
            'Vacation and other absence requests must start today or later.'
        );
    }
    if ((int) $start->diff($end)->format('%a') > 366) {
        throw new ApiException(400, 'leave_range_too_long', 'A single request cannot exceed 367 calendar days.');
    }

    return [
        'employee_id' => $employeeId,
        'location_id' => $locationId,
        'leave_type' => $type,
        'start_date' => $startDate,
        'end_date' => $endDate,
        'start_time' => $startTime,
        'end_time' => $endTime,
        'timezone' => $timezone,
        'reason' => $reason,
    ];
}

function leave_request_overlaps(array $left, array $right): bool
{
    $leftZone = new DateTimeZone($left['timezone']);
    $rightZone = new DateTimeZone($right['timezone']);
    $leftStart = new DateTimeImmutable(
        $left['start_date'] . ' ' . ($left['start_time'] ?? '00:00:00'),
        $leftZone
    );
    $rightStart = new DateTimeImmutable(
        $right['start_date'] . ' ' . ($right['start_time'] ?? '00:00:00'),
        $rightZone
    );
    $leftEnd = $left['end_time'] === null
        ? (new DateTimeImmutable($left['end_date'], $leftZone))->modify('+1 day')
        : new DateTimeImmutable($left['end_date'] . ' ' . $left['end_time'], $leftZone);
    $rightEnd = $right['end_time'] === null
        ? (new DateTimeImmutable($right['end_date'], $rightZone))->modify('+1 day')
        : new DateTimeImmutable($right['end_date'] . ' ' . $right['end_time'], $rightZone);

    return $leftStart < $rightEnd && $rightStart < $leftEnd;
}

function create_employee_leave_request(array $payload, int $employeeId): array
{
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $employeeLock = $pdo->prepare(
            'SELECT id FROM employees WHERE id = :employee_id AND is_active = 1 FOR UPDATE'
        );
        $employeeLock->execute(['employee_id' => $employeeId]);
        if ($employeeLock->fetchColumn() === false) {
            throw new ApiException(403, 'employee_inactive', 'An active employee account is required.');
        }

        $request = validate_leave_request($payload, $employeeId);
        $existingQuery = $pdo->prepare(
            'SELECT start_date, end_date, start_time, end_time, timezone
             FROM leave_requests
             WHERE employee_id = :employee_id
               AND status IN (\'pending\', \'approved\')
               AND start_date <= :end_date
               AND end_date >= :start_date'
        );
        $existingQuery->execute([
            'employee_id' => $employeeId,
            'start_date' => $request['start_date'],
            'end_date' => $request['end_date'],
        ]);
        foreach ($existingQuery->fetchAll() as $existing) {
            if (leave_request_overlaps($request, $existing)) {
                throw new ApiException(
                    409,
                    'leave_request_overlap',
                    'This request overlaps another pending or approved absence.'
                );
            }
        }

        $insert = $pdo->prepare(
            'INSERT INTO leave_requests (
                employee_id, location_id, leave_type, start_date, end_date,
                start_time, end_time, timezone, reason, status
             ) VALUES (
                :employee_id, :location_id, :leave_type, :start_date, :end_date,
                :start_time, :end_time, :timezone, :reason, \'pending\'
             )'
        );
        $insert->execute($request);
        $requestId = (int) $pdo->lastInsertId();
        $event = $pdo->prepare(
            'INSERT INTO leave_request_events (
                leave_request_id, actor_type, actor_id, event_type,
                old_status, new_status, note
             ) VALUES (
                :leave_request_id, \'employee\', :actor_id, \'submitted\',
                NULL, \'pending\', :note
             )'
        );
        $event->execute([
            'leave_request_id' => $requestId,
            'actor_id' => $employeeId,
            'note' => null,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['id' => $requestId, 'status' => 'pending'];
}

function list_employee_leave_requests(int $employeeId): array
{
    $query = database()->prepare(
        'SELECT lr.id, lr.location_id, l.name AS location_name,
                lr.leave_type, lr.start_date, lr.end_date, lr.start_time,
                lr.end_time, lr.timezone, lr.reason, lr.status,
                lr.decision_at_utc, lr.decision_note, u.email AS decided_by
         FROM leave_requests AS lr
         INNER JOIN locations AS l ON l.id = lr.location_id
         LEFT JOIN admin_users AS u ON u.id = lr.decision_admin_user_id
         WHERE lr.employee_id = :employee_id
         ORDER BY lr.created_at_utc DESC
         LIMIT 100'
    );
    $query->execute(['employee_id' => $employeeId]);

    return array_map(
        static function (array $request): array {
            $request['id'] = (int) $request['id'];
            $request['location_id'] = (int) $request['location_id'];
            return $request;
        },
        $query->fetchAll()
    );
}

function cancel_employee_leave_request(int $requestId, int $employeeId): array
{
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $query = $pdo->prepare(
            'SELECT id, status
             FROM leave_requests
             WHERE id = :id AND employee_id = :employee_id
             FOR UPDATE'
        );
        $query->execute(['id' => $requestId, 'employee_id' => $employeeId]);
        $request = $query->fetch();
        if ($request === false) {
            throw new ApiException(404, 'leave_request_not_found', 'The absence request was not found.');
        }
        if ($request['status'] !== 'pending') {
            throw new ApiException(
                409,
                'leave_request_not_pending',
                'Only pending requests can be withdrawn.'
            );
        }

        $update = $pdo->prepare(
            'UPDATE leave_requests
             SET status = \'withdrawn\'
             WHERE id = :id AND status = \'pending\''
        );
        $update->execute(['id' => $requestId]);
        $event = $pdo->prepare(
            'INSERT INTO leave_request_events (
                leave_request_id, actor_type, actor_id, event_type,
                old_status, new_status
             ) VALUES (
                :leave_request_id, \'employee\', :actor_id, \'withdrawn\',
                \'pending\', \'withdrawn\'
             )'
        );
        $event->execute([
            'leave_request_id' => $requestId,
            'actor_id' => $employeeId,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => 'withdrawn'];
}

function list_admin_leave_requests(array $admin): array
{
    $limit = 100;
    if (isset($_GET['limit']) && ctype_digit((string) $_GET['limit'])) {
        $limit = max(1, min(200, (int) $_GET['limit']));
    }
    $status = $_GET['status'] ?? 'pending';
    if (!in_array($status, ['pending', 'approved', 'rejected', 'withdrawn', 'all'], true)) {
        throw new ApiException(400, 'invalid_status', 'The absence request status filter is invalid.');
    }

    $sql = 'SELECT lr.id, lr.employee_id, e.full_name AS employee_name,
                   p.email AS employee_email, lr.location_id,
                   l.name AS location_name, lr.leave_type, lr.start_date,
                   lr.end_date, lr.start_time, lr.end_time, lr.timezone,
                   lr.reason, lr.status, lr.decision_at_utc,
                   lr.decision_note, reviewer.email AS decided_by
            FROM leave_requests AS lr
            INNER JOIN employees AS e ON e.id = lr.employee_id
            INNER JOIN locations AS l ON l.id = lr.location_id
            LEFT JOIN employee_portal_accounts AS p ON p.employee_id = e.id
            LEFT JOIN admin_users AS reviewer ON reviewer.id = lr.decision_admin_user_id
            WHERE l.organization_id = :organization_id';
    $params = ['organization_id' => $admin['organization_id']];
    if ($admin['role'] !== 'admin') {
        $sql .= ' AND lr.location_id IN (
                    SELECT location_id FROM admin_locations
                    WHERE admin_user_id = :admin_user_id
                  )';
        $params['admin_user_id'] = $admin['id'];
    }
    if ($status !== 'all') {
        $sql .= ' AND lr.status = :status';
        $params['status'] = $status;
    }
    if (isset($_GET['location_id'])) {
        if (!ctype_digit((string) $_GET['location_id']) || (int) $_GET['location_id'] < 1) {
            throw new ApiException(400, 'invalid_location', 'The location filter is invalid.');
        }
        $locationId = (int) $_GET['location_id'];
        assert_location_access($admin, $locationId);
        $sql .= ' AND lr.location_id = :location_id';
        $params['location_id'] = $locationId;
    }
    $sql .= ' ORDER BY FIELD(lr.status, \'pending\', \'approved\', \'rejected\', \'withdrawn\'),
                       lr.start_date ASC, lr.created_at_utc DESC
              LIMIT ' . $limit;
    $query = database()->prepare($sql);
    $query->execute($params);
    return array_map(
        static function (array $request): array {
            $request['id'] = (int) $request['id'];
            $request['employee_id'] = (int) $request['employee_id'];
            $request['location_id'] = (int) $request['location_id'];
            return $request;
        },
        $query->fetchAll()
    );
}

function decide_leave_request(int $requestId, array $payload, array $admin): array
{
    $decision = $payload['decision'] ?? null;
    if (!is_string($decision) || !in_array($decision, ['approved', 'rejected'], true)) {
        throw new ApiException(400, 'invalid_decision', 'Choose approve or reject.');
    }
    $note = $payload['note'] ?? null;
    if ($note !== null && !is_string($note)) {
        throw new ApiException(400, 'invalid_note', 'The optional note must be text.');
    }
    $note = $note === null ? null : trim($note);
    if ($note === '') {
        $note = null;
    }
    if ($note !== null && strlen($note) > 500) {
        throw new ApiException(400, 'invalid_note', 'The optional note must be 500 characters or fewer.');
    }

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $query = $pdo->prepare(
            'SELECT id, location_id, status
             FROM leave_requests
             WHERE id = :id
             FOR UPDATE'
        );
        $query->execute(['id' => $requestId]);
        $request = $query->fetch();
        if ($request === false) {
            throw new ApiException(404, 'leave_request_not_found', 'The absence request was not found.');
        }
        assert_location_access($admin, (int) $request['location_id']);
        if ($request['status'] !== 'pending') {
            throw new ApiException(
                409,
                'leave_request_not_pending',
                'Only pending requests can be approved or rejected.'
            );
        }

        $update = $pdo->prepare(
            'UPDATE leave_requests
             SET status = :status,
                 decision_admin_user_id = :admin_user_id,
                 decision_at_utc = UTC_TIMESTAMP(6),
                 decision_note = :decision_note
             WHERE id = :id AND status = \'pending\''
        );
        $update->execute([
            'status' => $decision,
            'admin_user_id' => $admin['id'],
            'decision_note' => $note,
            'id' => $requestId,
        ]);
        $event = $pdo->prepare(
            'INSERT INTO leave_request_events (
                leave_request_id, actor_type, actor_id, event_type,
                old_status, new_status, note
             ) VALUES (
                :leave_request_id, \'admin\', :actor_id, :event_type,
                \'pending\', :new_status, :note
             )'
        );
        $event->execute([
            'leave_request_id' => $requestId,
            'actor_id' => $admin['id'],
            'event_type' => $decision,
            'new_status' => $decision,
            'note' => $note,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => $decision];
}
