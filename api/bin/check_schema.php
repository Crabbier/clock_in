<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';

if (PHP_SAPI !== 'cli') {
    fwrite(STDERR, "This command can only be run from the command line.\n");
    exit(1);
}

$requiredColumns = [
    'locations' => [
        'organization_id',
        'jurisdiction',
        'quebec_easter_holiday',
    ],
    'employees' => [
        'organization_id',
        'hired_on',
    ],
    'admin_users' => [
        'organization_id',
    ],
];

$requiredTables = [
    'organizations',
    'organization_subscriptions',
    'admin_location_permissions',
    'employee_portal_accounts',
    'employee_compensation',
    'employee_schedules',
];

try {
    $pdo = database();
    $missing = [];

    foreach ($requiredTables as $table) {
        $query = $pdo->prepare(
            'SELECT COUNT(*)
             FROM information_schema.tables
             WHERE table_schema = DATABASE() AND table_name = :table_name'
        );
        $query->execute(['table_name' => $table]);
        if ((int) $query->fetchColumn() === 0) {
            $missing[] = "table {$table}";
        }
    }

    foreach ($requiredColumns as $table => $columns) {
        foreach ($columns as $column) {
            $query = $pdo->prepare(
                'SELECT COUNT(*)
                 FROM information_schema.columns
                 WHERE table_schema = DATABASE()
                   AND table_name = :table_name
                   AND column_name = :column_name'
            );
            $query->execute([
                'table_name' => $table,
                'column_name' => $column,
            ]);
            if ((int) $query->fetchColumn() === 0) {
                $missing[] = "column {$table}.{$column}";
            }
        }
    }

    if ($missing !== []) {
        fwrite(STDERR, "Database migration check failed. Missing:\n");
        foreach ($missing as $item) {
            fwrite(STDERR, "- {$item}\n");
        }
        exit(1);
    }

    fwrite(STDOUT, "Database migration check passed.\n");
} catch (Throwable $error) {
    fwrite(STDERR, "Database migration check failed: {$error->getMessage()}\n");
    exit(1);
}
