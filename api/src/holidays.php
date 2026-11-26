<?php

declare(strict_types=1);

const HOLIDAY_RULE_VERSION = 'ca-general-standards-2026-01';

function holiday_fixed_date(int $year, int $month, int $day): string
{
    return sprintf('%04d-%02d-%02d', $year, $month, $day);
}

function holiday_nth_weekday(int $year, int $month, int $weekday, int $occurrence): string
{
    $date = new DateTimeImmutable(sprintf('%04d-%02d-01', $year, $month));
    $offset = ($weekday - (int) $date->format('N') + 7) % 7;
    $day = 1 + $offset + (($occurrence - 1) * 7);
    return holiday_fixed_date($year, $month, $day);
}

function holiday_last_weekday(int $year, int $month, int $weekday): string
{
    $date = new DateTimeImmutable(sprintf('%04d-%02d-01', $year, $month));
    $date = $date->modify('last day of this month');
    $offset = ((int) $date->format('N') - $weekday + 7) % 7;
    return $date->modify("-{$offset} days")->format('Y-m-d');
}

function holiday_nearest_weekday(int $year, int $month, int $day, int $weekday): string
{
    $target = new DateTimeImmutable(sprintf('%04d-%02d-%02d', $year, $month, $day));
    $before = $target;
    while ((int) $before->format('N') !== $weekday) {
        $before = $before->modify('-1 day');
    }
    $after = $target;
    while ((int) $after->format('N') !== $weekday) {
        $after = $after->modify('+1 day');
    }
    $beforeDistance = (int) $before->diff($target)->format('%a');
    $afterDistance = (int) $target->diff($after)->format('%a');
    return ($beforeDistance <= $afterDistance ? $before : $after)->format('Y-m-d');
}

function holiday_easter_sunday(int $year): string
{
    $a = $year % 19;
    $b = intdiv($year, 100);
    $c = $year % 100;
    $d = intdiv($b, 4);
    $e = $b % 4;
    $f = intdiv($b + 8, 25);
    $g = intdiv($b - $f + 1, 3);
    $h = (19 * $a + $b - $d - $g + 15) % 30;
    $i = intdiv($c, 4);
    $k = $c % 4;
    $l = (32 + (2 * $e) + (2 * $i) - $h - $k) % 7;
    $m = intdiv($a + (11 * $h) + (22 * $l), 451);
    $month = intdiv($h + $l - (7 * $m) + 114, 31);
    $day = (($h + $l - (7 * $m) + 114) % 31) + 1;
    return holiday_fixed_date($year, $month, $day);
}

function holiday_add_days(string $date, int $days): string
{
    return (new DateTimeImmutable($date))
        ->modify(($days >= 0 ? '+' : '') . $days . ' days')
        ->format('Y-m-d');
}

function holiday_easter_related(int $year, int $offset): string
{
    return holiday_add_days(holiday_easter_sunday($year), $offset);
}

function holiday_name(string $key): string
{
    $names = [
        'new_year' => "New Year's Day",
        'family_day' => 'Family Day',
        'good_friday' => 'Good Friday',
        'easter_monday' => 'Easter Monday',
        'victoria_day' => 'Victoria Day',
        'patriots_day' => 'National Patriots’ Day',
        'canada_day' => 'Canada Day',
        'st_jean_baptiste' => 'Saint-Jean-Baptiste Day',
        'new_brunswick_day' => 'New Brunswick Day',
        'sovereign_birthday' => 'Sovereign’s Birthday',
        'islander_day' => 'Islander Day',
        'saskatchewan_day' => 'Saskatchewan Day',
        'discovery_day' => 'Discovery Day',
        'bc_day' => 'B.C. Day',
        'civic_holiday' => 'Civic Holiday',
        'heritage_day' => 'Nova Scotia Heritage Day',
        'memorial_day_nl' => 'Memorial Day',
        'orangemens_day' => 'Orangemen’s Day',
        'national_indigenous_peoples_day' => 'National Indigenous Peoples Day',
        'nunavut_day' => 'Nunavut Day',
        'labour_day' => 'Labour Day',
        'truth_reconciliation' => 'National Day for Truth and Reconciliation',
        'thanksgiving' => 'Thanksgiving Day',
        'remembrance_day' => 'Remembrance Day',
        'christmas' => 'Christmas Day',
        'boxing_day' => 'Boxing Day',
    ];

    return $names[$key] ?? $key;
}

