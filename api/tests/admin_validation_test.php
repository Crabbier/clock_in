<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/admin.php';

$utcValue = parse_admin_datetime('2026-11-15T09:30:00-05:00', 'clock-in');
if ($utcValue !== '2026-11-15 14:30:00') {
    throw new RuntimeException('Shift correction timestamps must be normalized to UTC.');
}

$rejectedMissingOffset = false;
try {
    parse_admin_datetime('2026-11-15T09:30:00', 'clock-in');
} catch (ApiException $error) {
    $rejectedMissingOffset = $error->errorCode === 'invalid_datetime';
}
if (!$rejectedMissingOffset) {
    throw new RuntimeException('Shift correction timestamps must require a timezone offset.');
}

$rejectedInvalidDate = false;
try {
    parse_admin_datetime('2026-02-31T09:30:00-05:00', 'clock-in');
} catch (ApiException $error) {
    $rejectedInvalidDate = $error->errorCode === 'invalid_datetime';
}
if (!$rejectedInvalidDate) {
    throw new RuntimeException('Invalid calendar dates must be rejected.');
}

fwrite(STDOUT, "Admin validation tests passed.\n");
