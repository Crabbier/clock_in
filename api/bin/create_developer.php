<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';

if (PHP_SAPI !== 'cli') {
    fwrite(STDERR, "This command can only be run from the command line.\n");
    exit(1);
}

$email = strtolower(trim($argv[1] ?? ''));
if ($email === '' || strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
    fwrite(STDERR, "Usage: create_developer.php email (password is read from stdin)\n");
    exit(1);
}

try {
    $password = rtrim(stream_get_contents(STDIN), "\r\n");
    if (strlen($password) < 12 || strlen($password) > 1024) {
        throw new RuntimeException('Use a password between 12 and 1024 characters.');
    }
    $insert = database()->prepare(
        'INSERT INTO developer_users (email, password_hash)
         VALUES (:email, :password_hash)'
    );
    $insert->execute([
        'email' => $email,
        'password_hash' => password_hash($password, PASSWORD_DEFAULT),
    ]);
    fwrite(STDOUT, "Created developer account {$email}.\n");
} catch (Throwable $error) {
    fwrite(STDERR, "Developer account creation failed: {$error->getMessage()}\n");
    exit(1);
} finally {
    if (isset($password)) {
        unset($password);
    }
}