function holiday_jurisdiction_sources(): array
{
    return [
        'ON' => 'https://www.ontario.ca/document/your-guide-employment-standards-act-0/public-holidays',
        'QC' => 'https://www.cnesst.gouv.qc.ca/en/working-conditions/leave/statutory-holidays',
        'BC' => 'https://www2.gov.bc.ca/gov/content/employment-business/employment-standards-advice/employment-standards/statutory-holidays',
        'AB' => 'https://www.alberta.ca/alberta-general-holidays',
        'MB' => 'https://www.gov.mb.ca/labour/standards/print,doc,gen-holidays-after-april-30-07,factsheet.html',
        'SK' => 'https://www.saskatchewan.ca/business/employment-standards/public-statutory-holidays/list-of-saskatchewan-public-holidays',
        'NS' => 'https://novascotia.ca/lae/employmentrights/holidaypay.asp',
        'NB' => 'https://www.gnb.ca/en/topic/jobs-workplaces/labour-market-workforce/employment-standards/holiday-vacation.html',
        'PE' => 'https://www.princeedwardisland.ca/en/information/workforce-and-advanced-learning/paid-holidays',
        'NL' => 'https://www.gov.nl.ca/gs/files/Your-Rights-At-Work.pdf',
        'NT' => 'https://www.ece.gov.nt.ca/sites/ece/files/resources/2025-09_-employment_standards_fact_sheet.pdf',
        'NU' => 'https://www.gov.nu.ca/sites/default/files/policies-legislations/2025-11/Labour_Standards_Act__2022_.pdf',
        'YT' => 'https://yukon.ca/en/doing-business/employer-responsibilities/find-yukon-statutory-holiday',
        'FE' => 'https://www.canada.ca/en/services/jobs/workplace/federal-labour-standards/vacations-holidays.html',
    ];
}

