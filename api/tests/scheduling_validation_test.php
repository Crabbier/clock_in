<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/clock.php';
require dirname(__DIR__) . '/src/scheduling.php';
require dirname(__DIR__) . '/src/schedule_admin.php';

if (valid_iso_date('2026-11-18', 'schedule') !== '2026-11-18') {
    throw new RuntimeException('Valid schedule dates should be preserved.');
}

$invalidDateRejected = false;
try {
    valid_iso_date('2026-02-31', 'schedule');
} catch (ApiException $error) {
    $invalidDateRejected = $error->errorCode === 'invalid_date';
}
if (!$invalidDateRejected) {
    throw new RuntimeException('Invalid schedule dates must be rejected.');
}

if (valid_local_time('09:00', 'start') !== '09:00:00') {
    throw new RuntimeException('Schedule times should be stored in MySQL TIME format.');
}

$invalidTimeRejected = false;
try {
    valid_local_time('24:00', 'end');
} catch (ApiException $error) {
    $invalidTimeRejected = $error->errorCode === 'invalid_time';
}
if (!$invalidTimeRejected) {
    throw new RuntimeException('Invalid schedule times must be rejected.');
}

if (calendar_scheduled_hours('09:00', '17:00', 30) !== 7.5) {
    throw new RuntimeException('Scheduled daily hours must subtract unpaid breaks.');
}

$dayOffMap = [12 => ['2026-12-24' => [4 => true]]];
if (
    !calendar_employee_day_off($dayOffMap, 12, '2026-12-24', 4) ||
    calendar_employee_day_off($dayOffMap, 12, '2026-12-24', 8)
) {
    throw new RuntimeException('A day-off exception must apply globally or only to its location.');
}
$globalDayOffMap = [12 => ['2026-12-24' => [0 => true]]];
if (!calendar_employee_day_off($globalDayOffMap, 12, '2026-12-24', 8)) {
    throw new RuntimeException('A company-wide employee day off must cover every location.');
}

$segments = calendar_actual_shift_segments(
    [
        'id' => 99,
        'clocked_in_at_utc' => '2026-03-08 04:30:00',
        'clocked_out_at_utc' => '2026-03-08 07:30:00',
    ],
    ['timezone' => 'America/Toronto'],
    '2026-03-07',
    '2026-03-08'
);
if (
    count($segments) !== 2 ||
    $segments[0]['date'] !== '2026-03-07' ||
    $segments[0]['hours'] !== 0.5 ||
    $segments[1]['date'] !== '2026-03-08' ||
    $segments[1]['hours'] !== 2.5
) {
    throw new RuntimeException('Overnight hours must be split by local date across daylight saving time.');
}

$breakSummary = calendar_breaks_in_segment(
    [
        [
            'id' => 1,
            'started_at_utc' => '2026-12-01 10:00:00',
            'ended_at_utc' => '2026-12-01 10:15:00',
            'payment_classification' => 'unpaid',
            'classification_note' => null,
        ],
        [
            'id' => 2,
            'started_at_utc' => '2026-12-01 12:00:00',
            'ended_at_utc' => '2026-12-01 12:30:00',
            'payment_classification' => 'paid',
            'classification_note' => null,
        ],
        [
            'id' => 3,
            'started_at_utc' => '2026-12-01 14:00:00',
            'ended_at_utc' => '2026-12-01 14:10:00',
            'payment_classification' => 'unclassified',
            'classification_note' => null,
        ],
    ],
    (new DateTimeImmutable('2026-12-01 09:00:00', new DateTimeZone('UTC')))->getTimestamp(),
    (new DateTimeImmutable('2026-12-01 17:00:00', new DateTimeZone('UTC')))->getTimestamp(),
    new DateTimeZone('UTC')
);
if (
    $breakSummary['unpaid_minutes'] !== 15.0 ||
    $breakSummary['unclassified_break_count'] !== 1 ||
    count($breakSummary['breaks']) !== 3
) {
    throw new RuntimeException('Only classified unpaid breaks may reduce payable hours.');
}

$testShift = [
    'clocked_in_at_utc' => '2026-12-01 09:00:00',
    'clocked_out_at_utc' => '2026-12-01 17:00:00',
];
validate_admin_break_interval(
    $testShift,
    '2026-12-01 12:00:00',
    '2026-12-01 12:30:00'
);
$invalidBreakRejected = false;
try {
    validate_admin_break_interval(
        $testShift,
        '2026-12-01 08:00:00',
        '2026-12-01 08:30:00'
    );
} catch (ApiException $error) {
    $invalidBreakRejected = $error->errorCode === 'invalid_break_interval';
}
if (!$invalidBreakRejected) {
    throw new RuntimeException('Admin break corrections must remain inside shift boundaries.');
}
if (validate_break_classification('unpaid') !== 'unpaid') {
    throw new RuntimeException('Paid/unpaid break classifications must be preserved.');
}
$grossEstimate = calendar_gross_estimate(
    ['compensation_type' => 'hourly', 'hourly_equivalent' => 20.0],
    7.5,
    'worked',
    true,
    0
);
if (
    $grossEstimate['amount'] !== 150.0 ||
    $grossEstimate['status'] !== 'estimated'
) {
    throw new RuntimeException('Hourly gross estimates must use payable hours and the effective rate.');
}
$unclassifiedGross = calendar_gross_estimate(
    ['compensation_type' => 'hourly', 'hourly_equivalent' => 20.0],
    null,
    'worked',
    true,
    1
);
if ($unclassifiedGross['amount'] !== null) {
    throw new RuntimeException('Unclassified break time must block a gross estimate.');
}
$salaryCost = calendar_gross_estimate(
    ['compensation_type' => 'annual_salary', 'hourly_equivalent' => 30.0],
    8.0,
    'worked',
    true,
    0
);
if (
    $salaryCost['amount'] !== 240.0 ||
    $salaryCost['scope'] !== 'hourly_equivalent_labor_cost' ||
    $salaryCost['status'] !== 'requires_review'
) {
    throw new RuntimeException('Annual salary must be shown as a flagged hourly-equivalent cost estimate.');
}

