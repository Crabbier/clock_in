<?php

declare(strict_types=1);

function handle_scheduling_admin_request(string $path, string $method): ?array
{
    if (preg_match('#^/admin/employees/(\d+)/employment$#', $path, $matches) === 1) {
        $admin = authenticated_admin_user();
        require_admin_role($admin, 'admin');
        $employeeId = (int) $matches[1];
        assert_employee_access($admin, $employeeId);
        if ($method === 'GET') {
            return ['status' => 200, 'body' => get_employee_employment($employeeId)];
        }
        if ($method === 'PUT') {
            return [
                'status' => 200,
                'body' => save_employee_employment(
                    $employeeId,
                    read_json_request(),
                    authenticated_admin_user()
                ),
            ];
        }
    }

    if (preg_match('#^/admin/employees/(\d+)/pay-history$#', $path, $matches) === 1) {
        $admin = authenticated_admin_user();
        require_admin_role($admin, 'admin');
        $employeeId = (int) $matches[1];
        assert_employee_access($admin, $employeeId);
        if ($method === 'GET') {
            return ['status' => 200, 'body' => ['records' => list_employee_pay_history($employeeId)]];
        }
        if ($method === 'POST') {
            return [
                'status' => 201,
                'body' => import_employee_pay_history(
                    $employeeId,
                    read_json_request(),
                    authenticated_admin_user()
                ),
            ];
        }
    }

    if (preg_match('#^/admin/employees/(\d+)/special-shifts$#', $path, $matches) === 1) {
        $user = authenticated_admin_user();
        if ($method === 'POST') {
            return [
                'status' => 201,
                'body' => create_employee_special_shift(
                    (int) $matches[1],
                    read_json_request(),
                    $user
                ),
            ];
        }
    }
    if (
        preg_match(
            '#^/admin/employees/(\d+)/special-shifts/(\d+)$#',
            $path,
            $matches
        ) === 1 &&
        $method === 'PATCH'
    ) {
        return [
            'status' => 200,
            'body' => cancel_employee_special_shift(
                (int) $matches[1],
                (int) $matches[2],
                authenticated_admin_user()
            ),
        ];
    }

    return null;
}

function authenticated_admin_user(): array
{
    static $user;
    if ($user !== null) {
        return $user;
    }

    $auth = authenticate_admin();
    $user = $auth['user'];
    return $user;
}

function valid_iso_date(mixed $value, string $field): string
{
    if (!is_string($value) || preg_match('/^\d{4}-\d{2}-\d{2}$/', $value) !== 1) {
        throw new ApiException(400, 'invalid_date', "Enter a valid {$field} date.");
    }
    $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value);
    $errors = DateTimeImmutable::getLastErrors();
    if (
        $date === false ||
        ($errors !== false &&
            ($errors['warning_count'] > 0 || $errors['error_count'] > 0)) ||
        $date->format('Y-m-d') !== $value
    ) {
        throw new ApiException(400, 'invalid_date', "Enter a valid {$field} date.");
    }
    return $value;
}

function valid_local_time(mixed $value, string $field): string
{
    if (!is_string($value) || preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d$/', $value) !== 1) {
        throw new ApiException(400, 'invalid_time', "Enter a valid {$field} time.");
    }
    return $value . ':00';
}

