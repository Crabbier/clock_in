<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/admin.php';

if (PHP_SAPI !== 'cli') {
    fwrite(STDERR, "This command can only be run from the command line.\n");
    exit(1);
}

$name = trim($argv[1] ?? '');
$organizationId = $argv[2] ?? '';
$locationList = $argv[3] ?? '';
if (
    $name === '' ||
    strlen($name) > 160 ||
    !ctype_digit($organizationId) ||
    (int) $organizationId < 1 ||
    $locationList === ''
) {
    fwrite(
        STDERR,
        "Usage: php create_employee.php \"Employee Name\" organization-id location-id[,location-id...]\n"
    );
    exit(1);
}
$organizationId = (int) $organizationId;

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
    $organization = $pdo->prepare(
        'SELECT id FROM organizations WHERE id = :organization_id'
    );
    $organization->execute(['organization_id' => $organizationId]);
    if ($organization->fetchColumn() === false) {
        throw new RuntimeException('The organization does not exist.');
    }

    $placeholders = [];
    $locationParams = [];
    foreach (array_values($locationIds) as $index => $locationId) {
        $key = 'location_' . $index;
        $placeholders[] = ':' . $key;
        $locationParams[$key] = $locationId;
    }
    $locations = $pdo->prepare(
        'SELECT id FROM locations
         WHERE organization_id = :organization_id
           AND is_active = 1 AND id IN (' . implode(',', $placeholders) . ')'
    );
    $locationParams['organization_id'] = $organizationId;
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
        assert_plan_capacity($organizationId, 'employees');
        $insert = $pdo->prepare(
            'INSERT INTO employees (
                organization_id, full_name, pin_lookup_hash, pin_hash
             ) VALUES (
                :organization_id, :full_name, :pin_lookup_hash, :pin_hash
             )'
        );
        $insert->execute([
            'organization_id' => $organizationId,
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