$shiftSummary = admin_shift_summary_payload(
    [
        'id' => 99,
        'location_timezone' => 'America/Toronto',
        'clocked_in_at_utc' => '2026-03-08 04:30:00',
        'clocked_out_at_utc' => '2026-03-08 07:30:00',
        'break_tracking_complete' => true,
    ],
    [
        [
            'id' => 99,
            'type' => 'actual',
            'date' => '2026-03-07',
            'start_time' => '23:30',
            'end_time' => '00:00',
            'hours' => 0.5,
            'payable_hours' => 0.5,
            'unpaid_break_minutes' => 0,
            'unclassified_break_count' => 0,
            'gross_estimate_amount' => 10.0,
            'gross_estimate_status' => 'estimated',
            'effective_hourly_rate' => 20.0,
            'breaks' => [],
        ],
        [
            'id' => 99,
            'type' => 'actual',
            'date' => '2026-03-08',
            'start_time' => '00:00',
            'end_time' => '03:30',
            'hours' => 2.5,
            'payable_hours' => 2.5,
            'unpaid_break_minutes' => 0,
            'unclassified_break_count' => 0,
            'gross_estimate_amount' => 50.0,
            'gross_estimate_status' => 'estimated',
            'effective_hourly_rate' => 20.0,
            'breaks' => [],
            'holiday_name' => 'Holiday',
            'holiday_work_pay' => [
                'review_required' => true,
                'statutory_holiday_pay_estimate' => null,
            ],
        ],
    ],
    true
);
if (
    $shiftSummary['elapsed_hours'] !== 3.0 ||
    $shiftSummary['payable_hours'] !== 3.0 ||
    $shiftSummary['gross_estimate_amount'] !== 60.0 ||
    $shiftSummary['gross_estimate_status'] !== 'estimated' ||
    count($shiftSummary['segments']) !== 2
) {
    throw new RuntimeException('Shift summaries must aggregate local-day hours and gross estimates.');
}
$missingShiftPay = admin_shift_summary_payload(
    [
        'id' => 100,
        'location_timezone' => 'UTC',
        'clocked_in_at_utc' => '2026-12-01 09:00:00',
        'clocked_out_at_utc' => '2026-12-01 17:00:00',
        'break_tracking_complete' => false,
    ],
    [[
        'type' => 'actual',
        'date' => '2026-12-01',
        'hours' => 8.0,
        'payable_hours' => null,
        'gross_estimate_amount' => null,
        'gross_estimate_status' => 'requires_review',
        'gross_estimate_reason' => 'The break record has not been confirmed.',
        'breaks' => [],
    ]],
    true
);
if (
    $missingShiftPay['payable_hours'] !== null ||
    $missingShiftPay['gross_estimate_amount'] !== null ||
    $missingShiftPay['gross_estimate_status'] !== 'requires_review' ||
    $missingShiftPay['gross_estimate_reasons'] === []
) {
    throw new RuntimeException('Incomplete shift data must not produce an estimated gross amount.');
}
$managerShiftSummary = admin_shift_summary_payload(
    [
        'id' => 101,
        'location_timezone' => 'UTC',
        'clocked_in_at_utc' => '2026-12-01 09:00:00',
        'clocked_out_at_utc' => '2026-12-01 17:00:00',
        'break_tracking_complete' => true,
    ],
    [[
        'type' => 'actual',
        'date' => '2026-12-01',
        'hours' => 8.0,
        'payable_hours' => 8.0,
        'gross_estimate_amount' => null,
        'gross_estimate_status' => 'not_available',
        'breaks' => [],
    ]],
    false
);
if (
    $managerShiftSummary['gross_estimate_amount'] !== null ||
    $managerShiftSummary['gross_estimate_status'] !== 'not_available'
) {
    throw new RuntimeException('Shift summaries must not expose compensation to users without pay access.');
}

$duplicateEmployeesRejected = false;
try {
    validate_calendar_employee_ids([4, 4]);
} catch (ApiException $error) {
    $duplicateEmployeesRejected = $error->errorCode === 'invalid_employees';
}
if (!$duplicateEmployeesRejected) {
    throw new RuntimeException('Bulk schedule changes must reject duplicate employee ids.');
}

fwrite(STDOUT, "Employee scheduling validation tests passed.\n");
