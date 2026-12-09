<?php

declare(strict_types=1);

final class ApiException extends RuntimeException
{
    public int $status;
    public string $errorCode;

    public function __construct(
        int $status,
        string $errorCode,
        string $message
    ) {
        $this->status = $status;
        $this->errorCode = $errorCode;
        parent::__construct($message);
    }
}

function app_config(): array
{
    static $config;
    if ($config === null) {
        $configPath = dirname(__DIR__) . '/config.php';
        if (!is_file($configPath)) {
            throw new RuntimeException('API configuration file is missing.');
        }
        $loaded = require $configPath;
        if (!is_array($loaded)) {
            throw new RuntimeException('API configuration must return an array.');
        }
        $config = $loaded;
    }

    return $config;
}

function database(): PDO
{
    static $connection;
    if ($connection instanceof PDO) {
        return $connection;
    }

    $settings = app_config()['database'] ?? [];
    foreach (['host', 'name', 'username', 'password'] as $requiredKey) {
        if (!array_key_exists($requiredKey, $settings)) {
            throw new RuntimeException("Database setting '{$requiredKey}' is missing.");
        }
    }

    $dsn = sprintf(
        'mysql:host=%s;dbname=%s;charset=utf8mb4',
        $settings['host'],
        $settings['name']
    );
    $connection = new PDO($dsn, $settings['username'], $settings['password'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
    ]);
    $connection->exec("SET time_zone = '+00:00'");

    return $connection;
}

function organization_has_plan_feature(int $organizationId, string $featureCode): bool
{
    $query = database()->prepare(
        'SELECT 1
         FROM organization_subscriptions AS subscription
         INNER JOIN plan_feature_entitlements AS entitlement
           ON entitlement.plan_id = subscription.plan_id
         WHERE subscription.organization_id = :organization_id
           AND subscription.id = (
               SELECT MAX(current_subscription.id)
               FROM organization_subscriptions AS current_subscription
               WHERE current_subscription.organization_id = :current_organization_id
           )
           AND subscription.status IN (\'trialing\', \'active\')
           AND subscription.starts_at_utc <= UTC_TIMESTAMP(6)
           AND (
               subscription.ends_at_utc IS NULL
               OR subscription.ends_at_utc >= UTC_TIMESTAMP(6)
           )
           AND entitlement.feature_code = :feature_code
           AND entitlement.is_enabled = 1
         ORDER BY subscription.starts_at_utc DESC, subscription.id DESC
         LIMIT 1'
    );
    $query->execute([
        'organization_id' => $organizationId,
        'current_organization_id' => $organizationId,
        'feature_code' => $featureCode,
    ]);

    return $query->fetchColumn() !== false;
}

function send_json(array $payload, int $status = 200): void
{
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
}

function send_csv(string $content, string $filename, int $status = 200): void
{
    if (
        $filename === '' ||
        preg_match('/[^A-Za-z0-9._-]/', $filename) === 1
    ) {
        throw new RuntimeException('The CSV download filename is invalid.');
    }
    http_response_code($status);
    header('Content-Type: text/csv; charset=utf-8');
    header('Content-Disposition: attachment; filename="' . $filename . '"');
    echo $content;
}

function send_private_file(
    string $path,
    string $contentType,
    int $status = 200
): void {
    if (!is_file($path) || !is_readable($path)) {
        throw new RuntimeException('The private file is missing or unreadable.');
    }
    $fileSize = filesize($path);
    if ($fileSize === false) {
        throw new RuntimeException('The private file size could not be read.');
    }
    http_response_code($status);
    header('Content-Type: ' . $contentType);
    header('Content-Length: ' . $fileSize);
    header('Content-Disposition: inline; filename="clock-in.jpg"');
    header('Cache-Control: private, no-store');
    header('X-Content-Type-Options: nosniff');
    readfile($path);
}

function read_json_request(): array
{
    $contentLength = (int) ($_SERVER['CONTENT_LENGTH'] ?? 0);
    if ($contentLength > 4096) {
        throw new ApiException(413, 'request_too_large', 'The request is too large.');
    }

    $rawBody = file_get_contents('php://input', false, null, 0, 4097);
    if ($rawBody === false || $rawBody === '') {
        throw new ApiException(400, 'invalid_json', 'A JSON request body is required.');
    }
    if (strlen($rawBody) > 4096) {
        throw new ApiException(413, 'request_too_large', 'The request is too large.');
    }

    try {
        $payload = json_decode($rawBody, true, 16, JSON_THROW_ON_ERROR);
    } catch (JsonException) {
        throw new ApiException(400, 'invalid_json', 'The request body must be valid JSON.');
    }

    if (!is_array($payload)) {
        throw new ApiException(400, 'invalid_json', 'The request body must be a JSON object.');
    }

    return $payload;
}

function request_path(): string
{
    $path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);
    if (!is_string($path)) {
        return '/';
    }

    $path = rtrim($path, '/');
    $basePath = app_config()['base_path'] ?? '';
    if (!is_string($basePath)) {
        throw new RuntimeException('The API base path must be a string.');
    }

    $basePath = trim($basePath);
    if ($basePath !== '' && $basePath !== '/') {
        if (
            $basePath[0] !== '/' ||
            str_contains($basePath, '?') ||
            str_contains($basePath, '#')
        ) {
            throw new RuntimeException(
                'The API base path must be a URL path starting with / and without a query or fragment.'
            );
        }

        $basePath = '/' . trim($basePath, '/');
        if ($path === $basePath) {
            $path = '';
        } elseif (str_starts_with($path, $basePath . '/')) {
            $path = substr($path, strlen($basePath));
        }
    }

    $apiPrefix = '/api/v1';
    if ($path === $apiPrefix) {
        return '/';
    }
    if (str_starts_with($path, $apiPrefix . '/')) {
        return substr($path, strlen($apiPrefix));
    }

    return $path === '' ? '/' : $path;
}

function configure_cors(): void
{
    $configuredOrigin = app_config()['security']['allowed_origin'] ?? '';
    $requestOrigin = $_SERVER['HTTP_ORIGIN'] ?? '';
    if ($requestOrigin !== '' && $requestOrigin === $configuredOrigin) {
        header('Access-Control-Allow-Origin: ' . $configuredOrigin);
        header('Vary: Origin');
        header('Access-Control-Allow-Methods: GET, POST, PATCH, PUT, OPTIONS');
        header('Access-Control-Allow-Headers: Content-Type, Authorization');
        header('Access-Control-Max-Age: 600');
    } elseif ($requestOrigin !== '') {
        throw new ApiException(403, 'origin_not_allowed', 'This app origin is not allowed.');
    }
}