function validate_employment_data(array $payload, array $admin): array
{
    $name = trim(is_string($payload['full_name'] ?? null) ? $payload['full_name'] : '');
    if ($name === '' || strlen($name) > 160) {
        throw new ApiException(400, 'invalid_employee', 'Enter an employee name (up to 160 characters).');
    }
    $hiredOn = valid_iso_date($payload['hired_on'] ?? null, 'hire');
    $effectiveFrom = valid_iso_date($payload['effective_from'] ?? null, 'effective');
    if ($hiredOn > $effectiveFrom) {
        throw new ApiException(
            400,
            'invalid_effective_date',
            'The compensation and schedule cannot take effect before the hire date.'
        );
    }
    $type = $payload['compensation_type'] ?? null;
    if (!is_string($type) || !in_array($type, ['hourly', 'annual_salary'], true)) {
        throw new ApiException(400, 'invalid_compensation_type', 'Choose hourly pay or annual salary.');
    }
    foreach (['gross_amount', 'standard_weekly_hours', 'vacation_pay_percent'] as $field) {
        if (!isset($payload[$field]) || !is_numeric($payload[$field])) {
            throw new ApiException(400, 'invalid_compensation', 'Enter a valid pay amount, weekly hours, and vacation-pay percentage.');
        }
    }

    $grossAmount = (float) $payload['gross_amount'];
    $weeklyHours = (float) $payload['standard_weekly_hours'];
    $vacationPercent = (float) $payload['vacation_pay_percent'];
    if (
        !is_finite($grossAmount) ||
        $grossAmount <= 0 ||
        $grossAmount > 100000000 ||
        !is_finite($weeklyHours) ||
        $weeklyHours <= 0 ||
        $weeklyHours > 168 ||
        !is_finite($vacationPercent) ||
        $vacationPercent < 0 ||
        $vacationPercent > 20
    ) {
        throw new ApiException(400, 'invalid_compensation', 'Pay and weekly hours are outside the allowed range.');
    }

    $holidayOption = $payload['holiday_work_option'] ?? 'legal_default';
    if (
        !is_string($holidayOption) ||
        !in_array($holidayOption, ['legal_default', 'cash_premium', 'substitute_day'], true)
    ) {
        throw new ApiException(400, 'invalid_holiday_option', 'Choose a supported holiday-work option.');
    }
    $optionAgreed = $payload['holiday_option_agreed'] ?? false;
    if (!is_bool($optionAgreed)) {
        throw new ApiException(400, 'invalid_holiday_option', 'The agreement status must be true or false.');
    }
    $agreementNote = $payload['agreement_note'] ?? null;
    if ($agreementNote !== null && !is_string($agreementNote)) {
        throw new ApiException(400, 'invalid_holiday_option', 'The agreement note must be text.');
    }
    $agreementNote = $agreementNote === null ? null : trim($agreementNote);
    if ($agreementNote !== null && strlen($agreementNote) > 500) {
        throw new ApiException(400, 'invalid_holiday_option', 'The agreement note must be 500 characters or fewer.');
    }
    if ($holidayOption === 'cash_premium' && !$optionAgreed) {
        throw new ApiException(400, 'invalid_holiday_option', 'Confirm the employee agreement before selecting a cash-premium option.');
    }

    $locationIds = normalize_location_ids($payload['location_ids'] ?? null);
    validate_employee_locations($locationIds, $admin);
    $scheduleDays = $payload['schedule_days'] ?? null;
    if (!is_array($scheduleDays) || count($scheduleDays) > 7) {
        throw new ApiException(400, 'invalid_schedule', 'Provide up to seven weekly schedule days.');
    }

    $days = [];
    foreach ($scheduleDays as $day) {
        if (!is_array($day)) {
            throw new ApiException(400, 'invalid_schedule', 'Each schedule day must be an object.');
        }
        $weekday = $day['weekday'] ?? null;
        if ((!is_int($weekday) && !(is_string($weekday) && ctype_digit($weekday))) ||
            (int) $weekday < 1 ||
            (int) $weekday > 7) {
            throw new ApiException(400, 'invalid_schedule', 'A schedule weekday must be between 1 and 7.');
        }
        $weekday = (int) $weekday;
        if (isset($days[$weekday])) {
            throw new ApiException(400, 'invalid_schedule', 'Only one recurring shift per weekday is supported.');
        }
        $locationId = $day['location_id'] ?? null;
        if ((!is_int($locationId) && !(is_string($locationId) && ctype_digit($locationId))) ||
            !in_array((int) $locationId, $locationIds, true)) {
            throw new ApiException(400, 'invalid_schedule_location', 'Each scheduled day must use an assigned location.');
        }
        $startTime = valid_local_time($day['start_time'] ?? null, 'start');
        $endTime = valid_local_time($day['end_time'] ?? null, 'end');
        $breakMinutes = $day['unpaid_break_minutes'] ?? 0;
        if (!is_int($breakMinutes) &&
            !(is_string($breakMinutes) && ctype_digit($breakMinutes))) {
            throw new ApiException(400, 'invalid_break', 'Unpaid break duration must be whole minutes.');
        }
        $breakMinutes = (int) $breakMinutes;
        $startMinute = ((int) substr($startTime, 0, 2) * 60) + (int) substr($startTime, 3, 2);
        $endMinute = ((int) substr($endTime, 0, 2) * 60) + (int) substr($endTime, 3, 2);
        if ($endMinute <= $startMinute ||
            $endMinute - $startMinute > 16 * 60 ||
            $breakMinutes >= $endMinute - $startMinute ||
            $breakMinutes > 240) {
            throw new ApiException(400, 'invalid_schedule_time', 'Scheduled shifts must end later the same day and have a valid unpaid break.');
        }
        $days[$weekday] = [
            'weekday' => $weekday,
            'location_id' => (int) $locationId,
            'start_time' => $startTime,
            'end_time' => $endTime,
            'unpaid_break_minutes' => $breakMinutes,
        ];
    }

    $sumWeeklyHours = 0.0;
    foreach ($days as $day) {
        $startMinute = ((int) substr($day['start_time'], 0, 2) * 60)
            + (int) substr($day['start_time'], 3, 2);
        $endMinute = ((int) substr($day['end_time'], 0, 2) * 60)
            + (int) substr($day['end_time'], 3, 2);
        $sumWeeklyHours += (($endMinute - $startMinute) / 60)
            - ($day['unpaid_break_minutes'] / 60);
    }
    if ($days !== [] &&
        ($sumWeeklyHours <= 0 || abs($sumWeeklyHours - $weeklyHours) > 0.05)) {
        throw new ApiException(
            400,
            'weekly_hours_mismatch',
            sprintf(
                'Weekly hours from the schedule (%.2f) must match compensation weekly hours (%.2f).',
                $sumWeeklyHours,
                $weeklyHours
            )
        );
    }

    return [
        'full_name' => $name,
        'hired_on' => $hiredOn,
        'effective_from' => $effectiveFrom,
        'compensation_type' => $type,
        'gross_amount' => round($grossAmount, 2),
        'standard_weekly_hours' => round($weeklyHours, 2),
        'vacation_pay_percent' => round($vacationPercent, 2),
        'holiday_work_option' => $holidayOption,
        'holiday_option_agreed' => $optionAgreed,
        'agreement_note' => $agreementNote,
        'location_ids' => $locationIds,
        'schedule_days' => array_values($days),
    ];
}

function get_employee_employment(int $employeeId): array
{
    $employeeQuery = database()->prepare(
        'SELECT e.id, e.full_name, e.hired_on, e.is_active, p.email AS portal_email
         FROM employees e
         LEFT JOIN employee_portal_accounts p ON p.employee_id = e.id
         WHERE e.id = :id'
    );
    $employeeQuery->execute(['id' => $employeeId]);
    $employee = $employeeQuery->fetch();
    if ($employee === false) {
        throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
    }

    $currentDate = (new DateTimeImmutable(
        'now',
        new DateTimeZone('America/Toronto')
    ))->format('Y-m-d');
    $compensation = active_employee_compensation($employeeId, $currentDate);

    $locationsQuery = database()->prepare(
        'SELECT l.id, l.name FROM employee_locations el
         INNER JOIN locations l ON l.id = el.location_id
         WHERE el.employee_id = :employee_id
         ORDER BY l.name'
    );
    $locationsQuery->execute(['employee_id' => $employeeId]);

    $scheduleQuery = database()->prepare(
        'SELECT s.id AS schedule_id, s.effective_from, s.effective_to,
                d.weekday, d.location_id, d.start_time, d.end_time,
                d.unpaid_break_minutes, l.name AS location_name
         FROM employee_schedules s
         LEFT JOIN employee_schedule_days d ON d.schedule_id = s.id
         LEFT JOIN locations l ON l.id = d.location_id
         WHERE s.employee_id = :employee_id
           AND s.superseded_at_utc IS NULL
         ORDER BY s.effective_from DESC, d.weekday'
    );
    $scheduleQuery->execute(['employee_id' => $employeeId]);
    $schedules = [];
    foreach ($scheduleQuery->fetchAll() as $row) {
        $scheduleId = (int) $row['schedule_id'];
        if (!isset($schedules[$scheduleId])) {
            $schedules[$scheduleId] = [
                'effective_from' => $row['effective_from'],
                'effective_to' => $row['effective_to'],
                'days' => [],
            ];
        }
        if ($row['weekday'] !== null) {
            $schedules[$scheduleId]['days'][] = [
                'weekday' => (int) $row['weekday'],
                'location_id' => (int) $row['location_id'],
                'location_name' => $row['location_name'],
                'start_time' => substr($row['start_time'], 0, 5),
                'end_time' => substr($row['end_time'], 0, 5),
                'unpaid_break_minutes' => (int) $row['unpaid_break_minutes'],
            ];
        }
    }

    $specialQuery = database()->prepare(
        'SELECT ss.id, ss.shift_date, ss.start_time, ss.end_time,
                ss.unpaid_break_minutes, ss.status, ss.note,
                ss.location_id, l.name AS location_name
         FROM employee_special_shifts ss
         INNER JOIN locations l ON l.id = ss.location_id
         WHERE ss.employee_id = :employee_id
           AND ss.shift_date >= CURDATE()
         ORDER BY ss.shift_date, ss.start_time'
    );
    $specialQuery->execute(['employee_id' => $employeeId]);
    $specialShifts = array_map(
        static function (array $row): array {
            $row['id'] = (int) $row['id'];
            $row['location_id'] = (int) $row['location_id'];
            $row['unpaid_break_minutes'] = (int) $row['unpaid_break_minutes'];
            $row['start_time'] = substr($row['start_time'], 0, 5);
            $row['end_time'] = substr($row['end_time'], 0, 5);
            return $row;
        },
        $specialQuery->fetchAll()
    );

    $payHistory = list_employee_pay_history($employeeId);

    return [
        'employee' => [
            'id' => (int) $employee['id'],
            'full_name' => $employee['full_name'],
            'hired_on' => $employee['hired_on'],
            'portal_email' => $employee['portal_email'],
            'is_active' => (bool) $employee['is_active'],
            'locations' => array_map(
                static fn (array $location): array => [
                    'id' => (int) $location['id'],
                    'name' => $location['name'],
                ],
                $locationsQuery->fetchAll()
            ),
        ],
        'compensation' => $compensation,
        'schedule_versions' => array_values($schedules),
        'special_shifts' => $specialShifts,
        'pay_history' => $payHistory,
    ];
}

