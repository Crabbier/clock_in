<?php

declare(strict_types=1);

function handle_payroll_admin_request(string $path, string $method): ?array
{
    if ($path !== '/admin/pay-schedule' && !str_starts_with($path, '/admin/payroll/')) {
        return null;
    }

    $user = authenticated_admin_user();
    require_admin_role($user, 'admin');
    require_payroll_export_feature($user);

    if ($path === '/admin/pay-schedule' && $method === 'GET') {
        return ['status' => 200, 'body' => ['schedule' => get_organization_pay_schedule($user)]];
    }
    if ($path === '/admin/pay-schedule' && $method === 'PUT') {
        return [
            'status' => 200,
            'body' => ['schedule' => save_organization_pay_schedule(read_json_request(), $user)],
        ];
    }
    if ($path === '/admin/payroll/period' && $method === 'GET') {
        $schedule = get_organization_pay_schedule($user);
        if ($schedule === null) {
            throw new ApiException(409, 'pay_schedule_missing', 'Configure a pay schedule first.');
        }
        $onDate = valid_iso_date($_GET['on_date'] ?? null, 'period date');
        return [
            'status' => 200,
            'body' => payroll_period_navigation($schedule, $onDate),
        ];
    }
    if ($path === '/admin/payroll/runs' && $method === 'GET') {
        $from = isset($_GET['from']) ? valid_iso_date($_GET['from'], 'period start') : null;
        $to = isset($_GET['to']) ? valid_iso_date($_GET['to'], 'period end') : null;
        return [
            'status' => 200,
            'body' => ['runs' => list_organization_payroll_runs($user, $from, $to)],
        ];
    }
    if ($path === '/admin/payroll/runs' && $method === 'POST') {
        return [
            'status' => 201,
            'body' => create_payroll_run(read_json_request(), $user),
        ];
    }
    if (
        preg_match(
            '#^/admin/payroll/runs/(\d+)/export\.csv$#',
            $path,
            $matches
        ) === 1 &&
        $method === 'GET'
    ) {
        $run = load_payroll_run((int) $matches[1], $user);
        if ($run['status'] !== 'locked') {
            throw new ApiException(
                409,
                'payroll_run_not_locked',
                'Lock the approved payroll run before exporting it.'
            );
        }
        return [
            'status' => 200,
            'content_type' => 'text/csv; charset=utf-8',
            'filename' => sprintf(
                'payroll-%s-%s.csv',
                $run['period_start'],
                $run['period_end']
            ),
            'body' => payroll_run_csv($run, list_payroll_run_lines((int) $run['id'])),
        ];
    }
    if (
        preg_match('#^/admin/payroll/runs/(\d+)/approve$#', $path, $matches) === 1 &&
        $method === 'PATCH'
    ) {
        return [
            'status' => 200,
            'body' => approve_payroll_run(
                (int) $matches[1],
                read_json_request(),
                $user
            ),
        ];
    }
    if (
        preg_match('#^/admin/payroll/runs/(\d+)/lock$#', $path, $matches) === 1 &&
        $method === 'PATCH'
    ) {
        return [
            'status' => 200,
            'body' => lock_payroll_run((int) $matches[1], read_json_request(), $user),
        ];
    }
    if (
        preg_match('#^/admin/payroll/runs/(\d+)/refresh$#', $path, $matches) === 1 &&
        $method === 'PATCH'
    ) {
        return [
            'status' => 200,
            'body' => refresh_payroll_run((int) $matches[1], $user),
        ];
    }
    if (
        preg_match('#^/admin/payroll/runs/(\d+)$#', $path, $matches) === 1 &&
        $method === 'GET'
    ) {
        $run = load_payroll_run((int) $matches[1], $user);
        return [
            'status' => 200,
            'body' => [
                'run' => payroll_run_payload($run),
                'lines' => list_payroll_run_lines((int) $run['id']),
            ],
        ];
    }

    throw new ApiException(404, 'not_found', 'The requested API endpoint was not found.');
}

function require_payroll_export_feature(array $user): void
{
    if (
        !organization_has_plan_feature(
            (int) $user['organization_id'],
            'payroll_export'
        ) ||
        !organization_has_plan_feature(
            (int) $user['organization_id'],
            'daily_gross_estimates'
        )
    ) {
        throw new ApiException(
            403,
            'feature_not_available',
            'Payroll period approval and export are not available on the current plan.'
        );
    }
}

function get_organization_pay_schedule(array $user): ?array
{
    $query = database()->prepare(
        'SELECT frequency, anchor_date, pay_day_offset_days, updated_at_utc
         FROM organization_pay_schedules
         WHERE organization_id = :organization_id'
    );
    $query->execute(['organization_id' => $user['organization_id']]);
    $schedule = $query->fetch();
    if ($schedule === false) {
        return null;
    }
    return [
        'frequency' => $schedule['frequency'],
        'anchor_date' => $schedule['anchor_date'],
        'pay_day_offset_days' => (int) $schedule['pay_day_offset_days'],
        'updated_at_utc' => (new DateTimeImmutable(
            $schedule['updated_at_utc'],
            new DateTimeZone('UTC')
        ))->format('Y-m-d\TH:i:s\Z'),
    ];
}