function public_holidays_for_year(
    string $jurisdiction,
    int $year,
    string $quebecEasterChoice = 'good_friday'
): array {
    if ($year < 2020 || $year > 2100) {
        throw new InvalidArgumentException('Holiday year must be between 2020 and 2100.');
    }

    $easterChoice = $quebecEasterChoice === 'easter_monday'
        ? 'easter_monday'
        : 'good_friday';
    $victoriaDay = holiday_nth_weekday($year, 5, 1, 3);
    if ((int) substr($victoriaDay, -2) >= 25) {
        $victoriaDay = holiday_add_days($victoriaDay, -7);
    }
    $patriotsDay = holiday_add_days(
        holiday_nth_weekday($year, 5, 1, 4),
        -7
    );
    $labourDay = holiday_nth_weekday($year, 9, 1, 1);
    $thanksgiving = holiday_nth_weekday($year, 10, 1, 2);
    $familyDay = holiday_nth_weekday($year, 2, 1, 3);
    $goodFriday = holiday_easter_related($year, -2);
    $easterMonday = holiday_easter_related($year, 1);

    $holidayDates = match ($jurisdiction) {
        'ON' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'family_day' => $familyDay,
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'labour_day' => $labourDay,
            'thanksgiving' => $thanksgiving,
            'christmas' => holiday_fixed_date($year, 12, 25),
            'boxing_day' => holiday_fixed_date($year, 12, 26),
        ],
        'QC' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            $easterChoice => $easterChoice === 'easter_monday' ? $easterMonday : $goodFriday,
            'patriots_day' => $patriotsDay,
            'st_jean_baptiste' => holiday_fixed_date($year, 6, 24),
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'labour_day' => $labourDay,
            'thanksgiving' => $thanksgiving,
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'BC' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'family_day' => $familyDay,
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'bc_day' => holiday_nth_weekday($year, 8, 1, 1),
            'labour_day' => $labourDay,
            'truth_reconciliation' => holiday_fixed_date($year, 9, 30),
            'thanksgiving' => $thanksgiving,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'AB' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'family_day' => $familyDay,
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'labour_day' => $labourDay,
            'thanksgiving' => $thanksgiving,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'MB' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'family_day' => holiday_nth_weekday($year, 2, 1, 3),
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'labour_day' => $labourDay,
            'truth_reconciliation' => holiday_fixed_date($year, 9, 30),
            'thanksgiving' => $thanksgiving,
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'SK' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'family_day' => $familyDay,
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'saskatchewan_day' => holiday_nth_weekday($year, 8, 1, 1),
            'labour_day' => $labourDay,
            'thanksgiving' => $thanksgiving,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'NS' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'heritage_day' => holiday_nth_weekday($year, 2, 1, 3),
            'good_friday' => $goodFriday,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'labour_day' => $labourDay,
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'NB' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'family_day' => $familyDay,
            'good_friday' => $goodFriday,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'new_brunswick_day' => holiday_nth_weekday($year, 8, 1, 1),
            'labour_day' => $labourDay,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'PE' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'islander_day' => holiday_nth_weekday($year, 2, 1, 3),
            'good_friday' => $goodFriday,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'labour_day' => $labourDay,
            'truth_reconciliation' => holiday_fixed_date($year, 9, 30),
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'NL' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'good_friday' => $goodFriday,
            'memorial_day_nl' => holiday_fixed_date($year, 7, 1),
            'orangemens_day' => holiday_nearest_weekday($year, 7, 12, 1),
            'labour_day' => $labourDay,
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'NT' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'national_indigenous_peoples_day' => holiday_fixed_date($year, 6, 21),
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'civic_holiday' => holiday_nth_weekday($year, 8, 1, 1),
            'labour_day' => $labourDay,
            'truth_reconciliation' => holiday_fixed_date($year, 9, 30),
            'thanksgiving' => $thanksgiving,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'NU' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'good_friday' => $goodFriday,
            'sovereign_birthday' => $victoriaDay,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'nunavut_day' => holiday_fixed_date($year, 7, 9),
            'civic_holiday' => holiday_nth_weekday($year, 8, 1, 1),
            'labour_day' => $labourDay,
            'truth_reconciliation' => holiday_fixed_date($year, 9, 30),
            'thanksgiving' => $thanksgiving,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'YT' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'national_indigenous_peoples_day' => holiday_fixed_date($year, 6, 21),
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'discovery_day' => holiday_nth_weekday($year, 8, 1, 3),
            'labour_day' => $labourDay,
            'truth_reconciliation' => holiday_fixed_date($year, 9, 30),
            'thanksgiving' => $thanksgiving,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
        ],
        'FE' => [
            'new_year' => holiday_fixed_date($year, 1, 1),
            'good_friday' => $goodFriday,
            'victoria_day' => $victoriaDay,
            'canada_day' => holiday_fixed_date($year, 7, 1),
            'truth_reconciliation' => holiday_fixed_date($year, 9, 30),
            'labour_day' => $labourDay,
            'thanksgiving' => $thanksgiving,
            'remembrance_day' => holiday_fixed_date($year, 11, 11),
            'christmas' => holiday_fixed_date($year, 12, 25),
            'boxing_day' => holiday_fixed_date($year, 12, 26),
        ],
        default => throw new InvalidArgumentException('Unsupported employment jurisdiction.'),
    };

    $sources = holiday_jurisdiction_sources();
    $isProvisional = in_array($jurisdiction, ['NL', 'NT', 'NU', 'YT'], true);
    $holidays = [];
    foreach ($holidayDates as $key => $date) {
        $holidays[] = [
            'date' => $date,
            'key' => $key,
            'name' => holiday_name($key),
            'jurisdiction' => $jurisdiction,
            'rule_version' => HOLIDAY_RULE_VERSION,
            'source_url' => $sources[$jurisdiction],
            'requires_review' => $isProvisional,
        ];
    }

    usort($holidays, static fn (array $a, array $b): int => strcmp($a['date'], $b['date']));
    return $holidays;
}