function save_employee_employment(int $employeeId, array $payload, array $admin): array
{
    $data = validate_employment_data($payload, $admin);
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $lock = $pdo->prepare(
            'SELECT id FROM employees WHERE id = :id FOR UPDATE'
        );
        $lock->execute(['id' => $employeeId]);
        if ($lock->fetchColumn() === false) {
            throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
        }
        foreach (['employee_compensation', 'employee_schedules'] as $historyTable) {
            $currentVersion = $pdo->prepare(
                'SELECT MAX(effective_from)
                 FROM ' . $historyTable . '
                 WHERE employee_id = :employee_id
                   AND effective_to IS NULL
                   AND superseded_at_utc IS NULL'
            );
            $currentVersion->execute(['employee_id' => $employeeId]);
            $latestEffectiveDate = $currentVersion->fetchColumn();
            if (
                is_string($latestEffectiveDate) &&
                $data['effective_from'] < $latestEffectiveDate
            ) {
                throw new ApiException(
                    409,
                    'backdated_schedule_change',
                    'The effective date cannot precede the current compensation or schedule start date.'
                );
            }
        }

        $employeeUpdate = $pdo->prepare(
            'UPDATE employees
             SET full_name = :full_name, hired_on = :hired_on
             WHERE id = :id'
        );
        $employeeUpdate->execute([
            'full_name' => $data['full_name'],
            'hired_on' => $data['hired_on'],
            'id' => $employeeId,
        ]);
        ensure_no_open_shift_at_removed_location(
            $employeeId,
            $data['location_ids'],
            $admin
        );
        update_employee_locations($pdo, $employeeId, $data['location_ids'], $admin);
        if (array_key_exists('portal_email', $payload)) {
            $portalEmail = $payload['portal_email'];
            if ($portalEmail !== null && !is_string($portalEmail)) {
                throw new ApiException(400, 'invalid_email', 'Enter a valid portal email.');
            }
            $portalEmail = $portalEmail === null ? '' : strtolower(trim($portalEmail));
            if ($portalEmail !== '' &&
                (strlen($portalEmail) > 254 || !filter_var($portalEmail, FILTER_VALIDATE_EMAIL))) {
                throw new ApiException(400, 'invalid_email', 'Enter a valid portal email.');
            }

            $portalAccount = $pdo->prepare(
                'SELECT id FROM employee_portal_accounts
                 WHERE employee_id = :employee_id FOR UPDATE'
            );
            $portalAccount->execute(['employee_id' => $employeeId]);
            $portalAccountId = $portalAccount->fetchColumn();
            if ($portalAccountId !== false) {
                if ($portalEmail === '') {
                    throw new ApiException(
                        400,
                        'invalid_email',
                        'A portal account must keep a valid email address.'
                    );
                }
                $emailUpdate = $pdo->prepare(
                    'UPDATE employee_portal_accounts
                     SET email = :email WHERE id = :id'
                );
                try {
                    $emailUpdate->execute([
                        'email' => $portalEmail,
                        'id' => $portalAccountId,
                    ]);
                } catch (PDOException $error) {
                    if ($error->getCode() === '23000') {
                        throw new ApiException(
                            409,
                            'email_in_use',
                            'That email is already used by another employee portal account.'
                        );
                    }
                    throw $error;
                }
            } elseif ($portalEmail !== '') {
                throw new ApiException(
                    409,
                    'portal_account_not_found',
                    'Create portal access before setting the employee portal email.'
                );
            }
        }

        $closeCompensation = $pdo->prepare(
            'UPDATE employee_compensation
             SET effective_to = DATE_SUB(:close_date, INTERVAL 1 DAY),
                 superseded_at_utc = UTC_TIMESTAMP(6)
             WHERE employee_id = :employee_id
               AND effective_from >= :effective_from
               AND superseded_at_utc IS NULL'
        );
        $closeCompensation->execute([
            'close_date' => $data['effective_from'],
            'effective_from' => $data['effective_from'],
            'employee_id' => $employeeId,
        ]);
        $closeCompensation = $pdo->prepare(
            'UPDATE employee_compensation
             SET effective_to = DATE_SUB(:close_date, INTERVAL 1 DAY)
             WHERE employee_id = :employee_id
               AND effective_from < :effective_from_start
               AND (effective_to IS NULL OR effective_to >= :effective_from_end)
               AND superseded_at_utc IS NULL'
        );
        $closeCompensation->execute([
            'close_date' => $data['effective_from'],
            'effective_from_start' => $data['effective_from'],
            'effective_from_end' => $data['effective_from'],
            'employee_id' => $employeeId,
        ]);

        $compensationInsert = $pdo->prepare(
            'INSERT INTO employee_compensation (
                employee_id, compensation_type, gross_amount,
                standard_weekly_hours, vacation_pay_percent,
                holiday_work_option, holiday_option_agreed, agreement_note,
                effective_from, created_by_admin_user_id
             ) VALUES (
                :employee_id, :compensation_type, :gross_amount,
                :standard_weekly_hours, :vacation_pay_percent,
                :holiday_work_option, :holiday_option_agreed, :agreement_note,
                :effective_from, :admin_user_id
             )'
        );
        $compensationInsert->execute([
            'employee_id' => $employeeId,
            'compensation_type' => $data['compensation_type'],
            'gross_amount' => $data['gross_amount'],
            'standard_weekly_hours' => $data['standard_weekly_hours'],
            'vacation_pay_percent' => $data['vacation_pay_percent'],
            'holiday_work_option' => $data['holiday_work_option'],
            'holiday_option_agreed' => $data['holiday_option_agreed'] ? 1 : 0,
            'agreement_note' => $data['agreement_note'],
            'effective_from' => $data['effective_from'],
            'admin_user_id' => $admin['id'],
        ]);

        $closeSchedules = $pdo->prepare(
            'UPDATE employee_schedules
             SET superseded_at_utc = UTC_TIMESTAMP(6)
             WHERE employee_id = :employee_id
               AND effective_from >= :effective_from
               AND superseded_at_utc IS NULL'
        );
        $closeSchedules->execute([
            'employee_id' => $employeeId,
            'effective_from' => $data['effective_from'],
        ]);
        $closeSchedules = $pdo->prepare(
            'UPDATE employee_schedules
             SET effective_to = DATE_SUB(:close_date, INTERVAL 1 DAY)
             WHERE employee_id = :employee_id
               AND effective_from < :effective_from_start
               AND (effective_to IS NULL OR effective_to >= :effective_from_end)
               AND superseded_at_utc IS NULL'
        );
        $closeSchedules->execute([
            'close_date' => $data['effective_from'],
            'effective_from_start' => $data['effective_from'],
            'effective_from_end' => $data['effective_from'],
            'employee_id' => $employeeId,
        ]);

        $scheduleInsert = $pdo->prepare(
            'INSERT INTO employee_schedules (
                employee_id, effective_from, created_by_admin_user_id
             ) VALUES (:employee_id, :effective_from, :admin_user_id)'
        );
        $scheduleInsert->execute([
            'employee_id' => $employeeId,
            'effective_from' => $data['effective_from'],
            'admin_user_id' => $admin['id'],
        ]);
        $scheduleId = (int) $pdo->lastInsertId();
        $dayInsert = $pdo->prepare(
            'INSERT INTO employee_schedule_days (
                schedule_id, location_id, weekday, start_time, end_time,
                unpaid_break_minutes
             ) VALUES (
                :schedule_id, :location_id, :weekday, :start_time, :end_time,
                :unpaid_break_minutes
             )'
        );
        foreach ($data['schedule_days'] as $day) {
            $dayInsert->execute([
                'schedule_id' => $scheduleId,
                'location_id' => $day['location_id'],
                'weekday' => $day['weekday'],
                'start_time' => $day['start_time'],
                'end_time' => $day['end_time'],
                'unpaid_break_minutes' => $day['unpaid_break_minutes'],
            ]);
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => 'saved', 'schedule_id' => $scheduleId];
}