function validate_organization_pay_schedule(
    array $payload,
    ?array $existing = null
): array {
    $frequency = $payload['frequency'] ?? $existing['frequency'] ?? null;
    if (
        !is_string($frequency) ||
        !in_array($frequency, ['weekly', 'biweekly', 'semimonthly', 'monthly'], true)
    ) {
        throw new ApiException(
            400,
            'invalid_pay_schedule',
            'Choose weekly, biweekly, semimonthly, or monthly pay periods.'
        );
    }
    $anchorValue = array_key_exists('anchor_date', $payload)
        ? $payload['anchor_date']
        : ($existing['anchor_date'] ?? null);
    $anchorDate = null;
    if ($frequency === 'weekly' || $frequency === 'biweekly') {
        $anchorDate = valid_iso_date($anchorValue, 'pay period anchor');
    } elseif ($anchorValue !== null) {
        $anchorDate = valid_iso_date($anchorValue, 'pay period anchor');
    }
    $offsetValue = $payload['pay_day_offset_days'] ??
        $existing['pay_day_offset_days'] ??
        5;
    if (
        (!is_int($offsetValue) && !(is_string($offsetValue) && ctype_digit($offsetValue))) ||
        (int) $offsetValue < 0 ||
        (int) $offsetValue > 31
    ) {
        throw new ApiException(
            400,
            'invalid_pay_schedule',
            'Pay day offset must be a whole number from 0 to 31.'
        );
    }
    $reason = validate_payroll_action_reason($payload['reason'] ?? null);
    return [
        'frequency' => $frequency,
        'anchor_date' => $anchorDate,
        'pay_day_offset_days' => (int) $offsetValue,
        'reason' => $reason,
    ];
}

function validate_payroll_action_reason(mixed $value): string
{
    $reason = trim(is_string($value) ? $value : '');
    if (strlen($reason) < 5 || strlen($reason) > 500) {
        throw new ApiException(
            400,
            'invalid_reason',
            'Provide a reason between 5 and 500 characters.'
        );
    }
    return $reason;
}

