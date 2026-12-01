<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';

if (PHP_SAPI !== 'cli') {
    fwrite(STDERR, "This command can only be run from the command line.\n");
    exit(1);
}

$email = strtolower(trim($argv[1] ?? ''));
$role = $argv[2] ?? 'admin';
$organizationId = $argv[3] ?? '';
$locationList = $argv[4] ?? '';
if (
    !filter_var($email, FILTER_VALIDATE_EMAIL) ||
    strlen($email) > 254 ||
    !in_array($role, ['admin', 'manager'], true) ||
    !ctype_digit($organizationId) ||
    (int) $organizationId < 1
) {
    fwrite(
        STDERR,
        "Usage: create_admin.php email role organization-id [manager-location-ids]\n" .
        "Role must be admin or manager. For example: create_admin.php name@example.com manager 1 1,2\n"
    );
    exit(1);
}
$organizationId = (int) $organizationId;

try {
    $password = rtrim(stream_get_contents(STDIN), "\r\n");
    if (strlen($password) < 12 || strlen($password) > 1024) {
        throw new RuntimeException('Use a password between 12 and 1024 characters.');
    }

    $locationIds = [];
    if ($role === 'manager') {
        foreach (explode(',', $locationList) as $value) {
            $value = trim($value);
            if ($value === '' || !ctype_digit($value) || (int) $value < 1) {
                throw new RuntimeException('Managers require a comma-separated list of valid location IDs.');
            }
            $locationIds[(int) $value] = (int) $value;
        }
        if ($locationIds === []) {
            throw new RuntimeException('Assign a manager to at least one location.');
        }
    } elseif ($locationList !== '') {
        throw new RuntimeException('Location IDs are only used when creating a manager.');
    }

    $pdo = database();
    $pdo->beginTransaction();
    try {
        $organization = $pdo->prepare(
            'SELECT id FROM organizations WHERE id = :organization_id'
        );
        $organization->execute(['organization_id' => $organizationId]);
        if ($organization->fetchColumn() === false) {
            throw new RuntimeException('The organization does not exist.');
        }

        if ($role === 'manager') {
            $placeholders = [];
            $params = [];
            foreach (array_values($locationIds) as $index => $id) {
                $key = 'location_' . $index;
                $placeholders[] = ':' . $key;
                $params[$key] = $id;
            }
            $locations = $pdo->prepare(
                'SELECT id FROM locations
                 WHERE organization_id = :organization_id
                   AND is_active = 1
                   AND id IN (' . implode(',', $placeholders) . ')'
            );
            $params['organization_id'] = $organizationId;
            $locations->execute($params);
            if (count($locations->fetchAll(PDO::FETCH_COLUMN)) !== count($locationIds)) {
                throw new RuntimeException('One or more manager locations are inactive or do not exist.');
            }
        }

        $insert = $pdo->prepare(
            'INSERT INTO admin_users (
                organization_id, email, password_hash, account_role
             ) VALUES (
                :organization_id, :email, :password_hash, :role
             )'
        );
        $insert->execute([
            'organization_id' => $organizationId,
            'email' => $email,
            'password_hash' => password_hash($password, PASSWORD_DEFAULT),
            'role' => $role,
        ]);
        $adminId = (int) $pdo->lastInsertId();

        if ($role === 'manager') {
            $assign = $pdo->prepare(
                'INSERT INTO admin_locations (admin_user_id, location_id)
                 VALUES (:admin_user_id, :location_id)'
            );
            $permissions = $pdo->prepare(
                'INSERT INTO admin_location_permissions (
                    admin_user_id, location_id
                 ) VALUES (:admin_user_id, :location_id)'
            );
            foreach ($locationIds as $locationId) {
                $assignment = [
                    'admin_user_id' => $adminId,
                    'location_id' => $locationId,
                ];
                $assign->execute($assignment);
                $permissions->execute($assignment);
            }
        }
        $pdo->commit();
    } catch (Throwable $error) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $error;
    }

    fwrite(STDOUT, "Created {$role} account {$email} (ID {$adminId}).\n");
} catch (Throwable $error) {
    error_log((string) $error);
    fwrite(
        STDERR,
        sprintf(
            "Account creation failed (%s): %s\n",
            get_class($error),
            $error->getMessage()
        )
    );
    exit(1);
}
