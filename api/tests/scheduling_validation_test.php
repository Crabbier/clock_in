<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/scheduling.php';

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

fwrite(STDOUT, "Employee scheduling validation tests passed.\n");