function save_organization_pay_schedule(array $payload, array $user): array
{
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $organization = $pdo->prepare(
            'SELECT id FROM organizations WHERE id = :organization_id FOR UPDATE'
        );
        $organization->execute(['organization_id' => $user['organization_id']]);
        if ($organization->fetchColumn() === false) {
            throw new ApiException(404, 'organization_not_found', 'The organization was not found.');
        }
        $currentQuery = $pdo->prepare(
            'SELECT frequency, anchor_date, pay_day_offset_days
             FROM organization_pay_schedules
             WHERE organization_id = :organization_id
             FOR UPDATE'
        );
        $currentQuery->execute(['organization_id' => $user['organization_id']]);
        $current = $currentQuery->fetch();
        $schedule = validate_organization_pay_schedule(
            $payload,
            $current === false ? null : $current
        );

        if ($current === false) {
            $insert = $pdo->prepare(
                'INSERT INTO organization_pay_schedules (
                    organization_id, frequency, anchor_date, pay_day_offset_days,
                    created_by_admin_user_id, updated_by_admin_user_id
                 ) VALUES (
                    :organization_id, :frequency, :anchor_date, :pay_day_offset_days,
                    :admin_user_id, :admin_user_id
                 )'
            );
            $insert->execute([
                'organization_id' => $user['organization_id'],
                'frequency' => $schedule['frequency'],
                'anchor_date' => $schedule['anchor_date'],
                'pay_day_offset_days' => $schedule['pay_day_offset_days'],
                'admin_user_id' => $user['id'],
            ]);
        } else {
            $update = $pdo->prepare(
                'UPDATE organization_pay_schedules
                 SET frequency = :frequency,
                     anchor_date = :anchor_date,
                     pay_day_offset_days = :pay_day_offset_days,
                     updated_by_admin_user_id = :admin_user_id
                 WHERE organization_id = :organization_id'
            );
            $update->execute([
                'frequency' => $schedule['frequency'],
                'anchor_date' => $schedule['anchor_date'],
                'pay_day_offset_days' => $schedule['pay_day_offset_days'],
                'admin_user_id' => $user['id'],
                'organization_id' => $user['organization_id'],
            ]);
        }

        $history = $pdo->prepare(
            'INSERT INTO organization_pay_schedule_changes (
                organization_id, admin_user_id, reason,
                old_frequency, old_anchor_date, old_pay_day_offset_days,
                new_frequency, new_anchor_date, new_pay_day_offset_days
             ) VALUES (
                :organization_id, :admin_user_id, :reason,
                :old_frequency, :old_anchor_date, :old_offset,
                :new_frequency, :new_anchor_date, :new_offset
             )'
        );
        $history->execute([
            'organization_id' => $user['organization_id'],
            'admin_user_id' => $user['id'],
            'reason' => $schedule['reason'],
            'old_frequency' => $current === false ? null : $current['frequency'],
            'old_anchor_date' => $current === false ? null : $current['anchor_date'],
            'old_offset' => $current === false ? null : $current['pay_day_offset_days'],
            'new_frequency' => $schedule['frequency'],
            'new_anchor_date' => $schedule['anchor_date'],
            'new_offset' => $schedule['pay_day_offset_days'],
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return get_organization_pay_schedule($user);
}

function payroll_period_for_date(array $schedule, string $onDate): array
{
    $date = new DateTimeImmutable($onDate, new DateTimeZone('UTC'));
    $frequency = $schedule['frequency'];
    if ($frequency === 'weekly' || $frequency === 'biweekly') {
        if (!is_string($schedule['anchor_date'] ?? null)) {
            throw new ApiException(
                409,
                'pay_schedule_anchor_missing',
                'Set an anchor date for weekly or biweekly pay periods.'
            );
        }
        $anchor = new DateTimeImmutable($schedule['anchor_date'], new DateTimeZone('UTC'));
        $days = (int) floor(
            ($date->getTimestamp() - $anchor->getTimestamp()) / 86400
        );
        $periodLength = $frequency === 'weekly' ? 7 : 14;
        $periodIndex = (int) floor($days / $periodLength);
        $periodStart = $anchor->modify(($periodIndex * $periodLength) . ' days');
        $periodEnd = $periodStart->modify('+' . ($periodLength - 1) . ' days');
    } elseif ($frequency === 'semimonthly') {
        $periodStart = new DateTimeImmutable(
            $date->format('Y-m-') . ($date->format('d') <= '15' ? '01' : '16'),
            new DateTimeZone('UTC')
        );
        $periodEnd = $date->format('d') <= '15'
            ? $periodStart->modify('+14 days')
            : $date->modify('last day of this month')->setTime(0, 0);
    } else {
        $periodStart = $date->modify('first day of this month')->setTime(0, 0);
        $periodEnd = $date->modify('last day of this month')->setTime(0, 0);
    }
    $offset = (int) ($schedule['pay_day_offset_days'] ?? 5);
    $payDate = $periodEnd->modify('+' . $offset . ' days');
    return [
        'frequency' => $frequency,
        'period_start' => $periodStart->format('Y-m-d'),
        'period_end' => $periodEnd->format('Y-m-d'),
        'pay_date' => $payDate->format('Y-m-d'),
    ];
}

function payroll_period_navigation(array $schedule, string $onDate): array
{
    $period = payroll_period_for_date($schedule, $onDate);
    $previousDate = (new DateTimeImmutable($period['period_start'], new DateTimeZone('UTC')))
        ->modify('-1 day')
        ->format('Y-m-d');
    $nextDate = (new DateTimeImmutable($period['period_end'], new DateTimeZone('UTC')))
        ->modify('+1 day')
        ->format('Y-m-d');
    return [
        'schedule' => $schedule,
        'period' => $period,
        'previous_period' => payroll_period_for_date($schedule, $previousDate),
        'next_period' => payroll_period_for_date($schedule, $nextDate),
    ];
}

function payroll_periods_per_year(string $frequency): int
{
    return match ($frequency) {
        'weekly' => 52,
        'biweekly' => 26,
        'semimonthly' => 24,
        'monthly' => 12,
        default => throw new ApiException(400, 'invalid_pay_schedule', 'The pay frequency is invalid.'),
    };
}

function list_organization_payroll_runs(
    array $user,
    ?string $from = null,
    ?string $to = null
): array
{
    $sql = 'SELECT id, frequency, period_start, period_end, pay_date, status,
                   total_gross_estimate, review_required_count, approval_note,
                   approved_at_utc, locked_at_utc, created_at_utc
            FROM payroll_runs
            WHERE organization_id = :organization_id';
    $parameters = ['organization_id' => $user['organization_id']];
    if ($from !== null) {
        $sql .= ' AND period_end >= :from_date';
        $parameters['from_date'] = $from;
    }
    if ($to !== null) {
        $sql .= ' AND period_start <= :to_date';
        $parameters['to_date'] = $to;
    }
    $sql .= ' ORDER BY period_start DESC, id DESC LIMIT 100';
    $query = database()->prepare($sql);
    $query->execute($parameters);
    return array_map('payroll_run_payload', $query->fetchAll());
}

function payroll_run_payload(array $run): array
{
    return [
        'id' => (int) $run['id'],
        'frequency' => $run['frequency'],
        'period_start' => $run['period_start'],
        'period_end' => $run['period_end'],
        'pay_date' => $run['pay_date'],
        'status' => $run['status'],
        'total_gross_estimate' => (float) $run['total_gross_estimate'],
        'review_required_count' => (int) $run['review_required_count'],
        'approved_at_utc' => payroll_datetime($run['approved_at_utc']),
        'locked_at_utc' => payroll_datetime($run['locked_at_utc']),
        'created_at_utc' => payroll_datetime($run['created_at_utc']),
        'approval_note' => $run['approval_note'],
    ];
}

function payroll_datetime(?string $value): ?string
{
    if ($value === null) {
        return null;
    }
    return (new DateTimeImmutable($value, new DateTimeZone('UTC')))
        ->format('Y-m-d\TH:i:s\Z');
}

function load_payroll_run(int $runId, array $user, bool $forUpdate = false): array
{
    $sql = 'SELECT * FROM payroll_runs
            WHERE id = :id AND organization_id = :organization_id';
    if ($forUpdate) {
        $sql .= ' FOR UPDATE';
    }
    $query = database()->prepare($sql);
    $query->execute([
        'id' => $runId,
        'organization_id' => $user['organization_id'],
    ]);
    $run = $query->fetch();
    if ($run === false) {
        throw new ApiException(404, 'payroll_run_not_found', 'The payroll run was not found.');
    }
    return $run;
}

function list_payroll_run_lines(int $runId): array
{
    $query = database()->prepare(
        'SELECT id, employee_id, employee_name_snapshot, line_type,
                shift_id, location_id, location_name_snapshot, work_date,
                timezone, start_time_local, end_time_local, elapsed_hours,
                unpaid_break_minutes, payable_hours, compensation_type,
                gross_rate, gross_amount_estimate, currency_code,
                review_status, review_reason, details_json,
                source_shift_updated_at_utc, source_location_updated_at_utc,
                source_breaks_updated_at_utc, source_compensation_id
         FROM payroll_run_lines
         WHERE payroll_run_id = :run_id
         ORDER BY employee_name_snapshot, work_date, start_time_local, id'
    );
    $query->execute(['run_id' => $runId]);
    return array_map(
        static function (array $line): array {
            foreach (['elapsed_hours', 'unpaid_break_minutes', 'payable_hours', 'gross_rate', 'gross_amount_estimate'] as $field) {
                $line[$field] = $line[$field] === null ? null : (float) $line[$field];
            }
            $line['id'] = (int) $line['id'];
            $line['employee_id'] = (int) $line['employee_id'];
            $line['shift_id'] = $line['shift_id'] === null ? null : (int) $line['shift_id'];
            $line['location_id'] = $line['location_id'] === null ? null : (int) $line['location_id'];
            try {
                $line['details'] = json_decode(
                    $line['details_json'],
                    true,
                    16,
                    JSON_THROW_ON_ERROR
                );
            } catch (JsonException) {
                throw new RuntimeException('A payroll-run snapshot contains invalid details.');
            }
            unset($line['details_json']);
            return $line;
        },
        $query->fetchAll()
    );
}

function payroll_insert_line(PDO $pdo, array $line): void
{
    $query = $pdo->prepare(
        'INSERT INTO payroll_run_lines (
            payroll_run_id, employee_id, employee_name_snapshot, line_type,
            shift_id, location_id, location_name_snapshot, work_date, timezone,
            start_time_local, end_time_local, elapsed_hours, unpaid_break_minutes,
            payable_hours, compensation_type, gross_rate, gross_amount_estimate,
            review_status, review_reason, details_json,
            source_shift_updated_at_utc, source_location_updated_at_utc,
            source_breaks_updated_at_utc,
            source_compensation_id
         ) VALUES (
            :payroll_run_id, :employee_id, :employee_name_snapshot, :line_type,
            :shift_id, :location_id, :location_name_snapshot, :work_date, :timezone,
            :start_time_local, :end_time_local, :elapsed_hours, :unpaid_break_minutes,
            :payable_hours, :compensation_type, :gross_rate, :gross_amount_estimate,
            :review_status, :review_reason, :details_json,
            :source_shift_updated_at_utc, :source_location_updated_at_utc,
            :source_breaks_updated_at_utc,
            :source_compensation_id
         )'
    );
    $line['details_json'] = json_encode(
        $line['details'],
        JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR
    );
    unset($line['details']);
    $query->execute($line);
}

