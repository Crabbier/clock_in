<?php

declare(strict_types=1);

function clock_event_request(): array
{
    $contentType = $_SERVER['CONTENT_TYPE'] ?? '';
    if (!is_string($contentType) || !str_starts_with(strtolower($contentType), 'multipart/form-data')) {
        return [read_json_request(), null];
    }

    $contentLength = (int) ($_SERVER['CONTENT_LENGTH'] ?? 0);
    if ($contentLength > 4_500_000) {
        throw new ApiException(413, 'photo_too_large', 'The photo upload is too large.');
    }
    if (!is_array($_POST)) {
        throw new ApiException(400, 'invalid_clock_event', 'The attendance request is invalid.');
    }
    $photo = $_FILES['photo'] ?? null;
    if ($photo !== null && !is_array($photo)) {
        throw new ApiException(400, 'invalid_photo', 'The photo upload is invalid.');
    }
    return [$_POST, $photo];
}

function validate_clock_photo_consent(mixed $value): bool
{
    if ($value === true || $value === 'true') {
        return true;
    }
    if ($value === false || $value === 'false' || $value === null) {
        return false;
    }
    throw new ApiException(
        400,
        'invalid_photo_consent',
        'The clock-in photo consent value is invalid.'
    );
}

function validate_clock_in_photo_request(
    string $action,
    bool $photoRequired,
    bool $photoConsent,
    bool $photoUploadPresent
): void {
    if ($action !== 'clock_in' && ($photoConsent || $photoUploadPresent)) {
        throw new ApiException(
            400,
            'unexpected_photo',
            'Clock-in photos can only be submitted when starting a shift.'
        );
    }
    if ($photoRequired && (!$photoConsent || !$photoUploadPresent)) {
        throw new ApiException(
            400,
            'clock_in_photo_required',
            'Accept and capture the required photo before clocking in.'
        );
    }
    if (!$photoRequired && ($photoConsent || $photoUploadPresent)) {
        throw new ApiException(
            400,
            'unexpected_photo',
            'This location does not require a clock-in photo.'
        );
    }
}

function validate_clock_in_photo_upload(?array $upload): array
{
    if ($upload === null || ($upload['error'] ?? null) !== UPLOAD_ERR_OK) {
        throw new ApiException(
            400,
            'clock_in_photo_required',
            'Accept the camera permission and take the required clock-in photo.'
        );
    }
    $temporaryPath = $upload['tmp_name'] ?? null;
    if (!is_string($temporaryPath) || !is_uploaded_file($temporaryPath)) {
        throw new ApiException(400, 'invalid_photo', 'The clock-in photo upload is invalid.');
    }
    $reportedSize = $upload['size'] ?? null;
    if (
        !is_int($reportedSize) ||
        $reportedSize < 1 ||
        $reportedSize > 4_000_000
    ) {
        throw new ApiException(
            413,
            'photo_too_large',
            'The clock-in photo must be smaller than 4 MB.'
        );
    }
    $bytes = file_get_contents($temporaryPath);
    if (!is_string($bytes) || strlen($bytes) !== $reportedSize) {
        throw new ApiException(400, 'invalid_photo', 'The clock-in photo could not be read.');
    }
    $fileInfo = new finfo(FILEINFO_MIME_TYPE);
    if ($fileInfo->buffer($bytes) !== 'image/jpeg') {
        throw new ApiException(
            400,
            'invalid_photo_type',
            'The clock-in photo must be a JPEG image.'
        );
    }
    $image = getimagesizefromstring($bytes);
    if (
        $image === false ||
        ($image[2] ?? null) !== IMAGETYPE_JPEG ||
        $image[0] < 1 ||
        $image[1] < 1 ||
        $image[0] * $image[1] > 8_000_000
    ) {
        throw new ApiException(
            400,
            'invalid_photo',
            'The clock-in photo dimensions are invalid.'
        );
    }
    return [
        'bytes' => $bytes,
        'mime_type' => 'image/jpeg',
        'file_size_bytes' => strlen($bytes),
    ];
}