function list_employee_pay_history(int $employeeId): array
{
    $query = database()->prepare(
        'SELECT id, period_start, period_end, regular_wages, vacation_pay,
                paid_days, source, reference_note, created_at_utc
         FROM employee_pay_history
         WHERE employee_id = :employee_id
         ORDER BY period_start DESC
         LIMIT 100'
    );
    $query->execute(['employee_id' => $employeeId]);
    return array_map(
        static function (array $record): array {
            $record['id'] = (int) $record['id'];
            $record['regular_wages'] = (float) $record['regular_wages'];
            $record['vacation_pay'] = (float) $record['vacation_pay'];
            $record['paid_days'] = (float) $record['paid_days'];
            return $record;
        },
        $query->fetchAll()
    );
}

function import_employee_pay_history(
    int $employeeId,
    array $payload,
    array $admin
): array {
    assert_employee_access($admin, $employeeId);
    $records = $payload['records'] ?? null;
    if (!is_array($records) || $records === [] || count($records) > 200) {
        throw new ApiException(400, 'invalid_pay_history', 'Provide between 1 and 200 payroll history periods.');
    }

    $normalized = [];
    foreach ($records as $record) {
        if (!is_array($record)) {
            throw new ApiException(400, 'invalid_pay_history', 'Each payroll history row must be an object.');
        }
        $start = valid_iso_date($record['period_start'] ?? null, 'period start');
        $end = valid_iso_date($record['period_end'] ?? null, 'period end');
        if ($end < $start) {
            throw new ApiException(400, 'invalid_pay_history', 'A payroll history period cannot end before it starts.');
        }
        $periodDays = (int) (new DateTimeImmutable($start))->diff(
            new DateTimeImmutable($end)
        )->format('%a') + 1;
        if ($periodDays > 31) {
            throw new ApiException(400, 'invalid_pay_history', 'Each payroll history period must be 31 days or shorter.');
        }
        foreach (['regular_wages', 'vacation_pay', 'paid_days'] as $field) {
            if (!isset($record[$field]) || !is_numeric($record[$field])) {
                throw new ApiException(400, 'invalid_pay_history', 'Enter wages, vacation pay, and paid days for each row.');
            }
        }
        $regularWages = (float) $record['regular_wages'];
        $vacationPay = (float) $record['vacation_pay'];
        $paidDays = (float) $record['paid_days'];
        if (
            !is_finite($regularWages) ||
            $regularWages < 0 ||
            !is_finite($vacationPay) ||
            $vacationPay < 0 ||
            !is_finite($paidDays) ||
            $paidDays < 0 ||
            $paidDays > $periodDays
        ) {
            throw new ApiException(400, 'invalid_pay_history', 'Payroll history values are outside the allowed range.');
        }
        $note = $record['reference_note'] ?? null;
        if ($note !== null && !is_string($note)) {
            throw new ApiException(400, 'invalid_pay_history', 'Payroll reference notes must be text.');
        }
        $note = $note === null ? null : trim($note);
        if ($note !== null && strlen($note) > 255) {
            throw new ApiException(400, 'invalid_pay_history', 'Payroll reference notes must be 255 characters or fewer.');
        }
        $normalized[] = [
            'period_start' => $start,
            'period_end' => $end,
            'regular_wages' => round($regularWages, 2),
            'vacation_pay' => round($vacationPay, 2),
            'paid_days' => round($paidDays, 2),
            'reference_note' => $note,
        ];
    }

    for ($index = 0; $index < count($normalized); $index++) {
        for ($other = 0; $other < $index; $other++) {
            if (
                $normalized[$index]['period_start'] <= $normalized[$other]['period_end'] &&
                $normalized[$index]['period_end'] >= $normalized[$other]['period_start']
            ) {
                throw new ApiException(
                    409,
                    'pay_history_overlap',
                    'Payroll-history periods in the import cannot overlap.'
                );
            }
        }
    }

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $employeeLock = $pdo->prepare(
            'SELECT id FROM employees WHERE id = :employee_id FOR UPDATE'
        );
        $employeeLock->execute(['employee_id' => $employeeId]);
        if ($employeeLock->fetchColumn() === false) {
            throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
        }
        $existing = $pdo->prepare(
            'SELECT period_start, period_end
             FROM employee_pay_history
             WHERE employee_id = :employee_id
               AND period_start <= :period_end
               AND period_end >= :period_start'
        );
        foreach ($normalized as $record) {
            $existing->execute([
                'employee_id' => $employeeId,
                'period_start' => $record['period_start'],
                'period_end' => $record['period_end'],
            ]);
            if ($existing->fetch() !== false) {
                throw new ApiException(
                    409,
                    'pay_history_overlap',
                    'A payroll-history period overlaps data already recorded for this employee.'
                );
            }
        }

        $insert = $pdo->prepare(
            'INSERT INTO employee_pay_history (
                employee_id, period_start, period_end, regular_wages,
                vacation_pay, paid_days, source, reference_note,
                created_by_admin_user_id
             ) VALUES (
                :employee_id, :period_start, :period_end, :regular_wages,
                :vacation_pay, :paid_days, :source, :reference_note,
                :admin_user_id
             )'
        );
        foreach ($normalized as $record) {
            $insert->execute(array_merge(
                ['employee_id' => $employeeId],
                $record,
                [
                    'source' => count($normalized) > 1 ? 'csv_import' : 'manual',
                    'admin_user_id' => $admin['id'],
                ]
            ));
        }
        $pdo->commit();
    } catch (PDOException $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        if ($error->getCode() === '23000') {
            throw new ApiException(409, 'pay_history_duplicate', 'A payroll-history period already exists. Remove duplicate rows and retry.');
        }
        throw $error;
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['status' => 'imported', 'records_imported' => count($normalized)];
}