function payroll_add_run_lines(
    PDO $pdo,
    array $user,
    array $run,
    array $period
): array {
    $calendar = admin_schedule_calendar(
        $user,
        $period['period_start'],
        $period['period_end'],
        null
    );
    $totalGross = 0.0;
    $reviewRequired = 0;
    $lineCount = 0;
    $hourlyEmployees = [];
    foreach ($calendar['events'] as $event) {
        if (($event['type'] ?? null) !== 'actual') {
            continue;
        }
        $employeeId = (int) $event['employee_id'];
        $type = $event['compensation_type'] ?? null;
        $lineType = $type === 'annual_salary' ? 'attendance_detail' : 'hourly_shift';
        $amount = $lineType === 'hourly_shift'
            ? ($event['gross_estimate_amount'] ?? null)
            : null;
        $reviewStatus = $lineType === 'attendance_detail'
            ? 'informational'
            : (is_numeric($amount) &&
                    ($event['gross_estimate_status'] ?? null) === 'estimated'
                ? 'estimated'
                : 'requires_review');
        $reviewReason = $lineType === 'attendance_detail'
            ? 'Annual salary is paid as a period amount; shift detail is informational.'
            : ($event['gross_estimate_reason'] ?? null);
        if (
            $lineType === 'hourly_shift' &&
            is_array($event['holiday_work_pay'] ?? null) &&
            ($event['holiday_work_pay']['review_required'] ?? false)
        ) {
            $reviewStatus = 'requires_review';
            $reviewReason = trim(
                (string) $reviewReason . ' Statutory holiday pay is separate and requires review.'
            );
        }
        if ($reviewStatus === 'requires_review') {
            $reviewRequired++;
        }
        if ($lineType === 'hourly_shift' && is_numeric($amount)) {
            $totalGross += (float) $amount;
            $hourlyEmployees[$employeeId] = true;
        }
        $details = [
            'gross_estimate_note' => $event['gross_estimate_note'] ?? null,
            'gross_estimate_scope' => $event['gross_estimate_scope'] ?? null,
            'breaks' => $event['breaks'] ?? [],
            'break_tracking_complete' => $event['break_tracking_complete'] ?? false,
            'holiday_name' => $event['holiday_name'] ?? null,
            'holiday_work_pay' => $event['holiday_work_pay'] ?? null,
        ];
        payroll_insert_line($pdo, [
            'payroll_run_id' => $run['id'],
            'employee_id' => $employeeId,
            'employee_name_snapshot' => $event['employee_name'],
            'line_type' => $lineType,
            'shift_id' => $event['id'],
            'location_id' => $event['location_id'],
            'location_name_snapshot' => $event['location_name'],
            'work_date' => $event['date'],
            'timezone' => $event['timezone'],
            'start_time_local' => $event['start_time'],
            'end_time_local' => $event['end_time'],
            'elapsed_hours' => $event['hours_elapsed'],
            'unpaid_break_minutes' => $event['unpaid_break_minutes'],
            'payable_hours' => $event['payable_hours'],
            'compensation_type' => $type,
            'gross_rate' => $event['effective_hourly_rate'],
            'gross_amount_estimate' => $amount,
            'review_status' => $reviewStatus,
            'review_reason' => $reviewReason,
            'details' => $details,
            'source_shift_updated_at_utc' => $event['source_shift_updated_at_utc'],
            'source_location_updated_at_utc' => $event['source_location_updated_at_utc'],
            'source_breaks_updated_at_utc' => $event['source_breaks_updated_at_utc'],
            'source_compensation_id' => $event['source_compensation_id'],
        ]);
        $lineCount++;
    }

    $employeesQuery = $pdo->prepare(
        'SELECT id, full_name, hired_on
         FROM employees
         WHERE organization_id = :organization_id AND is_active = 1
         ORDER BY full_name'
    );
    $employeesQuery->execute(['organization_id' => $user['organization_id']]);
    $periodCount = payroll_periods_per_year($run['frequency']);
    $periodDays = (int) (new DateTimeImmutable($period['period_start']))->diff(
        new DateTimeImmutable($period['period_end'])
    )->format('%a') + 1;
    foreach ($employeesQuery->fetchAll() as $employee) {
        $employeeId = (int) $employee['id'];
        $compensationQuery = $pdo->prepare(
            'SELECT id, compensation_type, gross_amount, standard_weekly_hours,
                    effective_from, effective_to
             FROM employee_compensation
             WHERE employee_id = :employee_id
               AND superseded_at_utc IS NULL
               AND effective_from <= :period_end
               AND (effective_to IS NULL OR effective_to >= :period_start)
             ORDER BY effective_from'
        );
        $compensationQuery->execute([
            'employee_id' => $employeeId,
            'period_start' => $period['period_start'],
            'period_end' => $period['period_end'],
        ]);
        $compensations = $compensationQuery->fetchAll();
        $annualRecords = array_values(array_filter(
            $compensations,
            static fn (array $record): bool => $record['compensation_type'] === 'annual_salary'
        ));
        if ($annualRecords === []) {
            continue;
        }
        foreach ($annualRecords as $compensation) {
            $activeStart = $compensation['effective_from'] > $period['period_start']
                ? $compensation['effective_from']
                : $period['period_start'];
            if ($employee['hired_on'] !== null && $employee['hired_on'] > $activeStart) {
                $activeStart = $employee['hired_on'];
            }
            $activeEnd = $compensation['effective_to'] === null ||
                    $compensation['effective_to'] > $period['period_end']
                ? $period['period_end']
                : $compensation['effective_to'];
            if ($activeEnd < $activeStart) {
                continue;
            }
            $activeDays = (int) (new DateTimeImmutable($activeStart))->diff(
                new DateTimeImmutable($activeEnd)
            )->format('%a') + 1;
            $periodAmount = round(
                (float) $compensation['gross_amount'] /
                    $periodCount *
                    min(1, $activeDays / $periodDays),
                2
            );
            $reason = 'Annual salary period allocation and statutory adjustments require review.';
            if (
                $compensation['effective_from'] > $period['period_start'] ||
                ($compensation['effective_to'] !== null &&
                    $compensation['effective_to'] < $period['period_end'])
            ) {
                $reason = 'Annual salary or employment changed during this period; verify proration.';
            }
            $totalGross += $periodAmount;
            $reviewRequired++;
            payroll_insert_line($pdo, [
                'payroll_run_id' => $run['id'],
                'employee_id' => $employeeId,
                'employee_name_snapshot' => $employee['full_name'],
                'line_type' => 'salary_base',
                'shift_id' => null,
                'location_id' => null,
                'location_name_snapshot' => null,
                'work_date' => $period['period_end'],
                'timezone' => null,
                'start_time_local' => null,
                'end_time_local' => null,
                'elapsed_hours' => null,
                'unpaid_break_minutes' => null,
                'payable_hours' => null,
                'compensation_type' => 'annual_salary',
                'gross_rate' => (float) $compensation['gross_amount'],
                'gross_amount_estimate' => $periodAmount,
                'review_status' => 'requires_review',
                'review_reason' => $reason,
                'details' => [
                    'annual_gross_amount' => (float) $compensation['gross_amount'],
                    'effective_from' => $compensation['effective_from'],
                    'effective_to' => $compensation['effective_to'],
                    'periods_per_year' => $periodCount,
                    'active_days' => $activeDays,
                    'period_days' => $periodDays,
                ],
                'source_shift_updated_at_utc' => null,
                'source_location_updated_at_utc' => null,
                'source_breaks_updated_at_utc' => null,
                'source_compensation_id' => (int) $compensation['id'],
            ]);
            $lineCount++;
        }
    }

    $update = $pdo->prepare(
        'UPDATE payroll_runs
         SET total_gross_estimate = :gross_total,
             review_required_count = :review_count
         WHERE id = :run_id'
    );
    $update->execute([
        'gross_total' => round($totalGross, 2),
        'review_count' => $reviewRequired,
        'run_id' => $run['id'],
    ]);
    return [
        'line_count' => $lineCount,
        'total_gross_estimate' => round($totalGross, 2),
        'review_required_count' => $reviewRequired,
    ];
}