function clock_in_photo_storage_root(): string
{
    $storage = app_config()['storage'] ?? [];
    if (!is_array($storage)) {
        throw new RuntimeException('Photo storage settings must be an object.');
    }
    $configuredRoot = $storage['clock_in_photos_path'] ??
        dirname(__DIR__) . '/private/clock-in-photos';
    if (!is_string($configuredRoot) || trim($configuredRoot) === '') {
        throw new RuntimeException('The private clock-in photo directory is not configured.');
    }
    if (
        !is_dir($configuredRoot) &&
        !mkdir($configuredRoot, 0700, true) &&
        !is_dir($configuredRoot)
    ) {
        throw new RuntimeException('The private clock-in photo directory could not be created.');
    }
    $root = realpath($configuredRoot);
    $publicRoot = realpath(dirname(__DIR__) . '/public');
    if ($root === false || $publicRoot === false || !is_writable($root)) {
        throw new RuntimeException('The private clock-in photo directory is not writable.');
    }
    if (!chmod($root, 0700)) {
        throw new RuntimeException('The private clock-in photo directory permissions could not be restricted.');
    }
    $publicPrefix = rtrim($publicRoot, DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR;
    if (
        $root === $publicRoot ||
        str_starts_with($root . DIRECTORY_SEPARATOR, $publicPrefix)
    ) {
        throw new RuntimeException('Clock-in photos must be stored outside the public web directory.');
    }
    return $root;
}

function clock_in_photo_file_path(string $storageKey): string
{
    if (
        preg_match(
            '#^org-[1-9]\d*/shift-[1-9]\d*-[a-f0-9]{32}\.jpg$#',
            $storageKey
        ) !== 1
    ) {
        throw new RuntimeException('A stored clock-in photo key is invalid.');
    }
    return clock_in_photo_storage_root() . DIRECTORY_SEPARATOR .
        str_replace('/', DIRECTORY_SEPARATOR, $storageKey);
}

function store_clock_in_photo(
    array $photo,
    int $organizationId,
    int $shiftId
): array {
    $root = clock_in_photo_storage_root();
    $organizationDirectory = $root . DIRECTORY_SEPARATOR . 'org-' . $organizationId;
    if (
        !is_dir($organizationDirectory) &&
        !mkdir($organizationDirectory, 0700, true) &&
        !is_dir($organizationDirectory)
    ) {
        throw new RuntimeException('The organization photo directory could not be created.');
    }
    $realOrganizationDirectory = realpath($organizationDirectory);
    if (
        $realOrganizationDirectory === false ||
        !str_starts_with(
            $realOrganizationDirectory . DIRECTORY_SEPARATOR,
            rtrim($root, DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR
        )
    ) {
        throw new RuntimeException('The organization photo directory is outside private storage.');
    }
    if (!chmod($realOrganizationDirectory, 0700)) {
        throw new RuntimeException('The organization photo directory permissions could not be restricted.');
    }

    $storageKey = sprintf(
        'org-%d/shift-%d-%s.jpg',
        $organizationId,
        $shiftId,
        bin2hex(random_bytes(16))
    );
    $absolutePath = clock_in_photo_file_path($storageKey);
    $written = file_put_contents($absolutePath, $photo['bytes'], LOCK_EX);
    if ($written !== $photo['file_size_bytes']) {
        if (is_file($absolutePath) && !unlink($absolutePath)) {
            error_log('Unable to remove a partial clock-in photo file.');
        }
        throw new RuntimeException('The clock-in photo could not be stored.');
    }
    if (!chmod($absolutePath, 0600)) {
        if (!unlink($absolutePath)) {
            error_log('Unable to remove an unsecured clock-in photo file.');
        }
        throw new RuntimeException('The stored clock-in photo could not be secured.');
    }
    return [
        'storage_key' => $storageKey,
        'absolute_path' => $absolutePath,
    ];
}

function record_clock_event(array $payload, ?array $photoUpload = null): array
{
    $pin = $payload['pin'] ?? null;
    if (!is_string($pin) || !preg_match('/^\d{6}$/', $pin)) {
        throw new ApiException(400, 'invalid_pin', 'Enter your 6-digit employee code.');
    }
    $requestedAction = $payload['action'] ?? null;
    if (
        $requestedAction !== null &&
        (!is_string($requestedAction) ||
            !in_array($requestedAction, ['clock_in', 'clock_out', 'break_start', 'break_end'], true))
    ) {
        throw new ApiException(400, 'invalid_clock_action', 'Choose a valid attendance action.');
    }
    $isBreakAction = in_array($requestedAction, ['break_start', 'break_end'], true);
    $photoConsent = validate_clock_photo_consent(
        $payload['photo_consent'] ?? false
    );
    $photoUploadPresent = $photoUpload !== null &&
        ($photoUpload['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_NO_FILE;

    $hasCoordinates = false;
    if (!$isBreakAction) {
        foreach (['latitude', 'longitude', 'accuracy_m'] as $coordinateKey) {
            if (array_key_exists($coordinateKey, $payload) && $payload[$coordinateKey] !== null) {
                $hasCoordinates = true;
            }
        }
    }
    $coordinates = $hasCoordinates ? validate_location_payload($payload) : null;
    $selectedLocationId = $isBreakAction ? null : clock_payload_location_id($payload);
    enforce_trusted_network();
    enforce_clock_rate_limit();

    $config = app_config();
    $pinPepper = $config['security']['pin_pepper'] ?? '';
    if (strlen($pinPepper) < 32) {
        throw new RuntimeException('The PIN hashing secret is not configured securely.');
    }
    $pinLookupHash = hash_hmac('sha256', $pin, $pinPepper);

    $pdo = database();
    $storedPhotoPath = null;
    $pdo->beginTransaction();
    try {
        $employeeQuery = $pdo->prepare(
            'SELECT id, organization_id, full_name, pin_hash
             FROM employees
             WHERE pin_lookup_hash = :pin_lookup_hash AND is_active = 1
             FOR UPDATE'
        );
        $employeeQuery->execute(['pin_lookup_hash' => $pinLookupHash]);
        $employee = $employeeQuery->fetch();
        if ($employee === false || !password_verify($pin, $employee['pin_hash'])) {
            $pdo->rollBack();
            throw new ApiException(
                401,
                'invalid_credentials',
                'That code could not be verified. Check it and try again.'
            );
        }

        $openShiftQuery = $pdo->prepare(
            'SELECT s.id, s.clocked_in_at_utc, s.location_id,
                    s.break_tracking_complete, l.name AS location_name
             FROM shifts AS s
             LEFT JOIN locations AS l ON l.id = s.location_id
             WHERE s.employee_id = :employee_id AND s.clocked_out_at_utc IS NULL
             FOR UPDATE'
        );
        $openShiftQuery->execute(['employee_id' => $employee['id']]);
        $openShift = $openShiftQuery->fetch();
        $openBreak = false;
        if ($openShift !== false) {
            $openBreakQuery = $pdo->prepare(
                'SELECT id FROM shift_breaks
                 WHERE shift_id = :shift_id AND ended_at_utc IS NULL
                 ORDER BY id DESC LIMIT 1 FOR UPDATE'
            );
            $openBreakQuery->execute(['shift_id' => $openShift['id']]);
            $openBreak = $openBreakQuery->fetch();
        }
        $action = resolve_clock_action(
            $requestedAction,
            $openShift !== false,
            $openBreak !== false
        );

        if ($action === 'break_start' || $action === 'break_end') {
            validate_clock_in_photo_request(
                $action,
                false,
                $photoConsent,
                $photoUploadPresent
            );
            if ($action === 'break_start') {
                $breakInsert = $pdo->prepare(
                    'INSERT INTO shift_breaks (shift_id, started_at_utc)
                     VALUES (:shift_id, UTC_TIMESTAMP(6))'
                );
                $breakInsert->execute(['shift_id' => $openShift['id']]);
                $breakId = (int) $pdo->lastInsertId();
                $eventType = 'break_started';
            } else {
                $breakId = (int) $openBreak['id'];
                $breakUpdate = $pdo->prepare(
                    'UPDATE shift_breaks
                     SET ended_at_utc = UTC_TIMESTAMP(6)
                     WHERE id = :id AND shift_id = :shift_id
                       AND ended_at_utc IS NULL'
                );
                $breakUpdate->execute([
                    'id' => $breakId,
                    'shift_id' => $openShift['id'],
                ]);
                if ($breakUpdate->rowCount() !== 1) {
                    throw new RuntimeException('The active break changed while being recorded.');
                }
                $eventType = 'break_ended';
            }
            insert_clock_event(
                $pdo,
                (int) $openShift['id'],
                (int) $employee['id'],
                $openShift['location_id'] === null ? null : (int) $openShift['location_id'],
                $breakId,
                $eventType,
                'not_checked',
                null
            );
            $pdo->commit();
            return [
                'action' => $eventType,
                'employee_name' => $employee['full_name'],
                'location_name' => $openShift['location_name'],
                'recorded_at' => gmdate('Y-m-d\TH:i:s\Z'),
                'hours_worked' => null,
            ];
        }
        if ($action !== 'clock_in' && $action !== 'clock_out') {
            throw new ApiException(400, 'invalid_clock_action', 'Choose a valid attendance action.');
        }

        $preferredLocationId = $action !== 'clock_out' ||
                $selectedLocationId !== null ||
                $openShift['location_id'] === null
            ? null
            : (int) $openShift['location_id'];
        $location = resolve_employee_clock_location(
            $pdo,
            (int) $employee['id'],
            $coordinates,
            $selectedLocationId,
            $preferredLocationId
        );
        $photoRequired = $action === 'clock_in' &&
            ($location['clock_in_photo_required'] ?? false);
        validate_clock_in_photo_request(
            $action,
            $photoRequired,
            $photoConsent,
            $photoUploadPresent
        );
        $photoData = $photoRequired
            ? validate_clock_in_photo_upload($photoUpload)
            : null;

        if ($action === 'clock_in') {
            $shiftInsert = $pdo->prepare(
                'INSERT INTO shifts (
                    employee_id, location_id, clocked_in_at_utc,
                    break_tracking_complete, clock_in_latitude, clock_in_longitude,
                    clock_in_accuracy_meters, clock_in_distance_meters
                 ) VALUES (
                    :employee_id, :location_id, UTC_TIMESTAMP(6),
                    :break_tracking_complete, :latitude, :longitude,
                    :accuracy, :distance
                 )'
            );
            $shiftInsert->execute([
                'employee_id' => $employee['id'],
                'location_id' => $location['id'],
                'break_tracking_complete' => 0,
                'latitude' => $location['latitude'] ?? null,
                'longitude' => $location['longitude'] ?? null,
                'accuracy' => $location['accuracy_meters'] ?? null,
                'distance' => $location['distance_meters'] ?? null,
            ]);
            $shiftId = (int) $pdo->lastInsertId();
            if ($photoData !== null) {
                try {
                    $storedPhoto = store_clock_in_photo(
                        $photoData,
                        (int) $employee['organization_id'],
                        $shiftId
                    );
                } catch (RuntimeException $error) {
                    throw new ApiException(
                        503,
                        'photo_storage_unavailable',
                        'The required clock-in photo could not be stored. The shift was not started; ask a manager.'
                    );
                }
                $storedPhotoPath = $storedPhoto['absolute_path'];
                $photoInsert = $pdo->prepare(
                    'INSERT INTO shift_clock_in_photos (
                        organization_id, shift_id, employee_id, location_id,
                        storage_key, mime_type, file_size_bytes,
                        consented_at_utc, captured_at_utc, expires_at_utc
                     ) VALUES (
                        :organization_id, :shift_id, :employee_id, :location_id,
                        :storage_key, :mime_type, :file_size_bytes,
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6),
                        DATE_ADD(UTC_TIMESTAMP(6), INTERVAL 30 DAY)
                     )'
                );
                $photoInsert->execute([
                    'organization_id' => $employee['organization_id'],
                    'shift_id' => $shiftId,
                    'employee_id' => $employee['id'],
                    'location_id' => $location['id'],
                    'storage_key' => $storedPhoto['storage_key'],
                    'mime_type' => $photoData['mime_type'],
                    'file_size_bytes' => $photoData['file_size_bytes'],
                ]);
            }
            $eventType = 'clocked_in';
            $hoursWorked = null;
        } else {
            $shiftId = (int) $openShift['id'];
            $breaksComplete = false;
            if ($requestedAction === 'clock_out') {
                $breaksCompleteValue = $payload['breaks_complete'] ?? null;
                if (!is_bool($breaksCompleteValue)) {
                    throw new ApiException(
                        400,
                        'invalid_break_tracking',
                        'Confirm whether all breaks were recorded before clocking out.'
                    );
                }
                $breaksComplete = $breaksCompleteValue;
            }
            if ((int) $openShift['location_id'] !== $location['id']) {
                throw new ApiException(
                    403,
                    'clock_out_wrong_location',
                    'You must clock out at the same work location where your shift started.'
                );
            }
            $clockOut = new DateTimeImmutable('now', new DateTimeZone('UTC'));
            $hoursWorked = completed_shift_paid_hours(
                $pdo,
                $shiftId,
                $openShift['clocked_in_at_utc'],
                $clockOut->format('Y-m-d H:i:s'),
                $breaksComplete
            );

            $shiftUpdate = $pdo->prepare(
                'UPDATE shifts
                 SET clocked_out_at_utc = UTC_TIMESTAMP(6),
                     break_tracking_complete = :break_tracking_complete,
                     clock_out_latitude = :latitude,
                     clock_out_longitude = :longitude,
                     clock_out_accuracy_meters = :accuracy,
                     clock_out_distance_meters = :distance
                 WHERE id = :shift_id AND clocked_out_at_utc IS NULL'
            );
            $shiftUpdate->execute([
                'break_tracking_complete' => $breaksComplete ? 1 : 0,
                'latitude' => $location['latitude'] ?? null,
                'longitude' => $location['longitude'] ?? null,
                'accuracy' => $location['accuracy_meters'] ?? null,
                'distance' => $location['distance_meters'] ?? null,
                'shift_id' => $shiftId,
            ]);
            if ($shiftUpdate->rowCount() !== 1) {
                throw new RuntimeException('The open shift changed during clock-out.');
            }
            $eventType = 'clocked_out';
        }

        insert_clock_event(
            $pdo,
            $shiftId,
            (int) $employee['id'],
            (int) $location['id'],
            null,
            $eventType,
            $location['validation_method'],
            $location
        );

        $pdo->commit();

        return [
            'action' => $eventType,
            'employee_name' => $employee['full_name'],
            'location_name' => $location['name'],
            'recorded_at' => gmdate('Y-m-d\TH:i:s\Z'),
            'hours_worked' => $hoursWorked,
        ];
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        if (
            $storedPhotoPath !== null &&
            is_file($storedPhotoPath) &&
            !unlink($storedPhotoPath)
        ) {
            error_log('Unable to remove a rolled-back clock-in photo file.');
        }
        throw $error;
    }
}

function insert_clock_event(
    PDO $pdo,
    int $shiftId,
    int $employeeId,
    ?int $locationId,
    ?int $breakId,
    string $eventType,
    string $validationMethod,
    ?array $location
): void {
    $eventInsert = $pdo->prepare(
        'INSERT INTO clock_events (
            shift_id, shift_break_id, employee_id, location_id, event_type,
            validation_method, occurred_at_utc, latitude, longitude,
            accuracy_meters, distance_from_site_meters
         ) VALUES (
            :shift_id, :shift_break_id, :employee_id, :location_id, :event_type,
            :validation_method, UTC_TIMESTAMP(6), :latitude, :longitude,
            :accuracy, :distance
         )'
    );
    $eventInsert->execute([
        'shift_id' => $shiftId,
        'shift_break_id' => $breakId,
        'employee_id' => $employeeId,
        'location_id' => $locationId,
        'event_type' => $eventType,
        'validation_method' => $validationMethod,
        'latitude' => $location['latitude'] ?? null,
        'longitude' => $location['longitude'] ?? null,
        'accuracy' => $location['accuracy_meters'] ?? null,
        'distance' => $location['distance_meters'] ?? null,
    ]);
}