function validate_special_shift(array $payload, array $admin, int $employeeId): array
{
    $date = valid_iso_date($payload['shift_date'] ?? null, 'shift');
    $locationId = $payload['location_id'] ?? null;
    if ((!is_int($locationId) && !(is_string($locationId) && ctype_digit($locationId))) ||
        (int) $locationId < 1) {
        throw new ApiException(400, 'invalid_schedule_location', 'Choose an assigned work location.');
    }
    $locationId = (int) $locationId;
    assert_employee_access($admin, $employeeId);
    assert_location_access($admin, $locationId);

    $assignment = database()->prepare(
        'SELECT l.timezone
         FROM employee_locations el
         INNER JOIN locations l ON l.id = el.location_id
         INNER JOIN employees e ON e.id = el.employee_id
         WHERE el.employee_id = :employee_id
           AND el.location_id = :location_id
           AND l.is_active = 1 AND e.is_active = 1'
    );
    $assignment->execute(['employee_id' => $employeeId, 'location_id' => $locationId]);
    $timezone = $assignment->fetchColumn();
    if (!is_string($timezone)) {
        throw new ApiException(403, 'location_not_assigned', 'The employee must be assigned to this active location.');
    }
    if ($date < (new DateTimeImmutable('today', new DateTimeZone($timezone)))->format('Y-m-d')) {
        throw new ApiException(400, 'past_special_shift', 'Special shifts must be scheduled for today or a future date at the selected location.');
    }

    $start = valid_local_time($payload['start_time'] ?? null, 'start');
    $end = valid_local_time($payload['end_time'] ?? null, 'end');
    $break = $payload['unpaid_break_minutes'] ?? 0;
    if (!is_int($break) && !(is_string($break) && ctype_digit($break))) {
        throw new ApiException(400, 'invalid_break', 'Unpaid break duration must be whole minutes.');
    }
    $break = (int) $break;
    $startMinutes = ((int) substr($start, 0, 2) * 60) + (int) substr($start, 3, 2);
    $endMinutes = ((int) substr($end, 0, 2) * 60) + (int) substr($end, 3, 2);
    if ($endMinutes <= $startMinutes ||
        $endMinutes - $startMinutes > 16 * 60 ||
        $break >= $endMinutes - $startMinutes ||
        $break > 240) {
        throw new ApiException(400, 'invalid_special_shift_time', 'The shift must end later the same day and have a valid unpaid break.');
    }

    $note = $payload['note'] ?? null;
    if ($note !== null && !is_string($note)) {
        throw new ApiException(400, 'invalid_note', 'The special-shift note must be text.');
    }
    $note = $note === null ? null : trim($note);
    if ($note !== null && strlen($note) > 255) {
        throw new ApiException(400, 'invalid_note', 'The note must be 255 characters or fewer.');
    }
    return [
        'location_id' => $locationId,
        'shift_date' => $date,
        'start_time' => $start,
        'end_time' => $end,
        'unpaid_break_minutes' => $break,
        'note' => $note,
    ];
}

function create_employee_special_shift(
    int $employeeId,
    array $payload,
    array $admin
): array {
    $shift = validate_special_shift($payload, $admin, $employeeId);
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $employeeLock = $pdo->prepare(
            'SELECT id FROM employees WHERE id = :employee_id FOR UPDATE'
        );
        $employeeLock->execute(['employee_id' => $employeeId]);
        if ($employeeLock->fetchColumn() === false) {
            throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
        }
        $existing = $pdo->prepare(
            'SELECT id FROM employee_special_shifts
             WHERE employee_id = :employee_id
               AND location_id = :location_id
               AND shift_date = :shift_date
               AND status = \'scheduled\'
             LIMIT 1'
        );
        $existing->execute([
            'employee_id' => $employeeId,
            'location_id' => $shift['location_id'],
            'shift_date' => $shift['shift_date'],
        ]);
        if ($existing->fetchColumn() !== false) {
            throw new ApiException(
                409,
                'special_shift_exists',
                'A special shift is already scheduled for this employee, location and date.'
            );
        }
        $dayOff = $pdo->prepare(
            'SELECT id FROM employee_schedule_day_offs
             WHERE employee_id = :employee_id
               AND shift_date = :shift_date
               AND (location_id IS NULL OR location_id = :location_id)
               AND cancelled_at_utc IS NULL
             LIMIT 1'
        );
        $dayOff->execute([
            'employee_id' => $employeeId,
            'shift_date' => $shift['shift_date'],
            'location_id' => $shift['location_id'],
        ]);
        if ($dayOff->fetchColumn() !== false) {
            throw new ApiException(
                409,
                'day_off_exists',
                'Remove the day-off exception before assigning a shift.'
            );
        }

        $insert = $pdo->prepare(
            'INSERT INTO employee_special_shifts (
                employee_id, location_id, shift_date, start_time, end_time,
                unpaid_break_minutes, note, created_by_admin_user_id
             ) VALUES (
                :employee_id, :location_id, :shift_date, :start_time, :end_time,
                :unpaid_break_minutes, :note, :admin_user_id
             )'
        );
        $insert->execute(array_merge($shift, [
            'employee_id' => $employeeId,
            'admin_user_id' => $admin['id'],
        ]));
        $shiftId = (int) $pdo->lastInsertId();
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    return ['id' => $shiftId, 'status' => 'scheduled'];
}

function cancel_employee_special_shift(
    int $employeeId,
    int $specialShiftId,
    array $admin
): array {
    assert_employee_access($admin, $employeeId);
    $select = database()->prepare(
        'SELECT location_id FROM employee_special_shifts
         WHERE id = :id AND employee_id = :employee_id AND status = \'scheduled\''
    );
    $select->execute([
        'id' => $specialShiftId,
        'employee_id' => $employeeId,
    ]);
    $locationId = $select->fetchColumn();
    if ($locationId === false) {
        throw new ApiException(404, 'special_shift_not_found', 'The scheduled shift was not found or was already cancelled.');
    }
    assert_location_access($admin, (int) $locationId);

    $update = database()->prepare(
        'UPDATE employee_special_shifts
         SET status = \'cancelled\',
             cancelled_by_admin_user_id = :admin_user_id,
             cancelled_at_utc = UTC_TIMESTAMP(6)
         WHERE id = :id AND employee_id = :employee_id AND status = \'scheduled\''
    );
    $update->execute([
        'admin_user_id' => $admin['id'],
        'id' => $specialShiftId,
        'employee_id' => $employeeId,
    ]);
    if ($update->rowCount() !== 1) {
        throw new ApiException(404, 'special_shift_not_found', 'The scheduled shift was not found or was already cancelled.');
    }
    return ['status' => 'cancelled'];
}