function create_payroll_run(array $payload, array $user): array
{
    $onDate = valid_iso_date($payload['on_date'] ?? null, 'pay period date');
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $scheduleQuery = $pdo->prepare(
            'SELECT frequency, anchor_date, pay_day_offset_days
             FROM organization_pay_schedules
             WHERE organization_id = :organization_id
             FOR UPDATE'
        );
        $scheduleQuery->execute(['organization_id' => $user['organization_id']]);
        $scheduleRow = $scheduleQuery->fetch();
        if ($scheduleRow === false) {
            throw new ApiException(409, 'pay_schedule_missing', 'Configure a pay schedule first.');
        }
        $schedule = [
            'frequency' => $scheduleRow['frequency'],
            'anchor_date' => $scheduleRow['anchor_date'],
            'pay_day_offset_days' => (int) $scheduleRow['pay_day_offset_days'],
        ];
        $period = payroll_period_for_date($schedule, $onDate);
        $existing = $pdo->prepare(
            'SELECT id FROM payroll_runs
             WHERE organization_id = :organization_id
               AND period_start = :period_start AND period_end = :period_end
             FOR UPDATE'
        );
        $existing->execute([
            'organization_id' => $user['organization_id'],
            'period_start' => $period['period_start'],
            'period_end' => $period['period_end'],
        ]);
        if ($existing->fetchColumn() !== false) {
            throw new ApiException(
                409,
                'payroll_run_exists',
                'A payroll run already exists for this period. Open it or refresh its draft.'
            );
        }
        $insert = $pdo->prepare(
            'INSERT INTO payroll_runs (
                organization_id, frequency, period_start, period_end, pay_date,
                status, created_by_admin_user_id
             ) VALUES (
                :organization_id, :frequency, :period_start, :period_end, :pay_date,
                \'draft\', :admin_user_id
             )'
        );
        $insert->execute([
            'organization_id' => $user['organization_id'],
            'frequency' => $period['frequency'],
            'period_start' => $period['period_start'],
            'period_end' => $period['period_end'],
            'pay_date' => $period['pay_date'],
            'admin_user_id' => $user['id'],
        ]);
        $runId = (int) $pdo->lastInsertId();
        $run = [
            'id' => $runId,
            'frequency' => $period['frequency'],
            'period_start' => $period['period_start'],
            'period_end' => $period['period_end'],
            'pay_date' => $period['pay_date'],
        ];
        payroll_add_run_lines($pdo, $user, $run, $period);
        $event = $pdo->prepare(
            'INSERT INTO payroll_run_events (
                payroll_run_id, admin_user_id, event_type, reason
             ) VALUES (:run_id, :admin_user_id, \'created\', :reason)'
        );
        $event->execute([
            'run_id' => $runId,
            'admin_user_id' => $user['id'],
            'reason' => 'Draft created from the approved pay schedule.',
        ]);
        $pdo->commit();
    } catch (PDOException $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        if ($error->getCode() === '23000') {
            throw new ApiException(
                409,
                'payroll_run_exists',
                'A payroll run already exists for this period.'
            );
        }
        throw $error;
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    $run = load_payroll_run($runId, $user);
    return [
        'run' => payroll_run_payload($run),
        'lines' => list_payroll_run_lines($runId),
    ];
}