function completed_shift_paid_hours(
    PDO $pdo,
    int $shiftId,
    string $clockedInAtUtc,
    string $clockedOutAtUtc,
    bool $breakTrackingComplete
): ?float {
    $query = $pdo->prepare(
        'SELECT started_at_utc, ended_at_utc, payment_classification
         FROM shift_breaks WHERE shift_id = :shift_id'
    );
    $query->execute(['shift_id' => $shiftId]);
    return calculate_shift_payable_hours(
        $clockedInAtUtc,
        $clockedOutAtUtc,
        $query->fetchAll(),
        $breakTrackingComplete
    );
}

function calculate_shift_payable_hours(
    string $clockedInAtUtc,
    string $clockedOutAtUtc,
    array $breaks,
    bool $breakTrackingComplete
): ?float {
    if (!$breakTrackingComplete) {
        return null;
    }
    $elapsedSeconds = max(
        0,
        (new DateTimeImmutable($clockedOutAtUtc, new DateTimeZone('UTC')))->getTimestamp() -
            (new DateTimeImmutable($clockedInAtUtc, new DateTimeZone('UTC')))->getTimestamp()
    );
    $unpaidSeconds = 0;
    foreach ($breaks as $break) {
        if (
            $break['ended_at_utc'] === null ||
            $break['payment_classification'] === 'unclassified'
        ) {
            return null;
        }
        if ($break['payment_classification'] === 'unpaid') {
            $unpaidSeconds += max(
                0,
                (new DateTimeImmutable(
                    $break['ended_at_utc'],
                    new DateTimeZone('UTC')
                ))->getTimestamp() -
                    (new DateTimeImmutable(
                        $break['started_at_utc'],
                        new DateTimeZone('UTC')
                    ))->getTimestamp()
            );
        }
    }
    return round(max(0, $elapsedSeconds - $unpaidSeconds) / 3600, 2);
}