function holiday_rule(string $jurisdiction): array
{
    $rules = [
        'ON' => [
            'holiday_pay_method' => 'four_work_weeks_divided_by_20',
            'lookback_days' => 28,
            'work_multiplier' => 1.5,
            'eligibility' => 'last_and_first_scheduled_shift',
            'review' => true,
        ],
        'QC' => [
            'holiday_pay_method' => 'four_work_weeks_divided_by_20',
            'lookback_days' => 28,
            'work_multiplier' => 1.0,
            'eligibility' => 'general_standards_and_june_24_special_rules',
            'review' => true,
        ],
        'BC' => [
            'holiday_pay_method' => 'thirty_days_wages_divided_by_paid_days',
            'lookback_days' => 30,
            'work_multiplier' => 1.5,
            'premium_double_after_hours' => 12,
            'eligibility' => 'thirty_days_employed_and_15_of_30_days',
            'review' => true,
        ],
        'AB' => [
            'holiday_pay_method' => 'scheduled_average_day_or_regular_day_formula',
            'lookback_days' => 28,
            'work_multiplier' => 1.5,
            'eligibility' => 'thirty_workdays_and_schedule_attendance',
            'review' => true,
        ],
        'MB' => [
            'holiday_pay_method' => 'four_weeks_wages_percent',
            'lookback_days' => 28,
            'holiday_pay_percent' => 5.0,
            'work_multiplier' => 1.5,
            'eligibility' => 'last_and_first_scheduled_shift',
            'review' => true,
        ],
        'SK' => [
            'holiday_pay_method' => 'four_weeks_wages_percent',
            'lookback_days' => 28,
            'holiday_pay_percent' => 5.0,
            'work_multiplier' => 1.5,
            'eligibility' => 'statutory_saskatchewan_rules',
            'review' => true,
        ],
        'NS' => [
            'holiday_pay_method' => 'thirty_day_average_day',
            'lookback_days' => 30,
            'work_multiplier' => 1.5,
            'eligibility' => '15_of_30_and_last_first_scheduled_shift',
            'review' => true,
        ],
        'NB' => [
            'holiday_pay_method' => 'thirty_day_average_day',
            'lookback_days' => 30,
            'work_multiplier' => 1.5,
            'eligibility' => 'ninety_days_and_last_first_scheduled_shift',
            'review' => true,
        ],
        'PE' => [
            'holiday_pay_method' => 'four_weeks_wages_percent',
            'lookback_days' => 28,
            'holiday_pay_percent' => 5.0,
            'work_multiplier' => 1.5,
            'eligibility' => 'last_and_first_scheduled_shift',
            'review' => true,
        ],
        'NL' => [
            'holiday_pay_method' => 'thirty_day_average_day',
            'lookback_days' => 30,
            'work_multiplier' => 2.0,
            'eligibility' => 'thirty_days_and_last_first_scheduled_shift',
            'review' => true,
        ],
        'NT' => [
            'holiday_pay_method' => 'average_day',
            'lookback_days' => 28,
            'work_multiplier' => 1.5,
            'eligibility' => 'territorial_attendance_and_service_rules',
            'review' => true,
        ],
        'NU' => [
            'holiday_pay_method' => 'average_day',
            'lookback_days' => 28,
            'work_multiplier' => 1.5,
            'eligibility' => 'territorial_rules',
            'review' => true,
        ],
        'YT' => [
            'holiday_pay_method' => 'two_weeks_wages_percent',
            'lookback_days' => 14,
            'holiday_pay_percent' => 10.0,
            'work_multiplier' => 1.5,
            'eligibility' => 'thirty_days_and_last_first_scheduled_shift',
            'review' => true,
        ],
        'FE' => [
            'holiday_pay_method' => 'four_work_weeks_divided_by_20',
            'lookback_days' => 28,
            'work_multiplier' => 1.5,
            'eligibility' => 'federal_general_holiday_rules',
            'review' => true,
        ],
    ];

    if (!isset($rules[$jurisdiction])) {
        throw new InvalidArgumentException('Unsupported employment jurisdiction.');
    }
    return array_merge([
        'jurisdiction' => $jurisdiction,
        'rule_version' => HOLIDAY_RULE_VERSION,
        'source_url' => holiday_jurisdiction_sources()[$jurisdiction],
    ], $rules[$jurisdiction]);
}