function active_employee_compensation(int $employeeId, string $date): ?array
{
    $query = database()->prepare(
        'SELECT id, compensation_type, gross_amount, standard_weekly_hours,
                vacation_pay_percent, holiday_work_option,
                holiday_option_agreed, agreement_note, effective_from,
                effective_to
         FROM employee_compensation
         WHERE employee_id = :employee_id_for_employee
           AND effective_from <= :effective_from_date
           AND (effective_to IS NULL OR effective_to >= :effective_to_date)
           AND superseded_at_utc IS NULL
         ORDER BY effective_from DESC
         LIMIT 1'
    );
    $query->execute([
        'employee_id_for_employee' => $employeeId,
        'effective_from_date' => $date,
        'effective_to_date' => $date,
    ]);
    $row = $query->fetch();
    if ($row === false) {
        return null;
    }
    $row['gross_amount'] = (float) $row['gross_amount'];
    $row['standard_weekly_hours'] = (float) $row['standard_weekly_hours'];
    $row['vacation_pay_percent'] = (float) $row['vacation_pay_percent'];
    $row['holiday_option_agreed'] = (bool) $row['holiday_option_agreed'];
    $row['hourly_equivalent'] = $row['compensation_type'] === 'hourly'
        ? $row['gross_amount']
        : round(
            $row['gross_amount'] / max(1, $row['standard_weekly_hours'] * 52),
            4
        );
    return $row;
}

