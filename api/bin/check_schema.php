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
        'location_verification_required',
        'clock_in_photo_required',
    ],
    'employees' => [
        'organization_id',
        'hired_on',
        'location_verification_required',
    ],
    'admin_users' => [
        'organization_id',
    ],
    'organizations' => [
        'location_verification_required',
        'clock_in_photo_required',
    ],
    'clock_events' => [
        'shift_break_id',
        'validation_method',
    ],
    'shift_breaks' => [
        'payment_classification',
    ],
    'shifts' => [
        'break_tracking_complete',
    ],
    'organization_pay_schedules' => [
        'frequency',
        'anchor_date',
        'pay_day_offset_days',
    ],
    'payroll_runs' => [
        'period_start',
        'period_end',
        'pay_date',
        'status',
        'total_gross_estimate',
        'review_required_count',
    ],
    'payroll_run_lines' => [
        'gross_amount_estimate',
        'review_status',
        'source_shift_updated_at_utc',
        'source_location_updated_at_utc',
        'source_breaks_updated_at_utc',
        'source_compensation_id',
    ],
];

$requiredTables = [
    'organizations',
    'organization_subscriptions',
    'plan_feature_catalog',
    'plan_feature_entitlements',
    'admin_location_permissions',
    'employee_portal_accounts',
    'employee_compensation',
    'employee_schedules',
    'organization_schedule_closures',
    'employee_schedule_day_offs',
    'shift_breaks',
    'shift_break_adjustments',
    'shift_break_tracking_adjustments',
    'shift_clock_in_photos',
    'shift_clock_in_photo_access_events',
    'organization_pay_schedules',
    'organization_pay_schedule_changes',
    'payroll_runs',
    'payroll_run_lines',
    'payroll_run_events',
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
