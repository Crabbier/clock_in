<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/holidays.php';
require dirname(__DIR__) . '/src/clock.php';
require dirname(__DIR__) . '/src/leave.php';
require dirname(__DIR__) . '/src/scheduling.php';
require dirname(__DIR__) . '/src/schedule_admin.php';
require dirname(__DIR__) . '/src/payroll.php';
require dirname(__DIR__) . '/src/employee.php';
require dirname(__DIR__) . '/src/admin.php';
require dirname(__DIR__) . '/src/developer.php';

header('X-Content-Type-Options: nosniff');
header('Cache-Control: no-store');
header('Referrer-Policy: no-referrer');

try {
    configure_cors();
    if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
        http_response_code(204);
        exit;
    }

    $path = request_path();
    $developerResponse = handle_developer_request($path, $_SERVER['REQUEST_METHOD']);
    if ($developerResponse !== null) {
        send_json($developerResponse['body'], $developerResponse['status']);
        exit;
    }

    $employeeResponse = handle_employee_request($path, $_SERVER['REQUEST_METHOD']);
    if ($employeeResponse !== null) {
        send_json($employeeResponse['body'], $employeeResponse['status']);
        exit;
    }

    $schedulingResponse = handle_scheduling_admin_request($path, $_SERVER['REQUEST_METHOD']);
    if ($schedulingResponse !== null) {
        send_json($schedulingResponse['body'], $schedulingResponse['status']);
        exit;
    }

    $scheduleAdminResponse = handle_schedule_admin_request($path, $_SERVER['REQUEST_METHOD']);
    if ($scheduleAdminResponse !== null) {
        if (($scheduleAdminResponse['content_type'] ?? null) === 'image/jpeg') {
            send_private_file(
                $scheduleAdminResponse['file_path'],
                $scheduleAdminResponse['content_type'],
                $scheduleAdminResponse['status']
            );
        } else {
            send_json($scheduleAdminResponse['body'], $scheduleAdminResponse['status']);
        }
        exit;
    }

    $payrollResponse = handle_payroll_admin_request($path, $_SERVER['REQUEST_METHOD']);
    if ($payrollResponse !== null) {
        if (str_starts_with($payrollResponse['content_type'] ?? '', 'text/csv')) {
            send_csv(
                $payrollResponse['body'],
                $payrollResponse['filename'],
                $payrollResponse['status']
            );
        } else {
            send_json($payrollResponse['body'], $payrollResponse['status']);
        }
        exit;
    }

    $adminResponse = handle_admin_request($path, $_SERVER['REQUEST_METHOD']);
    if ($adminResponse !== null) {
        send_json($adminResponse['body'], $adminResponse['status']);
        exit;
    }

    if ($path === '/health' && $_SERVER['REQUEST_METHOD'] === 'GET') {
        database()->query('SELECT 1');
        send_json(['status' => 'ok']);
        exit;
    }

    if ($path === '/clock-context' && $_SERVER['REQUEST_METHOD'] === 'POST') {
        send_json(clock_context(read_json_request()));
        exit;
    }

    if ($path === '/clock-events' && $_SERVER['REQUEST_METHOD'] === 'POST') {
        [$clockPayload, $photoUpload] = clock_event_request();
        send_json(record_clock_event($clockPayload, $photoUpload), 201);
        exit;
    }

    if ($path === '/health' || $path === '/clock-context' || $path === '/clock-events') {
        throw new ApiException(405, 'method_not_allowed', 'This method is not allowed.');
    }
    throw new ApiException(404, 'not_found', 'The requested API endpoint was not found.');
} catch (ApiException $error) {
    send_json([
        'error' => $error->errorCode,
        'message' => $error->getMessage(),
    ], $error->status);
} catch (Throwable $error) {
    error_log((string) $error);
    send_json([
        'error' => 'internal_error',
        'message' => 'The server could not complete the request. Please try again later.',
    ], 500);
}
