<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/clock.php';

if (!effective_location_verification_required(null, null, 1, true)) {
    throw new RuntimeException('An organization-level GPS requirement must be inherited.');
}
if (!effective_location_verification_required(null, 1, 0, true)) {
    throw new RuntimeException('A location setting must override the organization default.');
}
if (effective_location_verification_required(0, 1, 1, true)) {
    throw new RuntimeException('An employee setting must override a location GPS requirement.');
}
if (effective_location_verification_required(1, 1, 1, false)) {
    throw new RuntimeException('A plan without GPS entitlement must disable validation.');
}
if (!effective_clock_in_photo_required(null, 1, true)) {
    throw new RuntimeException('Clock-in photos must inherit the organization setting.');
}
if (effective_clock_in_photo_required(0, 1, true)) {
    throw new RuntimeException('A location may disable inherited photo capture.');
}
if (!effective_clock_in_photo_required(1, 0, true)) {
    throw new RuntimeException('A location may enable photo capture for its employees.');
}
if (effective_clock_in_photo_required(1, 1, false)) {
    throw new RuntimeException('A plan without photo entitlement must disable photo capture.');
}
if (!validate_clock_photo_consent('true') || validate_clock_photo_consent('false')) {
    throw new RuntimeException('Multipart consent flags must parse explicitly.');
}
validate_clock_in_photo_request('clock_in', true, true, true);
$photoConsentRequired = false;
try {
    validate_clock_in_photo_request('clock_in', true, false, false);
} catch (ApiException $error) {
    $photoConsentRequired = $error->errorCode === 'clock_in_photo_required';
}
if (!$photoConsentRequired) {
    throw new RuntimeException('A required employee photo must be accepted and captured before clock-in.');
}
$unexpectedPhotoRejected = false;
try {
    validate_clock_in_photo_request('clock_in', false, true, true);
} catch (ApiException $error) {
    $unexpectedPhotoRejected = $error->errorCode === 'unexpected_photo';
}
if (!$unexpectedPhotoRejected) {
    throw new RuntimeException('Photos must not be uploaded when the location policy does not require them.');
}
$breakPhotoRejected = false;
try {
    validate_clock_in_photo_request('break_start', false, true, true);
} catch (ApiException $error) {
    $breakPhotoRejected = $error->errorCode === 'unexpected_photo';
}
if (!$breakPhotoRejected) {
    throw new RuntimeException('Employee photos must only be sent with a new shift clock-in.');
}

if (resolve_clock_action(null, false, false) !== 'clock_in') {
    throw new RuntimeException('Legacy clock requests without a shift must still clock in.');
}
if (resolve_clock_action(null, true, false) !== 'clock_out') {
    throw new RuntimeException('Legacy clock requests with a shift must still clock out.');
}
if (resolve_clock_action('break_start', true, false) !== 'break_start') {
    throw new RuntimeException('A working shift may start a break.');
}
if (resolve_clock_action('break_end', true, true) !== 'break_end') {
    throw new RuntimeException('An active break may be ended.');
}
if (resolve_clock_action('clock_out', true, false) !== 'clock_out') {
    throw new RuntimeException('A working shift may be clocked out.');
}

$clockOutDuringBreakRejected = false;
try {
    resolve_clock_action('clock_out', true, true);
} catch (ApiException $error) {
    $clockOutDuringBreakRejected = $error->errorCode === 'break_in_progress';
}
if (!$clockOutDuringBreakRejected) {
    throw new RuntimeException('Employees must end a break before clocking out.');
}

$clockIn = '2026-12-01 09:00:00';
$clockOut = '2026-12-01 17:00:00';
$classifiedBreaks = [
    [
        'started_at_utc' => '2026-12-01 12:00:00',
        'ended_at_utc' => '2026-12-01 12:30:00',
        'payment_classification' => 'unpaid',
    ],
    [
        'started_at_utc' => '2026-12-01 14:00:00',
        'ended_at_utc' => '2026-12-01 14:15:00',
        'payment_classification' => 'paid',
    ],
];
if (calculate_shift_payable_hours($clockIn, $clockOut, $classifiedBreaks, true) !== 7.5) {
    throw new RuntimeException('Only explicitly unpaid breaks may reduce payable hours.');
}
$pendingBreaks = $classifiedBreaks;
$pendingBreaks[] = [
    'started_at_utc' => '2026-12-01 15:00:00',
    'ended_at_utc' => '2026-12-01 15:10:00',
    'payment_classification' => 'unclassified',
];
if (calculate_shift_payable_hours($clockIn, $clockOut, $pendingBreaks, true) !== null) {
    throw new RuntimeException('Unclassified breaks must block a payroll-hour calculation.');
}
if (calculate_shift_payable_hours($clockIn, $clockOut, [], false) !== null) {
    throw new RuntimeException('Unconfirmed break tracking must block a payroll-hour calculation.');
}

fwrite(STDOUT, "Clock location policy tests passed.\n");
