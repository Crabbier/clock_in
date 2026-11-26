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

function send_json(array $payload, int $status = 200): void
{
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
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
