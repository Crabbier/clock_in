<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/admin.php';
require dirname(__DIR__) . '/src/developer.php';

$plan = validate_developer_plan([
    'code' => 'pro-annual',
    'name' => ' Pro ',
    'max_locations' => null,
    'max_active_employees' => 25,
    'monthly_price_cents' => 1200,
    'currency_code' => 'CAD',
    'is_active' => true,
    'feature_codes' => [
        'location_verification',
        'schedule_calendar',
        'daily_gross_estimates',
        'payroll_export',
        'clock_in_photos',
    ],
]);
if (
    $plan['name'] !== 'Pro' ||
    $plan['max_locations'] !== null ||
    $plan['feature_codes'] !== [
        'clock_in_photos',
        'daily_gross_estimates',
        'location_verification',
        'payroll_export',
        'schedule_calendar',
    ]
) {
    throw new RuntimeException('Plan validation must trim names and allow unlimited null caps.');
}

$noPricePlan = validate_developer_plan([
    'code' => 'no-price',
    'name' => 'No price yet',
    'max_locations' => 1,
    'max_active_employees' => 20,
    'monthly_price_cents' => null,
    'currency_code' => 'CAD',
    'is_active' => true,
]);
if ($noPricePlan['monthly_price_cents'] !== null) {
    throw new RuntimeException('Plans may remain unpriced until billing is configured.');
}

$unsupportedFeatureRejected = false;
try {
    validate_developer_plan([
        'code' => 'unsupported-feature',
        'name' => 'Unsupported feature',
        'max_locations' => 1,
        'max_active_employees' => 20,
        'monthly_price_cents' => null,
        'currency_code' => 'CAD',
        'is_active' => true,
        'feature_codes' => ['unknown_feature'],
    ]);
} catch (ApiException $error) {
    $unsupportedFeatureRejected = $error->errorCode === 'invalid_plan';
}
if (!$unsupportedFeatureRejected) {
    throw new RuntimeException('Unknown plan features must be rejected.');
}

$invalidPlanRejected = false;
try {
    validate_developer_plan([
        'code' => 'Bad Code',
        'name' => 'Bad',
        'max_locations' => -1,
        'max_active_employees' => null,
        'monthly_price_cents' => -1,
        'currency_code' => 'CAD',
        'is_active' => false,
    ]);
} catch (ApiException $error) {
    $invalidPlanRejected = $error->errorCode === 'invalid_plan';
}
if (!$invalidPlanRejected) {
    throw new RuntimeException('Invalid plan identifiers and limits must be rejected.');
}

$utcValue = developer_parse_utc_datetime('2026-12-01T00:00:00Z', 'billing date');
if ($utcValue !== '2026-12-01 00:00:00.000000') {
    throw new RuntimeException('UTC ISO-8601 billing dates must be normalized for MySQL.');
}
if (developer_parse_utc_datetime(null, 'billing date') !== null) {
    throw new RuntimeException('Nullable billing dates must remain null.');
}
if (developer_format_datetime('2026-12-01 00:00:00.000000') !== '2026-12-01T00:00:00Z') {
    throw new RuntimeException('Billing dates must be returned as UTC ISO-8601 strings.');
}
if (developer_format_datetime(null) !== null) {
    throw new RuntimeException('Nullable billing dates must be returned as null.');
}

$offsetDateRejected = false;
try {
    developer_parse_utc_datetime('2026-12-01T00:00:00-05:00', 'billing date');
} catch (ApiException $error) {
    $offsetDateRejected = $error->errorCode === 'invalid_datetime';
}
if (!$offsetDateRejected) {
    throw new RuntimeException('Billing dates must use UTC ISO-8601 strings.');
}

$url = invitation_url('https://admin.example.test/login?next=%2Fhome#invite', 'a_b-c');
if ($url !== 'https://admin.example.test/login?next=%2Fhome&owner_invite=a_b-c#invite') {
    throw new RuntimeException('Invitation links must preserve existing query strings and fragments.');
}

fwrite(STDOUT, "Developer validation tests passed.\n");