function refresh_payroll_run(int $runId, array $user): array
{
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $run = load_payroll_run($runId, $user, forUpdate: true);
        if ($run['status'] !== 'draft') {
            throw new ApiException(409, 'payroll_run_not_draft', 'Only a draft payroll run can be refreshed.');
        }
        $delete = $pdo->prepare('DELETE FROM payroll_run_lines WHERE payroll_run_id = :run_id');
        $delete->execute(['run_id' => $runId]);
        $period = [
            'frequency' => $run['frequency'],
            'period_start' => $run['period_start'],
            'period_end' => $run['period_end'],
            'pay_date' => $run['pay_date'],
        ];
        payroll_add_run_lines($pdo, $user, $run, $period);
        $event = $pdo->prepare(
            'INSERT INTO payroll_run_events (
                payroll_run_id, admin_user_id, event_type, reason
             ) VALUES (:run_id, :admin_user_id, \'refreshed\', :reason)'
        );
        $event->execute([
            'run_id' => $runId,
            'admin_user_id' => $user['id'],
            'reason' => 'Draft refreshed from current shift and compensation records.',
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    $run = load_payroll_run($runId, $user);
    return ['run' => payroll_run_payload($run), 'lines' => list_payroll_run_lines($runId)];
}

function payroll_salary_compensation_matches_snapshot(
    array $source,
    array $snapshot
): bool {
    return $source['superseded_at_utc'] === null &&
        (float) $source['gross_amount'] ===
            (float) ($snapshot['annual_gross_amount'] ?? -1) &&
        $source['effective_from'] === ($snapshot['effective_from'] ?? null) &&
        $source['effective_to'] === ($snapshot['effective_to'] ?? null);
}

function payroll_run_sources_are_current(array $run, array $lines): bool
{
    $pdo = database();
    foreach ($lines as $line) {
        if ($line['shift_id'] !== null) {
            $source = $pdo->prepare(
                'SELECT s.updated_at_utc,
                        l.updated_at_utc AS location_updated_at_utc
                 FROM shifts AS s
                 LEFT JOIN locations AS l ON l.id = s.location_id
                 WHERE s.id = :shift_id
                 FOR UPDATE'
            );
            $source->execute(['shift_id' => $line['shift_id']]);
            $sourceRow = $source->fetch();
            if (
                $sourceRow === false ||
                $sourceRow['updated_at_utc'] !== $line['source_shift_updated_at_utc'] ||
                $sourceRow['location_updated_at_utc'] !==
                    $line['source_location_updated_at_utc']
            ) {
                return false;
            }
            $breakSource = $pdo->prepare(
                'SELECT updated_at_utc
                 FROM shift_breaks WHERE shift_id = :shift_id
                 ORDER BY id FOR UPDATE'
            );
            $breakSource->execute(['shift_id' => $line['shift_id']]);
            $breaksUpdatedAt = null;
            foreach ($breakSource->fetchAll(PDO::FETCH_COLUMN) as $updatedAt) {
                if ($breaksUpdatedAt === null || $updatedAt > $breaksUpdatedAt) {
                    $breaksUpdatedAt = $updatedAt;
                }
            }
            if ($breaksUpdatedAt !== $line['source_breaks_updated_at_utc']) {
                return false;
            }
        }
        if ($line['source_compensation_id'] !== null) {
            if ($line['line_type'] === 'salary_base') {
                $compensation = $pdo->prepare(
                    'SELECT id, gross_amount, effective_from, effective_to,
                            superseded_at_utc
                     FROM employee_compensation
                     WHERE id = :id AND employee_id = :employee_id
                     FOR UPDATE'
                );
                $compensation->execute([
                    'id' => $line['source_compensation_id'],
                    'employee_id' => $line['employee_id'],
                ]);
                $sourceCompensation = $compensation->fetch();
                if (
                    $sourceCompensation === false ||
                    !payroll_salary_compensation_matches_snapshot(
                        $sourceCompensation,
                        $line['details']
                    )
                ) {
                    return false;
                }
            } else {
                $date = $line['work_date'] ?? $run['period_end'];
                $compensation = $pdo->prepare(
                    'SELECT id
                     FROM employee_compensation
                     WHERE employee_id = :employee_id
                       AND effective_from <= :effective_from_date
                       AND (effective_to IS NULL OR effective_to >= :effective_to_date)
                       AND superseded_at_utc IS NULL
                     ORDER BY effective_from DESC
                     LIMIT 1
                     FOR UPDATE'
                );
                $compensation->execute([
                    'employee_id' => $line['employee_id'],
                    'effective_from_date' => $date,
                    'effective_to_date' => $date,
                ]);
                $sourceCompensationId = $compensation->fetchColumn();
                if (
                    $sourceCompensationId === false ||
                    (int) $sourceCompensationId !==
                        (int) $line['source_compensation_id']
                ) {
                    return false;
                }
            }
        }
    }
    return true;
}

function approve_payroll_run(int $runId, array $payload, array $user): array
{
    $acceptReviewFlags = $payload['accept_review_flags'] ?? false;
    if (!is_bool($acceptReviewFlags)) {
        throw new ApiException(400, 'invalid_approval', 'The review acknowledgement must be true or false.');
    }
    $reason = $payload['reason'] ?? null;
    if ($reason !== null && (!is_string($reason) || strlen(trim($reason)) > 500)) {
        throw new ApiException(400, 'invalid_reason', 'The approval reason must be 500 characters or fewer.');
    }
    $reason = $reason === null ? null : trim($reason);
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $run = load_payroll_run($runId, $user, forUpdate: true);
        if ($run['status'] !== 'draft') {
            throw new ApiException(409, 'payroll_run_not_draft', 'Only a draft payroll run can be approved.');
        }
        $lines = list_payroll_run_lines($runId);
        foreach ($lines as $line) {
            if (
                $line['line_type'] !== 'attendance_detail' &&
                $line['gross_amount_estimate'] === null
            ) {
                throw new ApiException(
                    409,
                    'payroll_run_incomplete',
                    'Resolve missing time, break, or compensation data before approving this run.'
                );
            }
        }
        if ((int) $run['review_required_count'] > 0) {
            if (!$acceptReviewFlags || $reason === null || strlen($reason) < 5) {
                throw new ApiException(
                    409,
                    'payroll_review_ack_required',
                    'Acknowledge the review flags and provide a reason before approval.'
                );
            }
        }
        if (!payroll_run_sources_are_current($run, $lines)) {
            throw new ApiException(
                409,
                'payroll_sources_changed',
                'Shift, break, or compensation records changed. Refresh the draft before approval.'
            );
        }
        $update = $pdo->prepare(
            'UPDATE payroll_runs
             SET status = \'approved\',
                 approved_by_admin_user_id = :admin_user_id,
                 approved_at_utc = UTC_TIMESTAMP(6),
                 approval_note = :approval_note
             WHERE id = :run_id AND status = \'draft\''
        );
        $update->execute([
            'admin_user_id' => $user['id'],
            'approval_note' => $reason,
            'run_id' => $runId,
        ]);
        if ($update->rowCount() !== 1) {
            throw new ApiException(409, 'payroll_run_not_draft', 'Only a draft payroll run can be approved.');
        }
        $event = $pdo->prepare(
            'INSERT INTO payroll_run_events (
                payroll_run_id, admin_user_id, event_type, reason
             ) VALUES (:run_id, :admin_user_id, \'approved\', :reason)'
        );
        $event->execute([
            'run_id' => $runId,
            'admin_user_id' => $user['id'],
            'reason' => $reason,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['run' => payroll_run_payload(load_payroll_run($runId, $user))];
}

function lock_payroll_run(int $runId, array $payload, array $user): array
{
    $reason = $payload['reason'] ?? null;
    if ($reason !== null && (!is_string($reason) || strlen(trim($reason)) > 500)) {
        throw new ApiException(400, 'invalid_reason', 'The lock reason must be 500 characters or fewer.');
    }
    $reason = $reason === null ? null : trim($reason);
    $pdo = database();
    $pdo->beginTransaction();
    try {
        $run = load_payroll_run($runId, $user, forUpdate: true);
        if ($run['status'] !== 'approved') {
            throw new ApiException(409, 'payroll_run_not_approved', 'Approve the payroll run before locking it.');
        }
        $update = $pdo->prepare(
            'UPDATE payroll_runs
             SET status = \'locked\',
                 locked_by_admin_user_id = :admin_user_id,
                 locked_at_utc = UTC_TIMESTAMP(6)
             WHERE id = :run_id AND status = \'approved\''
        );
        $update->execute(['admin_user_id' => $user['id'], 'run_id' => $runId]);
        if ($update->rowCount() !== 1) {
            throw new ApiException(409, 'payroll_run_not_approved', 'Approve the payroll run before locking it.');
        }
        $event = $pdo->prepare(
            'INSERT INTO payroll_run_events (
                payroll_run_id, admin_user_id, event_type, reason
             ) VALUES (:run_id, :admin_user_id, \'locked\', :reason)'
        );
        $event->execute([
            'run_id' => $runId,
            'admin_user_id' => $user['id'],
            'reason' => $reason,
        ]);
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }
    return ['run' => payroll_run_payload(load_payroll_run($runId, $user))];
}

function payroll_run_csv(array $run, array $lines): string
{
    $rows = [];
    $headers = [
        'row_type',
        'period_start',
        'period_end',
        'pay_date',
        'employee_id',
        'employee_name',
        'line_type',
        'location',
        'work_date',
        'timezone',
        'start_time',
        'end_time',
        'elapsed_hours',
        'unpaid_break_minutes',
        'payable_hours',
        'compensation_type',
        'gross_rate',
        'gross_amount_estimate',
        'currency',
        'review_status',
        'review_reason',
        'breaks_json',
        'holiday_work_pay_json',
    ];
    $rows[] = $headers;
    $totals = [];
    foreach ($lines as $line) {
        $details = $line['details'] ?? [];
        $rows[] = [
            'shift_detail',
            $run['period_start'],
            $run['period_end'],
            $run['pay_date'],
            $line['employee_id'],
            $line['employee_name_snapshot'],
            $line['line_type'],
            $line['location_name_snapshot'],
            $line['work_date'],
            $line['timezone'],
            $line['start_time_local'],
            $line['end_time_local'],
            $line['elapsed_hours'],
            $line['unpaid_break_minutes'],
            $line['payable_hours'],
            $line['compensation_type'],
            $line['gross_rate'],
            $line['gross_amount_estimate'],
            $line['currency_code'],
            $line['review_status'],
            $line['review_reason'],
            json_encode($details['breaks'] ?? [], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR),
            json_encode($details['holiday_work_pay'] ?? null, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR),
        ];
        $employeeId = (int) $line['employee_id'];
        if (!isset($totals[$employeeId])) {
            $totals[$employeeId] = [
                'name' => $line['employee_name_snapshot'],
                'hours' => 0.0,
                'payable_hours' => 0.0,
                'gross' => 0.0,
            ];
        }
        $totals[$employeeId]['hours'] += (float) ($line['elapsed_hours'] ?? 0);
        $totals[$employeeId]['payable_hours'] += (float) ($line['payable_hours'] ?? 0);
        if (
            $line['gross_amount_estimate'] !== null &&
            $line['line_type'] !== 'attendance_detail'
        ) {
            $totals[$employeeId]['gross'] += (float) $line['gross_amount_estimate'];
        }
    }
    foreach ($totals as $employeeId => $total) {
        $rows[] = [
            'employee_total',
            $run['period_start'],
            $run['period_end'],
            $run['pay_date'],
            $employeeId,
            $total['name'],
            null,
            null,
            null,
            null,
            null,
            null,
            round($total['hours'], 2),
            null,
            round($total['payable_hours'], 2),
            null,
            null,
            round($total['gross'], 2),
            'CAD',
            null,
            null,
            null,
            null,
        ];
    }
    $rows[] = [
        'period_total',
        $run['period_start'],
        $run['period_end'],
        $run['pay_date'],
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        (float) $run['total_gross_estimate'],
        'CAD',
        null,
        null,
        null,
        null,
    ];

    $csvRows = [];
    foreach ($rows as $row) {
        $csvRows[] = implode(',', array_map('payroll_csv_cell', $row));
    }
    return "\xEF\xBB\xBF" . implode("\r\n", $csvRows) . "\r\n";
}

function payroll_csv_cell(mixed $value): string
{
    if ($value === null) {
        return '""';
    }
    $text = (string) $value;
    if (preg_match('/^[\t\r ]*[=+\-@]/', $text) === 1) {
        $text = "'" . $text;
    }
    return '"' . str_replace('"', '""', $text) . '"';
}
