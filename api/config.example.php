<?php

return [
    'base_path' => '',
    'database' => [
        'host' => 'localhost',
        'name' => 'your_cpanel_user_clockin',
        'username' => 'your_cpanel_user_api',
        'password' => 'replace-with-a-strong-database-password',
    ],
    'security' => [
        'pin_pepper' => 'replace-with-a-random-secret-at-least-32-characters',
        'rate_limit_key' => 'use-a-different-random-secret-at-least-32-chars',
        'allowed_origin' => 'https://your-company-domain.example',
        'trusted_network_ips' => [],
    ],
    'mail' => [
        'from_address' => 'no-reply@example.com',
        'from_name' => 'Clock In Clock Out',
        'admin_app_url' => 'https://admin.example.com/',
    ],
    'storage' => [
        'clock_in_photos_path' => __DIR__ . '/private/clock-in-photos',
    ],
];
