<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/scheduling.php';
require dirname(__DIR__) . '/src/schedule_admin.php';
require dirname(__DIR__) . '/src/payroll.php';

$weekly = validate_organization_pay_schedule([
    'frequency' => 'weekly',
    'anchor_date' => '2026-01-05',
    'pay_day_offset_days' => 5,
    'reason' => 'Initial weekly schedule',
]);
$weeklyPeriod = payroll_period_for_date($weekly, '2026-01-18');
if (
    $weeklyPeriod['period_start'] !== '2026-01-12' ||
    $weeklyPeriod['period_end'] !== '2026-01-18' ||
    $weeklyPeriod['pay_date'] !== '2026-01-23'
) {
    throw new RuntimeException('Weekly periods must follow their anchor and payday offset.');
}

$biweekly = validate_organization_pay_schedule([
    'frequency' => 'biweekly',
    'anchor_date' => '2026-01-05',
    'reason' => 'Set two week schedule',
]);
$biweeklyPeriod = payroll_period_for_date($biweekly, '2026-01-19');
if (
    $biweeklyPeriod['period_start'] !== '2026-01-19' ||
    $biweeklyPeriod['period_end'] !== '2026-02-01'
) {
    throw new RuntimeException('Biweekly periods must span fourteen anchored days.');
}

$semimonthly = validate_organization_pay_schedule([
    'frequency' => 'semimonthly',
    'pay_day_offset_days' => 0,
    'reason' => 'Set semi monthly periods',
]);
$firstHalf = payroll_period_for_date($semimonthly, '2026-02-15');
$secondHalf = payroll_period_for_date($semimonthly, '2026-02-16');
if (
    $firstHalf['period_start'] !== '2026-02-01' ||
    $firstHalf['period_end'] !== '2026-02-15' ||
    $secondHalf['period_start'] !== '2026-02-16' ||
    $secondHalf['period_end'] !== '2026-02-28'
) {
    throw new RuntimeException('Semimonthly periods must split on the 1st/15th boundary.');
}

$monthly = validate_organization_pay_schedule([
    'frequency' => 'monthly',
    'reason' => 'Set monthly periods',
]);
$february = payroll_period_for_date($monthly, '2028-02-29');
if (
    $february['period_start'] !== '2028-02-01' ||
    $february['period_end'] !== '2028-02-29'
) {
    throw new RuntimeException('Monthly periods must honor leap-year month lengths.');
}

$salarySource = [
    'gross_amount' => '62400.00',
    'effective_from' => '2025-01-01',
    'effective_to' => null,
    'superseded_at_utc' => null,
];
$salarySnapshot = [
    'annual_gross_amount' => 62400.0,
    'effective_from' => '2025-01-01',
    'effective_to' => null,
];
if (!payroll_salary_compensation_matches_snapshot($salarySource, $salarySnapshot)) {
    throw new RuntimeException('Unchanged annual compensation must match its payroll snapshot.');
}
$salarySource['effective_to'] = '2026-01-31';
if (payroll_salary_compensation_matches_snapshot($salarySource, $salarySnapshot)) {
    throw new RuntimeException('A changed annual compensation range must stale the payroll snapshot.');
}

if (payroll_csv_cell('=HYPERLINK("https://example.test")') !== '"\'=HYPERLINK(""https://example.test"")"') {
    throw new RuntimeException('CSV formula-like values must be escaped for spreadsheet import.');
}

fwrite(STDOUT, "Payroll validation tests passed.\n");