function employee_calendar(int $employeeId): array
{
    $today = new DateTimeImmutable('today', new DateTimeZone('America/Toronto'));
    $from = isset($_GET['from'])
        ? valid_iso_date($_GET['from'], 'calendar start')
        : $today->modify('-30 days')->format('Y-m-d');
    $to = isset($_GET['to'])
        ? valid_iso_date($_GET['to'], 'calendar end')
        : $today->modify('+90 days')->format('Y-m-d');
    $fromDate = new DateTimeImmutable($from);
    $toDate = new DateTimeImmutable($to);
    if ($toDate < $fromDate || (int) $fromDate->diff($toDate)->format('%a') > 120) {
        throw new ApiException(400, 'invalid_calendar_range', 'The calendar range must be between 1 and 121 days.');
    }

    $locationQuery = database()->prepare(
        'SELECT l.id, l.name, l.address, l.timezone, l.jurisdiction,
                l.quebec_easter_holiday
         FROM employee_locations el
         INNER JOIN locations l ON l.id = el.location_id
         WHERE el.employee_id = :employee_id AND l.is_active = 1'
    );
    $locationQuery->execute(['employee_id' => $employeeId]);
    $locations = $locationQuery->fetchAll();
    $locationsById = [];
    $organizationIdQuery = database()->prepare(
        'SELECT organization_id FROM employees WHERE id = :employee_id'
    );
    $organizationIdQuery->execute(['employee_id' => $employeeId]);
    $organizationId = $organizationIdQuery->fetchColumn();
    if ($organizationId === false) {
        throw new ApiException(404, 'employee_not_found', 'The employee was not found.');
    }
    foreach ($locations as $location) {
        $location['id'] = (int) $location['id'];
        $locationsById[$location['id']] = $location;
    }

    $scheduleQuery = database()->prepare(
        'SELECT s.id AS schedule_id, s.effective_from, s.effective_to,
                s.superseded_at_utc, d.weekday, d.location_id, d.start_time,
                d.end_time, d.unpaid_break_minutes
         FROM employee_schedules s
         LEFT JOIN employee_schedule_days d ON d.schedule_id = s.id
         WHERE s.employee_id = :employee_id
           AND s.effective_from <= :calendar_end
           AND (s.effective_to IS NULL OR s.effective_to >= :calendar_start)
           AND s.superseded_at_utc IS NULL
         ORDER BY s.effective_from DESC'
    );
    $scheduleQuery->execute([
        'employee_id' => $employeeId,
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $scheduleVersions = [];
    foreach ($scheduleQuery->fetchAll() as $row) {
        $scheduleId = (int) $row['schedule_id'];
        if (!isset($scheduleVersions[$scheduleId])) {
            $scheduleVersions[$scheduleId] = [
                'effective_from' => $row['effective_from'],
                'effective_to' => $row['effective_to'],
                'days' => [],
            ];
        }
        if ($row['weekday'] !== null) {
            $scheduleVersions[$scheduleId]['days'][(int) $row['weekday']] = [
                'location_id' => (int) $row['location_id'],
                'start_time' => substr($row['start_time'], 0, 5),
                'end_time' => substr($row['end_time'], 0, 5),
                'unpaid_break_minutes' => (int) $row['unpaid_break_minutes'],
            ];
        }
    }

    $specialQuery = database()->prepare(
        'SELECT id, location_id, shift_date, start_time, end_time,
                unpaid_break_minutes, note
         FROM employee_special_shifts
         WHERE employee_id = :employee_id
           AND shift_date BETWEEN :calendar_start AND :calendar_end
           AND status = \'scheduled\'
         ORDER BY shift_date, start_time'
    );
    $specialQuery->execute([
        'employee_id' => $employeeId,
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $specialByDate = [];
    foreach ($specialQuery->fetchAll() as $row) {
        $locationId = (int) $row['location_id'];
        if (!isset($locationsById[$locationId])) {
            continue;
        }
        $specialByDate[$row['shift_date']][$locationId] = [
            'id' => (int) $row['id'],
            'location_id' => $locationId,
            'start_time' => substr($row['start_time'], 0, 5),
            'end_time' => substr($row['end_time'], 0, 5),
            'unpaid_break_minutes' => (int) $row['unpaid_break_minutes'],
            'note' => $row['note'],
            'source' => 'special',
        ];
    }

    $leaveQuery = database()->prepare(
        'SELECT id, location_id, leave_type, start_date, end_date,
                start_time, end_time, timezone, status, reason, decision_note
         FROM leave_requests
         WHERE employee_id = :employee_id
           AND status IN (\'pending\', \'approved\')
           AND start_date <= :calendar_end
           AND end_date >= :calendar_start'
    );
    $leaveQuery->execute([
        'employee_id' => $employeeId,
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $leaves = $leaveQuery->fetchAll();
    $approvedLeaveDates = [];
    foreach ($leaves as $leave) {
        if ($leave['status'] !== 'approved') {
            continue;
        }
        $leaveStart = new DateTimeImmutable($leave['start_date']);
        $leaveEnd = new DateTimeImmutable($leave['end_date']);
        for ($leaveDate = $leaveStart; $leaveDate <= $leaveEnd; $leaveDate = $leaveDate->modify('+1 day')) {
            $approvedLeaveDates[$leaveDate->format('Y-m-d')] = true;
        }
    }

    $dayOffQuery = database()->prepare(
        'SELECT d.id, d.location_id, d.shift_date, d.reason, l.name AS location_name
         FROM employee_schedule_day_offs AS d
         LEFT JOIN locations AS l ON l.id = d.location_id
         WHERE d.employee_id = :employee_id
           AND d.shift_date BETWEEN :calendar_start AND :calendar_end
           AND d.cancelled_at_utc IS NULL
         ORDER BY d.shift_date'
    );
    $dayOffQuery->execute([
        'employee_id' => $employeeId,
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $dayOffMap = [];
    $dayOffsByDate = [];
    foreach ($dayOffQuery->fetchAll() as $dayOff) {
        $locationId = $dayOff['location_id'] === null
            ? 0
            : (int) $dayOff['location_id'];
        if ($locationId !== 0 && !isset($locationsById[$locationId])) {
            continue;
        }
        $dayOffMap[$dayOff['shift_date']][$locationId] = true;
        $dayOffsByDate[$dayOff['shift_date']][] = [
            'type' => 'day_off',
            'id' => (int) $dayOff['id'],
            'date' => $dayOff['shift_date'],
            'location_id' => $locationId === 0 ? null : $locationId,
            'location_name' => $dayOff['location_name'],
            'reason' => $dayOff['reason'],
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
        'organization_id' => $organizationId,
        'calendar_start' => $from,
        'calendar_end' => $to,
    ]);
    $closuresByDate = [];
    $closuresEventsByDate = [];
    foreach ($closureQuery->fetchAll() as $closure) {
        $locationId = $closure['location_id'] === null
            ? 0
            : (int) $closure['location_id'];
        if ($locationId !== 0 && !isset($locationsById[$locationId])) {
            continue;
        }
        $closureStart = new DateTimeImmutable($closure['start_date']);
        $closureEnd = new DateTimeImmutable($closure['end_date']);
        for (
            $date = $closureStart > $fromDate ? $closureStart : $fromDate;
            $date <= ($closureEnd < $toDate ? $closureEnd : $toDate);
            $date = $date->modify('+1 day')
        ) {
            $dateString = $date->format('Y-m-d');
            $closuresByDate[$dateString][$locationId] = true;
            $closuresEventsByDate[$dateString][] = [
                'type' => 'closure',
                'id' => (int) $closure['id'],
                'date' => $dateString,
                'location_id' => $locationId === 0 ? null : $locationId,
                'location_name' => $closure['location_name'],
                'reason' => $closure['reason'],
            ];
        }
    }

    $utcStart = (new DateTimeImmutable($from . 'T00:00:00', new DateTimeZone('UTC')))
        ->modify('-1 day');
    $utcEnd = (new DateTimeImmutable($to . 'T23:59:59', new DateTimeZone('UTC')))
        ->modify('+1 day');
    $shiftQuery = database()->prepare(
        'SELECT id, location_id, clocked_in_at_utc, clocked_out_at_utc
         FROM shifts
         WHERE employee_id = :employee_id
           AND clocked_in_at_utc BETWEEN :utc_start AND :utc_end
         ORDER BY clocked_in_at_utc'
    );
    $shiftQuery->execute([
        'employee_id' => $employeeId,
        'utc_start' => $utcStart->format('Y-m-d H:i:s'),
        'utc_end' => $utcEnd->format('Y-m-d H:i:s'),
    ]);
    $actualByDate = [];
    foreach ($shiftQuery->fetchAll() as $shift) {
        $locationId = $shift['location_id'] === null ? 0 : (int) $shift['location_id'];
        $location = $locationsById[$locationId] ?? null;
        if ($location === null) {
            continue;
        }
        $clockIn = new DateTimeImmutable(
            $shift['clocked_in_at_utc'],
            new DateTimeZone('UTC')
        );
        $localStart = $clockIn->setTimezone(new DateTimeZone($location['timezone']));
        $localDate = $localStart->format('Y-m-d');
        if ($localDate < $from || $localDate > $to) {
            continue;
        }
        $localEnd = $shift['clocked_out_at_utc'] === null
            ? null
            : (new DateTimeImmutable(
                $shift['clocked_out_at_utc'],
                new DateTimeZone('UTC')
            ))->setTimezone(new DateTimeZone($location['timezone']));
        $actualByDate[$localDate][$locationId][] = [
            'id' => (int) $shift['id'],
            'location_id' => $locationId,
            'start_time' => $localStart->format('H:i'),
            'end_time' => $localEnd?->format('H:i'),
            'hours' => $localEnd === null
                ? null
                : round(max(0, $localEnd->getTimestamp() - $localStart->getTimestamp()) / 3600, 2),
            'status' => $localEnd === null ? 'in_progress' : 'worked',
            'source' => 'actual',
        ];
    }

    $payHistory = list_employee_pay_history($employeeId);
    $events = [];
    $regularScheduledDays = [];
    $holidayCache = [];
    for ($date = $fromDate; $date <= $toDate; $date = $date->modify('+1 day')) {
        $dateString = $date->format('Y-m-d');
        $weekday = (int) $date->format('N');
        foreach ($scheduleVersions as $version) {
            if (
                $version['effective_from'] > $dateString ||
                ($version['effective_to'] !== null && $version['effective_to'] < $dateString)
            ) {
                continue;
            }
            if (isset($version['days'][$weekday])) {
                $day = $version['days'][$weekday];
                $regularScheduledDays[$dateString][$day['location_id']] = true;
                $location = $locationsById[$day['location_id']] ?? null;
                if (
                    $location !== null &&
                    !isset($dayOffMap[$dateString][0]) &&
                    !isset($dayOffMap[$dateString][$day['location_id']]) &&
                    !isset($closuresByDate[$dateString][0]) &&
                    !isset($closuresByDate[$dateString][$day['location_id']]) &&
                    !isset($specialByDate[$dateString][$day['location_id']]) &&
                    !isset($actualByDate[$dateString][$day['location_id']])
                ) {
                    $startMinute = ((int) substr($day['start_time'], 0, 2) * 60)
                        + (int) substr($day['start_time'], 3, 2);
                    $endMinute = ((int) substr($day['end_time'], 0, 2) * 60)
                        + (int) substr($day['end_time'], 3, 2);
                    $duration = ($endMinute - $startMinute) / 60
                        - ($day['unpaid_break_minutes'] / 60);
                    $events[] = calendar_shift_event(
                        $employeeId,
                        $dateString,
                        $day['location_id'],
                        $location,
                        $day['start_time'],
                        $day['end_time'],
                        round($duration, 2),
                        'scheduled',
                        $payHistory,
                        true,
                        isset($approvedLeaveDates[$dateString])
                    );
                }
            }
            break;
        }

        foreach ($specialByDate[$dateString] ?? [] as $locationId => $special) {
            if (
                isset($dayOffMap[$dateString][0]) ||
                isset($dayOffMap[$dateString][$locationId]) ||
                isset($actualByDate[$dateString][$locationId])
            ) {
                continue;
            }
            $location = $locationsById[$locationId];
            $startMinute = ((int) substr($special['start_time'], 0, 2) * 60)
                + (int) substr($special['start_time'], 3, 2);
            $endMinute = ((int) substr($special['end_time'], 0, 2) * 60)
                + (int) substr($special['end_time'], 3, 2);
            $duration = ($endMinute - $startMinute) / 60
                - ($special['unpaid_break_minutes'] / 60);
            $year = (int) $date->format('Y');
            $cacheKey = $locationId . ':' . $year;
            if (!isset($holidayCache[$cacheKey])) {
                $holidayCache[$cacheKey] = public_holidays_for_year(
                    $location['jurisdiction'],
                    $year,
                    $location['quebec_easter_holiday']
                );
            }
            $regularDay = isset($regularScheduledDays[$dateString][$locationId]);
            $events[] = array_merge(
                calendar_shift_event(
                    $employeeId,
                    $dateString,
                    $locationId,
                    $location,
                    $special['start_time'],
                    $special['end_time'],
                    round($duration, 2),
                    'special',
                    $payHistory,
                    $regularDay,
                    isset($approvedLeaveDates[$dateString])
                ),
                ['note' => $special['note']]
            );
        }
        foreach ($actualByDate[$dateString] ?? [] as $locationId => $actualShifts) {
            $location = $locationsById[$locationId];
            foreach ($actualShifts as $actual) {
                $regularDay = isset($regularScheduledDays[$dateString][$locationId]);
                $event = calendar_shift_event(
                    $employeeId,
                    $dateString,
                    $locationId,
                    $location,
                    $actual['start_time'],
                    $actual['end_time'],
                    $actual['hours'],
                    'actual',
                    $payHistory,
                    $regularDay,
                    isset($approvedLeaveDates[$dateString])
                );
                $event['id'] = $actual['id'];
                $event['status'] = $actual['status'];
                $events[] = $event;
            }
        }

        foreach ($locationsById as $locationId => $location) {
            $cacheKey = $locationId . ':' . (int) $date->format('Y');
            if (!isset($holidayCache[$cacheKey])) {
                $holidayCache[$cacheKey] = public_holidays_for_year(
                    $location['jurisdiction'],
                    (int) $date->format('Y'),
                    $location['quebec_easter_holiday']
                );
            }
            foreach ($holidayCache[$cacheKey] as $holiday) {
                if ($holiday['date'] !== $dateString) {
                    continue;
                }
                $events[] = [
                    'type' => 'holiday',
                    'date' => $dateString,
                    'location_id' => $locationId,
                    'location_name' => $location['name'],
                    'jurisdiction' => $location['jurisdiction'],
                    'name' => $holiday['name'],
                    'requires_review' => $holiday['requires_review'],
                    'rule_version' => $holiday['rule_version'],
                    'source_url' => $holiday['source_url'],
                ];
            }
        }

        foreach ($leaves as $leave) {
            if ($leave['start_date'] > $dateString || $leave['end_date'] < $dateString) {
                continue;
            }
            $events[] = [
                'type' => 'leave',
                'date' => $dateString,
                'id' => (int) $leave['id'],
                'leave_type' => $leave['leave_type'],
                'status' => $leave['status'],
                'location_id' => (int) $leave['location_id'],
                'start_time' => $leave['start_time'] === null
                    ? null
                    : substr($leave['start_time'], 0, 5),
                'end_time' => $leave['end_time'] === null
                    ? null
                    : substr($leave['end_time'], 0, 5),
                'reason' => $leave['reason'],
                'decision_note' => $leave['decision_note'],
            ];
        }
        array_push(
            $events,
            ...($dayOffsByDate[$dateString] ?? []),
            ...($closuresEventsByDate[$dateString] ?? [])
        );
    }

    usort($events, static function (array $left, array $right): int {
        $date = strcmp($left['date'], $right['date']);
        if ($date !== 0) {
            return $date;
        }
        $priority = [
            'holiday' => 0,
            'closure' => 1,
            'day_off' => 2,
            'leave' => 3,
            'actual' => 4,
            'special' => 5,
            'scheduled' => 6,
        ];
        return ($priority[$left['type']] ?? 5) <=> ($priority[$right['type']] ?? 5);
    });

    $compensation = active_employee_compensation($employeeId, $today->format('Y-m-d'));
    return [
        'from' => $from,
        'to' => $to,
        'events' => $events,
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

function calendar_shift_event(
    int $employeeId,
    string $date,
    int $locationId,
    array $location,
    ?string $startTime,
    ?string $endTime,
    ?float $hours,
    string $source,
    array $payHistory,
    bool $scheduledRegularDay = false,
    bool $overlapsApprovedLeave = false,
    bool $breaksIncluded = false
): array {
    $event = [
        'type' => $source,
        'date' => $date,
        'location_id' => $locationId,
        'location_name' => $location['name'],
        'jurisdiction' => $location['jurisdiction'],
        'timezone' => $location['timezone'],
        'start_time' => $startTime,
        'end_time' => $endTime,
        'hours' => $hours,
    ];
    if ($overlapsApprovedLeave) {
        $event['overlaps_approved_absence'] = true;
    }
    if ($hours === null || $hours <= 0) {
        return $event;
    }

    $holiday = null;
    foreach (public_holidays_for_year(
        $location['jurisdiction'],
        (int) substr($date, 0, 4),
        $location['quebec_easter_holiday']
    ) as $candidate) {
        if ($candidate['date'] === $date) {
            $holiday = $candidate;
            break;
        }
    }
    if ($holiday === null) {
        return $event;
    }

    $compensation = active_employee_compensation($employeeId, $date);
    $event['holiday_name'] = $holiday['name'];
    $event['holiday_work_pay'] = $compensation === null
        ? [
            'status' => 'requires_review',
            'review_required' => true,
            'notice' => 'No effective compensation record exists for this shift.',
        ]
        : holiday_work_compensation_estimate(
            $location['jurisdiction'],
            $compensation,
            $hours,
            holiday_pay_history_estimate(
                $location['jurisdiction'],
                $date,
                $payHistory
            ),
            $scheduledRegularDay
        );
    if ($source === 'actual') {
        $event['holiday_work_pay']['review_required'] = true;
        $event['holiday_work_pay']['status'] = 'requires_review';
        if (!$breaksIncluded) {
            $event['holiday_work_pay']['review_reasons'][] =
                'Actual break intervals and paid status have not been verified.';
        }
    }

    return $event;
}