function resolve_clock_action(
    ?string $requestedAction,
    bool $hasOpenShift,
    bool $hasOpenBreak
): string {
    if (
        $requestedAction !== null &&
        !in_array($requestedAction, ['clock_in', 'clock_out', 'break_start', 'break_end'], true)
    ) {
        throw new ApiException(400, 'invalid_clock_action', 'Choose a valid attendance action.');
    }
    $action = $requestedAction ?? ($hasOpenShift ? 'clock_out' : 'clock_in');
    if ($action === 'clock_in' && $hasOpenShift) {
        throw new ApiException(409, 'shift_already_open', 'You are already clocked in.');
    }
    if ($action !== 'clock_in' && !$hasOpenShift) {
        throw new ApiException(409, 'shift_not_open', 'Clock in before recording this action.');
    }
    if ($action === 'break_start' && $hasOpenBreak) {
        throw new ApiException(409, 'break_already_open', 'End your current break first.');
    }
    if ($action === 'break_end' && !$hasOpenBreak) {
        throw new ApiException(409, 'break_not_open', 'There is no active break to end.');
    }
    if ($action === 'clock_out' && $hasOpenBreak) {
        throw new ApiException(
            409,
            'break_in_progress',
            'End your break before clocking out.'
        );
    }
    return $action;
}

