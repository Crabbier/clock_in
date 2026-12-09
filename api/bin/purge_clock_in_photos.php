<?php

declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/clock.php';

if (PHP_SAPI !== 'cli') {
    fwrite(STDERR, "This command can only be run from the command line.\n");
    exit(1);
}

$pdo = database();
$delete = $pdo->prepare(
    'DELETE FROM shift_clock_in_photos
     WHERE id = :id AND expires_at_utc <= UTC_TIMESTAMP(6)'
);
$deleted = 0;
do {
    $query = $pdo->query(
        'SELECT id, storage_key
         FROM shift_clock_in_photos
         WHERE expires_at_utc <= UTC_TIMESTAMP(6)
         ORDER BY expires_at_utc, id
         LIMIT 500'
    );
    $photos = $query->fetchAll();
    foreach ($photos as $photo) {
        $path = clock_in_photo_file_path($photo['storage_key']);
        if (is_file($path) && !unlink($path)) {
            throw new RuntimeException('An expired clock-in photo could not be deleted.');
        }
        $delete->execute(['id' => $photo['id']]);
        $deleted += $delete->rowCount();
    }
} while (count($photos) === 500);

fwrite(STDOUT, "Deleted {$deleted} expired clock-in photo record(s).\n");