function holiday_pay_history_estimate(
    string $jurisdiction,
    string $holidayDate,
    array $payHistory
): array {
    $rule = holiday_rule($jurisdiction);
    $holiday = new DateTimeImmutable($holidayDate);
    if (in_array($rule['holiday_pay_method'], [
        'four_work_weeks_divided_by_20',
        'four_weeks_wages_percent',
    ], true)) {
        $windowEnd = $holiday->modify('monday this week')->modify('-1 day');
        if ($windowEnd >= $holiday) {
            $windowEnd = $holiday->modify('last monday')->modify('-1 day');
        }
        $windowStart = $windowEnd->modify('-27 days');
    } elseif ($rule['lookback_days'] === 28) {
        $windowEnd = $holiday->modify('-1 day');
        $windowStart = $windowEnd->modify('-27 days');
    } else {
        $windowEnd = $holiday->modify('-1 day');
        $windowStart = $windowEnd->modify('-' . ($rule['lookback_days'] - 1) . ' days');
    }

    $regularWages = 0.0;
    $vacationPay = 0.0;
    $paidDays = 0.0;
    $coveredDays = 0;
    $partialPeriodUsed = false;
    foreach ($payHistory as $record) {
        $periodStart = new DateTimeImmutable($record['period_start']);
        $periodEnd = new DateTimeImmutable($record['period_end']);
        $overlapStart = $periodStart > $windowStart ? $periodStart : $windowStart;
        $overlapEnd = $periodEnd < $windowEnd ? $periodEnd : $windowEnd;
        if ($overlapEnd < $overlapStart) {
            continue;
        }
        $periodDays = (int) $periodStart->diff($periodEnd)->format('%a') + 1;
        $overlapDays = (int) $overlapStart->diff($overlapEnd)->format('%a') + 1;
        $fraction = $overlapDays / $periodDays;
        $regularWages += (float) $record['regular_wages'] * $fraction;
        $vacationPay += (float) $record['vacation_pay'] * $fraction;
        $paidDays += (float) $record['paid_days'] * $fraction;
        $coveredDays += $overlapDays;
        if ($overlapDays !== $periodDays) {
            $partialPeriodUsed = true;
        }
    }

    $totalWindowDays = (int) $windowStart->diff($windowEnd)->format('%a') + 1;
    $completeHistory = $coveredDays >= $totalWindowDays && !$partialPeriodUsed;
    $method = $rule['holiday_pay_method'];
    $holidayPay = null;
    if ($method === 'four_work_weeks_divided_by_20') {
        $holidayPay = ($regularWages + $vacationPay) / 20;
    } elseif ($method === 'four_weeks_wages_percent') {
        $holidayPay = ($regularWages + $vacationPay)
            * ((float) $rule['holiday_pay_percent'] / 100);
    } elseif ($method === 'two_weeks_wages_percent') {
        $holidayPay = ($regularWages + $vacationPay)
            * ((float) $rule['holiday_pay_percent'] / 100);
    } elseif (in_array($method, [
        'thirty_days_wages_divided_by_paid_days',
        'thirty_day_average_day',
        'average_day',
        'scheduled_average_day_or_regular_day_formula',
    ], true) && $paidDays > 0) {
        $holidayPay = ($regularWages + $vacationPay) / $paidDays;
    }

    return [
        'amount' => $holidayPay === null ? null : round($holidayPay, 2),
        'currency' => 'CAD',
        'history_complete' => $completeHistory,
        'covered_days' => min($coveredDays, $totalWindowDays),
        'required_days' => $totalWindowDays,
        'method' => $method,
        'lookback_start' => $windowStart->format('Y-m-d'),
        'lookback_end' => $windowEnd->format('Y-m-d'),
        'review_required' => !$completeHistory || $holidayPay === null || $rule['review'],
        'rule_version' => $rule['rule_version'],
        'source_url' => $rule['source_url'],
    ];
}