function clock_context(array $payload): array
{
    $pin = $payload['pin'] ?? null;
    if (!is_string($pin) || !preg_match('/^\d{6}$/', $pin)) {
        throw new ApiException(400, 'invalid_pin', 'Enter your 6-digit employee code.');
    }
    enforce_trusted_network();
    enforce_clock_rate_limit();

    $pinPepper = app_config()['security']['pin_pepper'] ?? '';
    if (strlen($pinPepper) < 32) {
        throw new RuntimeException('The PIN hashing secret is not configured securely.');
    }
    $pinLookupHash = hash_hmac('sha256', $pin, $pinPepper);
    $employeeQuery = database()->prepare(
        'SELECT id, full_name, pin_hash
         FROM employees
         WHERE pin_lookup_hash = :pin_lookup_hash AND is_active = 1'
    );
    $employeeQuery->execute(['pin_lookup_hash' => $pinLookupHash]);
    $employee = $employeeQuery->fetch();
    if ($employee === false || !password_verify($pin, $employee['pin_hash'])) {
        throw new ApiException(
            401,
            'invalid_credentials',
            'That code could not be verified. Check it and try again.'
        );
    }

    $locations = clock_employee_locations(database(), (int) $employee['id']);
    if ($locations === []) {
        throw new ApiException(
            403,
            'no_assigned_location',
            'Your employee profile is not assigned to an active work location.'
        );
    }
    $openShiftQuery = database()->prepare(
        'SELECT id, location_id FROM shifts
         WHERE employee_id = :employee_id AND clocked_out_at_utc IS NULL
         LIMIT 1'
    );
    $openShiftQuery->execute(['employee_id' => $employee['id']]);
    $openShift = $openShiftQuery->fetch();
    $shiftStatus = null;
    $openShiftLocationId = null;
    if ($openShift !== false) {
        $openShiftLocationId = $openShift['location_id'] === null
            ? null
            : (int) $openShift['location_id'];
        $openBreakQuery = database()->prepare(
            'SELECT 1 FROM shift_breaks
             WHERE shift_id = :shift_id AND ended_at_utc IS NULL
             LIMIT 1'
        );
        $openBreakQuery->execute(['shift_id' => $openShift['id']]);
        $shiftStatus = $openBreakQuery->fetchColumn() === false
            ? 'working'
            : 'on_break';
    }

    return [
        'employee_name' => $employee['full_name'],
        'open_shift_location_id' => $openShiftLocationId,
        'shift_status' => $shiftStatus,
        'locations' => array_map(
            static fn (array $location): array => [
                'id' => $location['id'],
                'name' => $location['name'],
                'location_verification_required' => $location['location_verification_required'],
                'clock_in_photo_required' => $location['clock_in_photo_required'],
            ],
            $locations
        ),
    ];
}

