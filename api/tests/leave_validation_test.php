<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/leave.php';

if (parse_leave_date('2026-11-18', 'start') !== '2026-11-18') {
    throw new RuntimeException('Valid request dates should be preserved.');
}

$invalidDateRejected = false;
try {
    parse_leave_date('2026-02-31', 'start');
} catch (ApiException $error) {
    $invalidDateRejected = $error->errorCode === 'invalid_leave_date';
}
if (!$invalidDateRejected) {
    throw new RuntimeException('Invalid calendar dates must be rejected.');
}

if (parse_leave_time('09:30', 'start') !== '09:30:00') {
    throw new RuntimeException('Valid partial-day times should include seconds.');
}

$invalidTimeRejected = false;
try {
    parse_leave_time('24:00', 'end');
} catch (ApiException $error) {
    $invalidTimeRejected = $error->errorCode === 'invalid_leave_time';
}
if (!$invalidTimeRejected) {
    throw new RuntimeException('Invalid clock times must be rejected.');
}

$base = [
    'start_date' => '2026-11-18',
    'end_date' => '2026-11-18',
    'timezone' => 'America/Toronto',
];
$morning = $base + ['start_time' => '09:00:00', 'end_time' => '12:00:00'];
$afternoon = $base + ['start_time' => '13:00:00', 'end_time' => '17:00:00'];
$overlappingMorning = $base + ['start_time' => '11:30:00', 'end_time' => '14:00:00'];
$fullDay = $base + ['start_time' => null, 'end_time' => null];

if (leave_request_overlaps($morning, $afternoon)) {
    throw new RuntimeException('Non-overlapping partial-day requests should be allowed.');
}
if (!leave_request_overlaps($morning, $overlappingMorning)) {
    throw new RuntimeException('Overlapping partial-day requests should be rejected.');
}
if (!leave_request_overlaps($fullDay, $afternoon)) {
    throw new RuntimeException('A full-day request should overlap any partial day.');
}

$nextDay = [
    'start_date' => '2026-11-19',
    'end_date' => '2026-11-19',
    'start_time' => null,
    'end_time' => null,
    'timezone' => 'America/Toronto',
];
if (leave_request_overlaps($fullDay, $nextDay)) {
    throw new RuntimeException('Adjacent full-day requests should not overlap.');
}

fwrite(STDOUT, "Absence request validation tests passed.\n");
