<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/admin.php';

$utcValue = parse_admin_datetime('2026-11-15T09:30:00-05:00', 'clock-in');
if ($utcValue !== '2026-11-15 14:30:00') {
    throw new RuntimeException('Shift correction timestamps must be normalized to UTC.');
}

$summerLocalValue = parse_admin_datetime(
    '2026-07-15T09:30:00',
    'clock-in',
    'America/Toronto'
);
if ($summerLocalValue !== '2026-07-15 13:30:00') {
    throw new RuntimeException('Local shift corrections must use daylight-saving time.');
}

$winterLocalValue = parse_admin_datetime(
    '2026-11-15T09:30:00',
    'clock-in',
    'America/Toronto'
);
if ($winterLocalValue !== '2026-11-15 14:30:00') {
    throw new RuntimeException('Local shift corrections must use standard time.');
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

$adminSource = file_get_contents(dirname(__DIR__) . '/src/admin.php');
if (!is_string($adminSource)) {
    throw new RuntimeException('Could not read the admin API source.');
}
if (str_contains($adminSource, 'l.organization_id = e.organization_id')) {
    throw new RuntimeException(
        'Employee authorization must not reference an outer employee alias in a JOIN ON clause.'
    );
}

fwrite(STDOUT, "Admin validation tests passed.\n");