function clock_payload_location_id(array $payload): ?int
{
    if (!array_key_exists('location_id', $payload) || $payload['location_id'] === null) {
        return null;
    }
    $locationId = $payload['location_id'];
    if (
        (!is_int($locationId) && !(is_string($locationId) && ctype_digit($locationId))) ||
        (int) $locationId < 1
    ) {
        throw new ApiException(400, 'invalid_location', 'Choose an assigned work location.');
    }
    return (int) $locationId;
}

function clock_employee_locations(PDO $pdo, int $employeeId): array
{
    $query = $pdo->prepare(
        'SELECT e.organization_id,
                o.location_verification_required AS organization_required,
                o.clock_in_photo_required AS organization_photo_required,
                e.location_verification_required AS employee_required,
                l.id, l.name, l.latitude, l.longitude, l.radius_meters,
                l.max_accuracy_meters,
                l.location_verification_required AS location_required,
                l.clock_in_photo_required AS location_photo_required
         FROM employees AS e
         INNER JOIN organizations AS o ON o.id = e.organization_id
         INNER JOIN employee_locations AS el ON el.employee_id = e.id
         INNER JOIN locations AS l ON l.id = el.location_id
         WHERE e.id = :employee_id
           AND e.is_active = 1 AND l.is_active = 1
         ORDER BY l.id'
    );
    $query->execute(['employee_id' => $employeeId]);
    $locations = $query->fetchAll();
    if ($locations === []) {
        return [];
    }

    $hasFeature = organization_has_plan_feature(
        (int) $locations[0]['organization_id'],
        'location_verification'
    );
    $hasPhotoFeature = organization_has_plan_feature(
        (int) $locations[0]['organization_id'],
        'clock_in_photos'
    );
    foreach ($locations as &$location) {
        $setting = effective_location_verification_required(
            $location['employee_required'],
            $location['location_required'],
            $location['organization_required'],
            $hasFeature
        );
        $photoRequired = effective_clock_in_photo_required(
            $location['location_photo_required'],
            $location['organization_photo_required'],
            $hasPhotoFeature
        );
        $location['id'] = (int) $location['id'];
        $location['location_verification_required'] = $setting;
        $location['clock_in_photo_required'] = $photoRequired;
        unset(
            $location['organization_id'],
            $location['organization_required'],
            $location['employee_required'],
            $location['location_required'],
            $location['organization_photo_required'],
            $location['location_photo_required']
        );
    }
    unset($location);
    return $locations;
}

