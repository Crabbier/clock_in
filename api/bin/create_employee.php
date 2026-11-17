<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';

if (PHP_SAPI !== 'cli') {
    fwrite(STDERR, "This command can only be run from the command line.\n");
    exit(1);
}

$name = trim($argv[1] ?? '');
$locationList = $argv[2] ?? '';
if ($name === '' || strlen($name) > 160 || $locationList === '') {
    fwrite(
        STDERR,
        "Usage: php create_employee.php \"Employee Name\" location-id[,location-id...]\n"
    );
    exit(1);
}

try {
    $security = app_config()['security'] ?? [];
    $pinPepper = $security['pin_pepper'] ?? '';
    if (strlen($pinPepper) < 32) {
        throw new RuntimeException('Configure a PIN hashing secret of at least 32 characters.');
    }

    $locationIds = [];
    foreach (explode(',', $locationList) as $value) {
        $value = trim($value);
        if ($value === '' || !ctype_digit($value) || (int) $value < 1) {
            throw new RuntimeException('Provide valid location IDs separated by commas.');
        }
        $locationIds[(int) $value] = (int) $value;
    }

    $pdo = database();
    $placeholders = [];
    $locationParams = [];
    foreach (array_values($locationIds) as $index => $locationId) {
        $key = 'location_' . $index;
        $placeholders[] = ':' . $key;
        $locationParams[$key] = $locationId;
    }
    $locations = $pdo->prepare(
        'SELECT id FROM locations
         WHERE is_active = 1 AND id IN (' . implode(',', $placeholders) . ')'
    );
    $locations->execute($locationParams);
    if (count($locations->fetchAll(PDO::FETCH_COLUMN)) !== count($locationIds)) {
        throw new RuntimeException('One or more locations are inactive or do not exist.');
    }

    do {
        $pin = (string) random_int(100000, 999999);
        $lookupHash = hash_hmac('sha256', $pin, $pinPepper);
        $check = $pdo->prepare(
            'SELECT id FROM employees WHERE pin_lookup_hash = :pin_lookup_hash'
        );
        $check->execute(['pin_lookup_hash' => $lookupHash]);
    } while ($check->fetchColumn() !== false);

    $pdo->beginTransaction();
    try {
        $insert = $pdo->prepare(
            'INSERT INTO employees (full_name, pin_lookup_hash, pin_hash)
             VALUES (:full_name, :pin_lookup_hash, :pin_hash)'
        );
        $insert->execute([
            'full_name' => $name,
            'pin_lookup_hash' => $lookupHash,
            'pin_hash' => password_hash($pin, PASSWORD_DEFAULT),
        ]);
        $employeeId = (int) $pdo->lastInsertId();
        $assign = $pdo->prepare(
            'INSERT INTO employee_locations (employee_id, location_id)
             VALUES (:employee_id, :location_id)'
        );
        foreach ($locationIds as $locationId) {
            $assign->execute([
                'employee_id' => $employeeId,
                'location_id' => $locationId,
            ]);
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    fwrite(STDOUT, "Employee created (ID {$employeeId}).\n");
    fwrite(STDOUT, "Initial 6-digit code (show once, share securely): {$pin}\n");
} catch (Throwable $error) {
    error_log((string) $error);
    fwrite(STDERR, "Employee creation failed. Check the API configuration and database.\n");
    exit(1);
}
