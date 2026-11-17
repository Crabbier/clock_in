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
];