function effective_clock_in_photo_required(
    mixed $locationSetting,
    mixed $organizationSetting,
    bool $featureAvailable
): bool {
    if (!$featureAvailable) {
        return false;
    }
    return $locationSetting !== null
        ? (bool) $locationSetting
        : (bool) $organizationSetting;
}

function effective_location_verification_required(
    mixed $employeeSetting,
    mixed $locationSetting,
    mixed $organizationSetting,
    bool $featureAvailable
): bool {
    if (!$featureAvailable) {
        return false;
    }
    if ($employeeSetting !== null) {
        return (bool) $employeeSetting;
    }
    if ($locationSetting !== null) {
        return (bool) $locationSetting;
    }
    return (bool) $organizationSetting;
}

function resolve_employee_clock_location(
    PDO $pdo,
    int $employeeId,
    ?array $coordinates,
    ?int $selectedLocationId,
    ?int $preferredLocationId
): array {
    $locations = clock_employee_locations($pdo, $employeeId);
    if ($locations === []) {
        throw new ApiException(
            403,
            'no_assigned_location',
            'Your employee profile is not assigned to an active work location.'
        );
    }
    if ($selectedLocationId !== null || $preferredLocationId !== null) {
        $targetId = $selectedLocationId ?? $preferredLocationId;
        $target = null;
        foreach ($locations as $location) {
            if ($location['id'] === $targetId) {
                $target = $location;
                break;
            }
        }
        if ($target === null) {
            throw new ApiException(
                403,
                'location_not_assigned',
                'Choose an active work location assigned to your employee profile.'
            );
        }
        if ($target['location_verification_required']) {
            if ($coordinates === null) {
                throw new ApiException(
                    400,
                    'invalid_location',
                    'A valid device location is required at this work location.'
                );
            }
            $match = select_employee_location([$target], $coordinates);
            return array_merge(
                $target,
                $match,
                ['validation_method' => 'geofence']
            );
        }
        return [
            'id' => $target['id'],
            'name' => $target['name'],
            'clock_in_photo_required' => $target['clock_in_photo_required'],
            'validation_method' => 'assigned_location',
        ];
    }

    $gpsLocations = array_values(array_filter(
        $locations,
        static fn (array $location): bool => $location['location_verification_required']
    ));
    if (count($gpsLocations) === count($locations)) {
        if ($coordinates === null) {
            throw new ApiException(400, 'invalid_location', 'A valid device location is required.');
        }
        $match = select_employee_location($locations, $coordinates);
        foreach ($locations as $location) {
            if ($location['id'] === $match['id']) {
                return array_merge(
                    $location,
                    $match,
                    ['validation_method' => 'geofence']
                );
            }
        }
        throw new RuntimeException('The matched work location was not assigned.');
    }
    if (count($locations) === 1) {
        $location = $locations[0];
        if ($location['location_verification_required']) {
            if ($coordinates === null) {
                throw new ApiException(400, 'invalid_location', 'A valid device location is required.');
            }
            $match = select_employee_location([$location], $coordinates);
            return array_merge(
                $location,
                $match,
                ['validation_method' => 'geofence']
            );
        }
        return [
            'id' => $location['id'],
            'name' => $location['name'],
            'clock_in_photo_required' => $location['clock_in_photo_required'],
            'validation_method' => 'assigned_location',
        ];
    }
    throw new ApiException(
        400,
        'location_selection_required',
        'Choose an assigned work location before recording attendance.'
    );
}

function validate_location_payload(array $payload): array
{
    foreach (['latitude', 'longitude', 'accuracy_m'] as $key) {
        if (!isset($payload[$key]) || !is_numeric($payload[$key])) {
            throw new ApiException(400, 'invalid_location', 'A valid device location is required.');
        }
    }

    $latitude = (float) $payload['latitude'];
    $longitude = (float) $payload['longitude'];
    $accuracy = (float) $payload['accuracy_m'];
    if (
        !is_finite($latitude) ||
        !is_finite($longitude) ||
        !is_finite($accuracy) ||
        $latitude < -90 ||
        $latitude > 90 ||
        $longitude < -180 ||
        $longitude > 180 ||
        $accuracy <= 0
    ) {
        throw new ApiException(400, 'invalid_location', 'The device location is invalid.');
    }

    return [
        'latitude' => $latitude,
        'longitude' => $longitude,
        'accuracy_meters' => $accuracy,
    ];
}