function holiday_work_compensation_estimate(
    string $jurisdiction,
    array $compensation,
    float $hoursWorked,
    ?array $holidayPayEstimate,
    bool $scheduledRegularDay
): array {
    $rule = holiday_rule($jurisdiction);
    $standardWeeklyHours = (float) $compensation['standard_weekly_hours'];
    $amount = (float) $compensation['gross_amount'];
    $hourlyRate = $compensation['compensation_type'] === 'hourly'
        ? $amount
        : ($standardWeeklyHours > 0 ? $amount / ($standardWeeklyHours * 52) : 0.0);
    $baseWages = round($hourlyRate * $hoursWorked, 2);
    $statutoryPay = $holidayPayEstimate['amount'] ?? null;
    if ($jurisdiction === 'AB' && !$scheduledRegularDay) {
        $statutoryPay = 0.0;
    } elseif (!($holidayPayEstimate['history_complete'] ?? false)) {
        $statutoryPay = null;
    }
    $reviewReasons = [];
    if ($rule['review'] ?? true) {
        $reviewReasons[] = 'Confirm jurisdiction-specific eligibility and any required agreement.';
    }
    if (!($holidayPayEstimate['history_complete'] ?? false)) {
        $reviewReasons[] = 'Historical payroll data does not cover the full statutory lookback period.';
    }
    if ($statutoryPay === null) {
        $reviewReasons[] = 'The statutory holiday-pay amount could not be calculated from available data.';
    }
    if ($compensation['compensation_type'] === 'annual_salary') {
        $reviewReasons[] = 'Verify whether salary already includes holiday pay for this salaried employee.';
    }
    if ($compensation['holiday_work_option'] === 'legal_default') {
        $reviewReasons[] = 'Select and document the permitted cash or substitute-day option where required.';
    }

    $additionalPremium = 0.0;
    if ($jurisdiction === 'BC') {
        $firstTier = min(12.0, $hoursWorked);
        $secondTier = max(0.0, $hoursWorked - 12.0);
        $additionalPremium = ($firstTier * $hourlyRate * 0.5)
            + ($secondTier * $hourlyRate);
    } elseif ($hoursWorked > 0) {
        $workMultiplier = (float) ($rule['work_multiplier'] ?? 1.5);
        $additionalPremium = round($baseWages * max(0, $workMultiplier - 1), 2);
    }

    $option = $compensation['holiday_work_option'] ?? 'legal_default';
    if ($option === 'substitute_day') {
        $additionalPremium = 0.0;
        if (empty($compensation['holiday_option_agreed'])) {
            $reviewReasons[] = 'Confirm the agreement required for a substitute paid day.';
        }
    } elseif ($option === 'legal_default') {
        $reviewReasons[] = 'The holiday-work payment option has not been explicitly selected.';
    }

    $substituteDayPayOwed = $option === 'substitute_day'
        ? $statutoryPay
        : null;
    $additionalGross = $statutoryPay === null
        ? null
        : round(
            ($option === 'substitute_day' ? 0 : $statutoryPay)
                + $additionalPremium,
            2
        );
    $totalGross = $additionalGross === null
        ? null
        : round($baseWages + $additionalGross, 2);

    return [
        'currency' => 'CAD',
        'hourly_equivalent' => round($hourlyRate, 4),
        'regular_wages_for_worked_hours' => $baseWages,
        'statutory_holiday_pay_estimate' => $statutoryPay,
        'additional_work_premium_estimate' => round($additionalPremium, 2),
        'additional_gross_estimate' => $additionalGross,
        'substitute_day_pay_owed_estimate' => $substituteDayPayOwed,
        'total_gross_for_shift_estimate' => $totalGross,
        'holiday_work_option' => $option,
        'substitute_paid_day_required' => $option === 'substitute_day',
        'status' => $reviewReasons === [] ? 'preliminary_estimate' : 'requires_review',
        'review_required' => $reviewReasons !== [],
        'review_reasons' => array_values(array_unique($reviewReasons)),
        'rule_version' => HOLIDAY_RULE_VERSION,
        'source_url' => $rule['source_url'],
        'notice' => 'Preliminary estimate only. Confirm eligibility, agreements, overtime, breaks, paid leave, and payroll history before processing payroll.',
    ];
}
