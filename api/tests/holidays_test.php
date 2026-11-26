<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/holidays.php';

$ontario2026 = public_holidays_for_year('ON', 2026);
$ontarioDates = array_column($ontario2026, 'date', 'key');
if (count($ontario2026) !== 9 ||
    $ontarioDates['family_day'] !== '2026-02-16' ||
    $ontarioDates['good_friday'] !== '2026-04-03' ||
    $ontarioDates['victoria_day'] !== '2026-05-18' ||
    $ontarioDates['thanksgiving'] !== '2026-10-12') {
    throw new RuntimeException('Ontario 2026 general-holiday dates are incorrect.');
}

$britishColumbia2026 = public_holidays_for_year('BC', 2026);
if (count($britishColumbia2026) !== 11) {
    throw new RuntimeException('British Columbia should return 11 2026 statutory holidays.');
}

$quebecGoodFriday = public_holidays_for_year('QC', 2026, 'good_friday');
$quebecEasterMonday = public_holidays_for_year('QC', 2026, 'easter_monday');
if ($quebecGoodFriday[1]['date'] !== '2026-04-03' ||
    $quebecEasterMonday[1]['date'] !== '2026-04-06') {
    throw new RuntimeException('Quebec must use the employer-selected Easter holiday.');
}

$saskatchewan2026 = public_holidays_for_year('SK', 2026);
if (count($saskatchewan2026) !== 10) {
    throw new RuntimeException('Saskatchewan should return 10 general holidays.');
}

$holidayCounts = [
    'ON' => 9,
    'QC' => 8,
    'BC' => 11,
    'AB' => 9,
    'MB' => 9,
    'SK' => 10,
    'NS' => 6,
    'NB' => 8,
    'PE' => 8,
    'NL' => 6,
    'NT' => 11,
    'NU' => 11,
    'YT' => 11,
    'FE' => 10,
];
foreach ($holidayCounts as $jurisdiction => $expectedCount) {
    $holidays = public_holidays_for_year($jurisdiction, 2026);
    if (count($holidays) !== $expectedCount) {
        throw new RuntimeException("Unexpected 2026 statutory holiday count for {$jurisdiction}.");
    }
    foreach ($holidays as $holiday) {
        if (
            preg_match('/^2026-\d{2}-\d{2}$/', $holiday['date']) !== 1 ||
            $holiday['jurisdiction'] !== $jurisdiction ||
            $holiday['source_url'] === ''
        ) {
            throw new RuntimeException("Invalid holiday record for {$jurisdiction}.");
        }
    }
}

$history = [[
    'period_start' => '2026-03-02',
    'period_end' => '2026-03-29',
    'regular_wages' => 4000.0,
    'vacation_pay' => 160.0,
    'paid_days' => 20.0,
]];
$ontarioPay = holiday_pay_history_estimate('ON', '2026-04-03', $history);
if ($ontarioPay['amount'] !== 208.0 || !$ontarioPay['history_complete']) {
    throw new RuntimeException('Ontario holiday-pay estimate must include vacation pay and use four workweeks / 20.');
}

$hourlyCompensation = [
    'compensation_type' => 'hourly',
    'gross_amount' => 20.0,
    'standard_weekly_hours' => 40.0,
    'holiday_work_option' => 'cash_premium',
    'holiday_option_agreed' => true,
];
$ontarioWorked = holiday_work_compensation_estimate(
    'ON',
    $hourlyCompensation,
    8.0,
    $ontarioPay,
    true
);
if ($ontarioWorked['additional_gross_estimate'] !== 288.0 ||
    $ontarioWorked['total_gross_for_shift_estimate'] !== 448.0) {
    throw new RuntimeException('Ontario holiday-work estimate must combine statutory pay and the premium top-up.');
}

$bcWorked = holiday_work_compensation_estimate(
    'BC',
    $hourlyCompensation,
    13.0,
    ['amount' => 100.0, 'history_complete' => true],
    true
);
if ($bcWorked['additional_work_premium_estimate'] !== 140.0) {
    throw new RuntimeException('BC holiday premium must change to double time after 12 hours.');
}

$incomplete = holiday_pay_history_estimate('ON', '2026-04-03', []);
if ($incomplete['history_complete'] || !$incomplete['review_required']) {
    throw new RuntimeException('Missing payroll-history data must be flagged for review.');
}

fwrite(STDOUT, "Canadian holiday calendar and calculation tests passed.\n");