function select_employee_location(array $locations, array $coordinates): array
{
    $bestMatch = null;
    $insideRadiusButInaccurate = false;
    foreach ($locations as $site) {
        $distance = distance_in_meters(
            $coordinates['latitude'],
            $coordinates['longitude'],
            (float) $site['latitude'],
            (float) $site['longitude']
        );
        if ($distance > (float) $site['radius_meters']) {
            continue;
        }
        if (
            $coordinates['accuracy_meters'] > (float) $site['max_accuracy_meters'] ||
            $distance + $coordinates['accuracy_meters'] > (float) $site['radius_meters']
        ) {
            $insideRadiusButInaccurate = true;
            continue;
        }

        if ($bestMatch === null || $distance < $bestMatch['distance_meters']) {
            $bestMatch = [
                'id' => (int) $site['id'],
                'name' => $site['name'],
                'distance_meters' => round($distance, 2),
            ];
        }
    }

    if ($bestMatch === null && $insideRadiusButInaccurate) {
        throw new ApiException(
            403,
            'location_accuracy_too_low',
            'Your location is not accurate enough. Move near a window and try again.'
        );
    }
    if ($bestMatch === null) {
        throw new ApiException(
            403,
            'outside_geofence',
            'You must be at an assigned work location to record attendance.'
        );
    }

    return array_merge($coordinates, $bestMatch);
}

function enforce_trusted_network(): void
{
    $trustedIps = app_config()['security']['trusted_network_ips'] ?? [];
    if (!is_array($trustedIps)) {
        throw new RuntimeException('Trusted network IPs must be configured as a list.');
    }
    if ($trustedIps === []) {
        return;
    }

    $clientIp = $_SERVER['REMOTE_ADDR'] ?? '';
    if (!in_array($clientIp, $trustedIps, true)) {
        throw new ApiException(
            403,
            'network_not_allowed',
            'Attendance can only be recorded on the company network.'
        );
    }
}

function distance_in_meters(
    float $latitudeA,
    float $longitudeA,
    float $latitudeB,
    float $longitudeB
): float {
    $earthRadiusMeters = 6371000;
    $latitudeDifference = deg2rad($latitudeB - $latitudeA);
    $longitudeDifference = deg2rad($longitudeB - $longitudeA);
    $a = sin($latitudeDifference / 2) ** 2
        + cos(deg2rad($latitudeA))
        * cos(deg2rad($latitudeB))
        * sin($longitudeDifference / 2) ** 2;
    $a = min(1.0, max(0.0, $a));

    return $earthRadiusMeters * 2 * atan2(sqrt($a), sqrt(1 - $a));
}

function enforce_clock_rate_limit(): void
{
    $security = app_config()['security'] ?? [];
    $rateLimitKey = $security['rate_limit_key'] ?? '';
    if (strlen($rateLimitKey) < 32) {
        throw new RuntimeException('The API rate-limit secret is not configured securely.');
    }

    $clientIp = $_SERVER['REMOTE_ADDR'] ?? '';
    if ($clientIp === '') {
        throw new RuntimeException('The client IP address is unavailable.');
    }

    $ipHash = hash_hmac('sha256', $clientIp, $rateLimitKey);
    $windowStart = gmdate('Y-m-d H:i:s', intdiv(time(), 900) * 900);
    $pdo = database();
    $limit = $pdo->prepare(
        'INSERT INTO clock_rate_limits (ip_hash, window_start_utc, attempt_count)
         VALUES (:ip_hash, :window_start_utc, 1)
         ON DUPLICATE KEY UPDATE attempt_count = attempt_count + 1'
    );
    $limit->execute([
        'ip_hash' => $ipHash,
        'window_start_utc' => $windowStart,
    ]);

    $count = $pdo->prepare(
        'SELECT attempt_count
         FROM clock_rate_limits
         WHERE ip_hash = :ip_hash AND window_start_utc = :window_start_utc'
    );
    $count->execute([
        'ip_hash' => $ipHash,
        'window_start_utc' => $windowStart,
    ]);
    if ((int) $count->fetchColumn() > 60) {
        throw new ApiException(
            429,
            'too_many_attempts',
            'Too many attempts from this device. Please wait a few minutes and try again.'
        );
    }

    $pdo->exec(
        'DELETE FROM clock_rate_limits
         WHERE window_start_utc < UTC_TIMESTAMP() - INTERVAL 1 DAY'
    );
}
